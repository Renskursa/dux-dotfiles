.pragma library

// Turns the plugin's message tree into rows the card can draw: rich text lines and code blocks.
// Every piece of message text goes through esc(), so nothing a person writes can become markup.
// The only images are custom emoji, addressed by a numeric id.

function esc(text) {
    return String(text ?? "").replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;").replace(/\r?\n/g, "<br>");
}

function safeUrl(url) {
    return /^https?:\/\/[^\s"<>]+$/i.test(url) ? url : "";
}

function plain(nodes) {
    return (nodes ?? []).map(n => n.n ? plain(n.n) : (n.items ? n.items.map(plain).join(" ") : (n.c ?? ""))).join("");
}

function emojiImage(node, size) {
    if (!/^\d+$/.test(node.id))
        return esc(":" + node.c + ":");
    return `<img src="https://cdn.discordapp.com/emojis/${node.id}.png?size=${size > 32 ? 96 : 48}" width="${size}" height="${size}" style="vertical-align: middle">`;
}

function inline(nodes, s) {
    return (nodes ?? []).map(node => {
        switch (node.t) {
        case "text":
        case "emoji":
            return esc(node.c);
        case "cemoji":
            return emojiImage(node, s.emoji);
        case "b":
        case "i":
        case "u":
        case "s":
            return `<${node.t}>${inline(node.n, s)}</${node.t}>`;
        case "code":
            return `<span style="font-family: '${esc(s.mono)}'; background-color: ${s.code}">&nbsp;${esc(node.c)}&nbsp;</span>`;
        case "time":
            return `<span style="background-color: ${s.code}">&nbsp;${esc(node.c)}&nbsp;</span>`;
        case "mention":
            return `<span style="background-color: ${node.me ? s.accent : s.mention}; color: ${node.me ? s.onAccent : s.accent}">&nbsp;${esc(node.c)}&nbsp;</span>`;
        case "link": {
            const url = safeUrl(node.u);
            return url ? `<a href="${esc(url)}" style="color: ${s.accent}">${inline(node.n, s)}</a>` : inline(node.n, s);
        }
        case "spoiler":
            if (s.revealed)
                return `<span style="background-color: ${s.code}">${inline(node.n, s)}</span>`;
            // Bars instead of hidden text, so the words are not in the label at all.
            return `<a href="spoiler:" style="text-decoration: none; color: ${s.cover}; background-color: ${s.cover}">${"█".repeat(Math.max(3, Math.min(24, plain(node.n).length)))}</a>`;
        }
        return node.n ? inline(node.n, s) : esc(node.c);
    }).join("");
}

function onlyEmoji(nodes) {
    let count = 0;
    for (const n of nodes) {
        if (n.t === "emoji" || n.t === "cemoji")
            count++;
        else if (n.t !== "text" || n.c.trim() !== "")
            return false;
    }
    return count > 0 && count <= 27;
}

function hasSpoiler(nodes) {
    return (nodes ?? []).some(n => n.t === "spoiler" || hasSpoiler(n.n) || (n.items ?? []).some(hasSpoiler));
}

// s: { mono, code, mention, accent, onAccent, cover, emoji, bigEmoji, revealed }
function rows(nodes, s) {
    const out = [];
    if (onlyEmoji(nodes))
        return [{ kind: "text", style: "jumbo", quote: false, indent: 0, bullet: "", html: inline(nodes, Object.assign({}, s, { emoji: s.bigEmoji })) }];

    const isBlock = n => ["codeblock", "quote", "h", "sub", "list"].includes(n.t);

    function walk(list, ctx) {
        let run = [];
        let bullet = ctx.bullet ?? "";
        const flush = () => {
            // Line breaks next to a block are the block's own, not empty lines.
            const html = inline(run, s).replace(/^(<br>)+|(<br>)+$/g, "");
            if (html.trim() !== "") {
                out.push({ kind: "text", style: ctx.style ?? "", quote: !!ctx.quote, indent: ctx.indent ?? 0, bullet: bullet, html: html });
                bullet = "";
            }
            run = [];
        };
        for (const n of list ?? []) {
            if (!isBlock(n)) {
                run.push(n);
                continue;
            }
            flush();
            if (n.t === "codeblock")
                out.push({ kind: "code", style: "", quote: !!ctx.quote, indent: ctx.indent ?? 0, bullet: "", text: String(n.c ?? "").replace(/\n$/, "") });
            else if (n.t === "quote")
                walk(n.n, Object.assign({}, ctx, { quote: true, bullet: "" }));
            else if (n.t === "h")
                walk(n.n, Object.assign({}, ctx, { style: "h" + Math.max(1, Math.min(3, n.l)), bullet: "" }));
            else if (n.t === "sub")
                walk(n.n, Object.assign({}, ctx, { style: "sub", bullet: "" }));
            else
                (n.items ?? []).forEach((item, i) => walk(item, Object.assign({}, ctx, { indent: (ctx.indent ?? 0) + 1, bullet: n.o ? `${Number(n.s) + i}.` : "•" })));
        }
        flush();
    }

    walk(nodes, {});
    return out;
}
