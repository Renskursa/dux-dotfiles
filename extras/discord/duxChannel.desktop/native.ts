/*
 * Vencord, a Discord client mod
 * Copyright (c) 2026 Vendicated and contributors
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

import { app } from "electron";
import { rmSync } from "fs";
import { chmod, mkdir, rename, rm, writeFile } from "fs/promises";
import { createServer, Server } from "net";
import { join } from "path";

// The runtime dir is in memory and only readable by this user, so messages never reach the disk.
const runtimeDir = process.env.XDG_RUNTIME_DIR;
const dir = runtimeDir ? join(runtimeDir, "dux-discord") : null;
const file = dir ? join(dir, "channel.json") : null;

const socketPath = dir ? join(dir, "send.sock") : null;

let queue: Promise<unknown> = Promise.resolve();

export function publish(_, json: string) {
    if (!dir || !file || typeof json !== "string" || json.length > 512 * 1024) return;

    queue = queue.then(async () => {
        await mkdir(dir, { recursive: true, mode: 0o700 });
        await chmod(dir, 0o700);
        const tmp = file + ".tmp";
        await writeFile(tmp, json, { mode: 0o600 });
        await rename(tmp, file);
    }).catch(e => console.error("[DuxChannel] could not write channel file", e));
    return queue;
}

export function clear(_) {
    if (!file) return;
    queue = queue.then(() => rm(file, { force: true })).catch(() => { });
    return queue;
}

// === Messages typed in the widget ===
// The widget writes one JSON line per message and gets one line back. The socket sits in a directory
// only this user can enter. The renderer picks requests up by waiting on nextRequest().

export interface SendRequest {
    id: number;
    channelId: string;
    content: string;
}

let server: Server | null = null;
let waiting: ((request: SendRequest | null) => void) | null = null;
let nextId = 1;
const answers = new Map<number, (ok: boolean, error?: string) => void>();

export async function listen(_) {
    if (!dir || !socketPath || server) return;
    await mkdir(dir, { recursive: true, mode: 0o700 });
    await chmod(dir, 0o700);
    await rm(socketPath, { force: true });
    if (server) return;

    server = createServer(socket => {
        let buffer = "";
        socket.setEncoding("utf8");
        socket.on("error", () => { });
        socket.on("data", chunk => {
            buffer += chunk;
            if (buffer.length > 64 * 1024) return void socket.destroy();
            let end: number;
            while ((end = buffer.indexOf("\n")) !== -1) {
                const line = buffer.slice(0, end);
                buffer = buffer.slice(end + 1);
                accept(line, answer => socket.writable && socket.write(JSON.stringify(answer) + "\n"));
            }
        });
    });
    server.on("error", e => console.error("[DuxChannel] send socket failed", e));
    server.listen(socketPath);
}

function accept(line: string, reply: (answer: { ref: unknown; ok: boolean; error?: string; }) => void) {
    let data: any;
    try {
        data = JSON.parse(line);
    } catch {
        return reply({ ref: null, ok: false, error: "Bad request" });
    }
    const ref = data?.ref ?? null;
    if (typeof data?.channelId !== "string" || !/^\d+$/.test(data.channelId) || typeof data.content !== "string" || !data.content.trim())
        return reply({ ref, ok: false, error: "Bad request" });
    if (!waiting)
        return reply({ ref, ok: false, error: "Discord isn't ready" });

    const id = nextId++;
    const timeout = setTimeout(() => answer(null, id, false, "Discord didn't answer. Check the channel before sending again"), 15000);
    answers.set(id, (ok, error) => {
        clearTimeout(timeout);
        reply({ ref, ok, error });
    });
    const deliver = waiting;
    waiting = null;
    deliver({ id, channelId: data.channelId, content: data.content });
}

/** Resolves with the next message to send, or null when another page took over. */
export function nextRequest(_): Promise<SendRequest | null> {
    waiting?.(null);
    return new Promise(resolve => waiting = resolve);
}

export function answer(_, id: number, ok: boolean, error?: string) {
    answers.get(id)?.(ok, error);
    answers.delete(id);
}

export function unlisten(_) {
    waiting?.(null);
    waiting = null;
    server?.close();
    server = null;
}

app.on("will-quit", () => {
    if (file) rmSync(file, { force: true });
    if (socketPath) rmSync(socketPath, { force: true });
});
