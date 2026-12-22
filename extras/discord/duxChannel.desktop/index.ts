/*
 * Vencord, a Discord client mod
 * Copyright (c) 2026 Vendicated and contributors
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

import { definePluginSettings } from "@api/Settings";
import { sendMessage } from "@utils/discord";
import { Logger } from "@utils/Logger";
import definePlugin, { OptionType, PluginNative } from "@utils/types";
import { ChannelStore, EmojiStore, GuildMemberStore, GuildRoleStore, GuildStore, IconUtils, MessageStore, Parser, PermissionsBits, PermissionStore, ReferencedMessageStore, RelationshipStore, SelectedChannelStore, UserStore } from "@webpack/common";

const Native = VencordNative.pluginHelpers.DuxChannel as PluginNative<typeof import("./native")>;
const logger = new Logger("DuxChannel");

const settings = definePluginSettings({
    includeDms: {
        type: OptionType.BOOLEAN,
        default: false,
        description: "Also show direct messages and group chats on the desktop",
        onChange: () => schedule()
    },
    messageCount: {
        type: OptionType.SLIDER,
        default: 20,
        markers: [5, 10, 20, 30, 40],
        stickToMarkers: true,
        description: "How many recent messages to hand to the desktop widget",
        onChange: () => schedule()
    }
});

// Message types whose content is something a person wrote.
const WRITTEN = new Set([0, 19, 20, 21, 23]);
const SYSTEM_TEXT: Record<number, string> = {
    6: "pinned a message",
    7: "joined the server",
    8: "boosted the server",
    9: "boosted the server",
    10: "boosted the server",
    11: "boosted the server",
    18: "started a thread",
    46: "poll results are in"
};

function nameOf(guildId: string | null | undefined, user: any): string {
    return (guildId && GuildMemberStore.getNick(guildId, user.id)) || user.globalName || user.global_name || user.username || "Unknown";
}

function absolute(url?: string | null): string {
    if (!url) return "";
    try {
        const parsed = new URL(url, location.origin);
        return parsed.protocol === "https:" ? parsed.href : "";
    } catch {
        return "";
    }
}

// Discord markup to one plain line, for reply previews.
function plain(content: string, guildId?: string | null): string {
    return content
        .replace(/\|\|[\s\S]+?\|\|/g, "▒▒▒▒")
        .replace(/<@!?(\d+)>/g, (_, id) => {
            const user = UserStore.getUser(id);
            return "@" + (user ? nameOf(guildId, user) : "user");
        })
        .replace(/<@&(\d+)>/g, (_, id) => "@" + ((guildId && GuildRoleStore.getRole(guildId, id)?.name) || "role"))
        .replace(/<#(\d+)>/g, (_, id) => "#" + (ChannelStore.getChannel(id)?.name ?? "channel"))
        .replace(/<a?:(\w+):\d+>/g, ":$1:")
        .replace(/<\/([^:>]+):\d+>/g, "/$1")
        .replace(/<t:(-?\d+)(?::\w)?>/g, (_, s) => new Date(Number(s) * 1000).toLocaleString())
        .replace(/\[([^\]]+)\]\(<?https?:\/\/[^)]+>?\)/g, "$1")
        .replace(/<(https?:\/\/[^>]+)>/g, "$1")
        .replace(/```(?:\w+\n)?([\s\S]*?)```/g, "$1")
        .replace(/^(?:#{1,3}|-#|>{1,3}) /gm, "")
        .replace(/(\*\*|__|~~)(?=\S)([\s\S]*?\S)\1/g, "$2")
        .replace(/\*(?=\S)([^*\n]*\S)\*/g, "$1")
        .replace(/`([^`\n]+)`/g, "$1")
        .replace(/\n{2,}/g, "\n")
        .trim();
}

// === Formatting ===
// Discord's own parser does the work. Its tree is copied into a small one that holds nothing but text,
// ids and link targets, which the widget turns into markup after escaping.

type Node = { t: string; c?: string; n?: Node[]; [key: string]: unknown; };

const WRAPPERS: Record<string, string> = { strong: "b", em: "i", u: "u", s: "s", spoiler: "spoiler", blockQuote: "quote", subtext: "sub" };

function textOf(node: any): string {
    if (node == null) return "";
    if (typeof node === "string") return node;
    if (Array.isArray(node)) return node.map(textOf).join("");
    if (node.type === "emoji") return node.surrogate ?? node.name ?? "";
    if (node.type === "customEmoji") return node.name ?? "";
    return textOf(node.content);
}

function simplify(nodes: any, guildId?: string | null): Node[] {
    if (nodes == null) return [];
    if (typeof nodes === "string") return [{ t: "text", c: nodes }];
    if (!Array.isArray(nodes)) nodes = [nodes];

    return nodes.flatMap((node: any): Node[] => {
        if (typeof node === "string") return [{ t: "text", c: node }];
        const { type } = node;
        const inner = () => simplify(node.content, guildId);

        if (type in WRAPPERS) return [{ t: WRAPPERS[type], n: inner() }];
        switch (type) {
            case "br":
            case "newline":
                return [{ t: "text", c: "\n" }];
            case "inlineCode":
                return [{ t: "code", c: textOf(node.content) }];
            case "codeBlock":
                return [{ t: "codeblock", c: textOf(node.content), lang: node.lang || "" }];
            case "heading":
                return [{ t: "h", l: node.level ?? 1, n: inner() }];
            case "list":
                return [{ t: "list", o: !!node.ordered, s: node.start ?? 1, items: (node.items ?? []).map((i: any) => simplify(i, guildId)) }];
            case "emoji":
                return [{ t: "emoji", c: node.surrogate || node.name || "" }];
            case "customEmoji":
                return [{ t: "cemoji", id: String(node.emojiId), c: String(node.name ?? "").replace(/^:|:$/g, "") }];
            case "timestamp":
                return [{ t: "time", c: String(node.formatted ?? textOf(node.content)) }];
            case "link":
            case "url":
            case "attachmentLink":
                return [{ t: "link", u: String(node.target ?? ""), n: node.content?.length ? inner() : [{ t: "text", c: String(node.target ?? "") }] }];
            case "mention": {
                const user = node.userId && UserStore.getUser(node.userId);
                const me = UserStore.getCurrentUser()?.id;
                return [{ t: "mention", c: user ? "@" + nameOf(guildId, user) : textOf(node.content) || "@user", me: !!me && node.userId === me }];
            }
            case "channelMention":
            case "channel": {
                const id = node.channelId ?? node.id;
                const name = id && ChannelStore.getChannel(id)?.name;
                return [{ t: "mention", c: name ? "#" + name : textOf(node.content) || "#channel" }];
            }
            case "commandMention":
                return [{ t: "mention", c: "/" + String(node.commandName ?? textOf(node.content)).replace(/^\//, "") }];
        }
        return inner();
    });
}

const parsed = new Map<string, Node[]>();

function format(message: any, guildId?: string | null): Node[] {
    const { content } = message;
    if (!content) return [];
    const key = `${message.id}|${content}`;
    let tree = parsed.get(key);
    if (!tree) {
        try {
            tree = simplify(Parser.parseToAST(content, true, {
                channelId: message.channel_id,
                messageId: message.id,
                allowLinks: true,
                allowHeading: true,
                allowList: true,
                allowEmojiLinks: true,
                previewLinkTarget: true
            }), guildId);
        } catch (e) {
            logger.error("Could not parse a message, showing it as plain text", e);
            tree = [{ t: "text", c: plain(content, guildId) }];
        }
        if (parsed.size > 300) parsed.clear();
        parsed.set(key, tree);
    }
    return tree;
}

function replyOf(message: any, guildId?: string | null) {
    if (message.type !== 19 || !message.messageReference) return null;
    const original: any = ReferencedMessageStore.getMessageByReference(message.messageReference)?.message;
    if (!original?.author || RelationshipStore.isBlockedOrIgnoredForMessage(original)) return { author: "", text: "Original message unavailable" };
    const text = plain(original.content ?? "", guildId).replace(/\n/g, " ").slice(0, 140);
    return { author: nameOf(guildId, original.author), text: text || "Attachment" };
}

function extrasOf(message: any): { icon: string; label: string; }[] {
    const extras: { icon: string; label: string; }[] = [];
    const kinds = { image: 0, video: 0, audio: 0, file: 0 };
    for (const a of message.attachments ?? []) {
        const type = String(a.content_type ?? "").split("/")[0];
        kinds[type in kinds ? type : "file"]++;
    }
    const add = (icon: string, count: number, one: string, many: string) =>
        count && extras.push({ icon, label: count === 1 ? one : `${count} ${many}` });

    add("image", kinds.image, "Image", "images");
    add("movie", kinds.video, "Video", "videos");
    add("graphic_eq", kinds.audio, "Audio", "audio files");
    add("draft", kinds.file, "File", "files");
    const stickers = message.stickerItems ?? message.sticker_items ?? [];
    if (stickers.length) extras.push({ icon: "mood", label: stickers[0].name || "Sticker" });
    if (message.poll) extras.push({ icon: "ballot", label: plain(message.poll.question?.text ?? "Poll").slice(0, 120) });
    if (!message.content && !extras.length && message.embeds?.length) {
        const embed = message.embeds[0];
        extras.push({ icon: "link", label: String(embed.rawTitle || embed.title || embed.provider?.name || "Embed").slice(0, 120) });
    }
    if (message.messageSnapshots?.length) extras.push({ icon: "forward", label: "Forwarded message" });
    return extras;
}

function describe(message: any, guildId: string | null | undefined, myId?: string) {
    const { author } = message;
    let text = plain(message.content ?? "", guildId);
    const written = WRITTEN.has(message.type);
    if (!written) text = SYSTEM_TEXT[message.type] ?? text;

    const extras = written ? extrasOf(message) : [];
    if (!text && !extras.length) return null;

    return {
        id: message.id,
        authorId: author.id,
        author: nameOf(guildId, author),
        color: (guildId && GuildMemberStore.getMember(guildId, author.id)?.colorString) || "",
        avatar: absolute(IconUtils.getUserAvatarURL(author, false, 64)),
        own: author.id === myId,
        system: !written,
        reply: replyOf(message, guildId),
        // SENDING, SENT or SEND_FAILED for messages from this client
        pending: message.state === "SENDING",
        failed: message.state === "SEND_FAILED",
        time: new Date(message.timestamp as any).getTime(),
        edited: !!message.editedTimestamp,
        text: written ? "" : text,
        body: written ? format(message, guildId) : [],
        extras
    };
}

function canSend(channel: any): boolean {
    if (channel.isPrivate()) return true;
    return PermissionStore.can(channel.isThread() ? PermissionsBits.SEND_MESSAGES_IN_THREADS : PermissionsBits.SEND_MESSAGES, channel);
}

function snapshot() {
    const channelId = SelectedChannelStore.getChannelId();
    const channel = channelId ? ChannelStore.getChannel(channelId) : null;
    if (!channel) return { state: "none" };

    const isPrivate = channel.isPrivate();
    // Nothing about a private chat leaves the client, not even who it is with.
    if (isPrivate && !settings.store.includeDms) return { state: "private" };

    const guildId = channel.guild_id || null;
    const guild = guildId ? GuildStore.getGuild(guildId) : null;
    const loaded = MessageStore.getMessages(channelId);
    const myId = UserStore.getCurrentUser()?.id;

    const messages = (loaded?._array ?? [])
        .filter((m: any) => m.author && !RelationshipStore.isBlockedOrIgnoredForMessage(m))
        .slice(-settings.store.messageCount * 2)
        .map((m: any) => describe(m, guildId, myId))
        .filter(Boolean)
        .slice(-settings.store.messageCount);

    const recipients = isPrivate ? (channel.recipients ?? []).map((id: string) => UserStore.getUser(id)).filter(Boolean) : [];

    return {
        state: "channel",
        channelId,
        name: channel.name || recipients.map((u: any) => nameOf(null, u)).join(", ") || "Channel",
        kind: isPrivate ? "dm" : channel.isThread() ? "thread" : channel.isGuildVoice() || channel.isGuildStageVoice() ? "voice" : "text",
        server: guild?.name ?? "",
        canSend: canSend(channel),
        // Scrolled far up, Discord only keeps the older part of the channel.
        older: !!loaded?.hasMoreAfter,
        messages
    };
}

let timer: ReturnType<typeof setTimeout> | undefined;
let last = "";
let running = false;

function flush() {
    timer = undefined;
    if (!running) return;
    try {
        const json = JSON.stringify({ version: 1, ...snapshot() });
        if (json === last) return;
        last = json;
        Native.publish(json);
    } catch (e) {
        logger.error("Could not read the open channel", e);
    }
}

function schedule() {
    if (running) timer ??= setTimeout(flush, 80);
}

// === Sending ===

// What Discord's own text box does to :emoji: and @name before a message goes out. Code and links stay as typed.
function prepare(content: string, guildId?: string | null, channelId?: string): string {
    const emojis = EmojiStore.getDisambiguatedEmojiContext(guildId ?? null);
    const people = new Map<string, string>();
    const learn = (user: any) => {
        if (!user) return;
        for (const name of [user.username, guildId && GuildMemberStore.getNick(guildId, user.id)])
            if (name && !people.has(name.toLowerCase())) people.set(name.toLowerCase(), user.id);
    };
    if (/(^|\s)@/.test(content)) {
        for (const m of (channelId ? MessageStore.getMessages(channelId)?._array ?? [] : [])) learn(m.author);
        if (guildId) for (const id of GuildMemberStore.getMemberIds(guildId)) learn(UserStore.getUser(id));
    }

    return content.replace(/```[\s\S]*?```|`[^`\n]*`|https?:\/\/\S+|<a?:\w+:\d+>|:(\w+(?:~\d+)?):|(?<=^|\s)@([\w.]+)/g, (all, emojiName, userName) => {
        if (emojiName) {
            const emoji: any = emojis.getByName(emojiName);
            if (!emoji) return all;
            return emoji.id ? `<${emoji.animated ? "a" : ""}:${emoji.originalName || emoji.name}:${emoji.id}>` : emoji.surrogates ?? emoji.optionallyDiverseSequence ?? all;
        }
        const id = userName && people.get(userName.toLowerCase());
        return id ? `<@${id}>` : all;
    });
}

async function send(channelId: string, content: string): Promise<string | null> {
    // The widget can only write to the channel that is open right now, never to one it showed earlier.
    if (channelId !== SelectedChannelStore.getChannelId()) return "You switched channel. Nothing was sent";
    const channel = ChannelStore.getChannel(channelId);
    if (!channel || channel.isPrivate() && !settings.store.includeDms) return "This chat isn't shown here";
    if (!canSend(channel)) return "You can't send messages in this channel";

    try {
        const result: any = await sendMessage(channelId, { content: prepare(content.trim(), channel.guild_id, channelId) });
        return result && result.ok === false ? result.body?.message ?? "Discord refused the message" : null;
    } catch (e: any) {
        return e?.body?.message ?? "Discord refused the message";
    }
}

async function serve() {
    await Native.listen();
    while (running) {
        const request = await Native.nextRequest();
        if (!request) return;
        send(request.channelId, request.content).then(error => Native.answer(request.id, !error, error ?? undefined));
    }
}

const watched = () => [SelectedChannelStore, MessageStore, ChannelStore, GuildMemberStore, RelationshipStore];

export default definePlugin({
    name: "DuxChannel",
    description: "Shows the open text channel in the Dux desktop widget, and sends what you type there.",
    authors: [{ name: "Renskursa", id: 0n }],
    settings,
    enabledByDefault: true,

    start() {
        running = true;
        last = "";
        for (const store of watched()) store.addChangeListener(schedule);
        schedule();
        serve().catch(e => logger.error("The widget cannot send messages", e));
    },

    stop() {
        running = false;
        clearTimeout(timer);
        timer = undefined;
        for (const store of watched()) store.removeChangeListener(schedule);
        parsed.clear();
        Native.unlisten();
        Native.clear();
    }
});
