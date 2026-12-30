.pragma library

// The servers in the card's settings. They were one line of text once: "Name host:port me@host, ...".
function read(value) {
    if (typeof value !== "string")
        return Array.from(value ?? []);
    return value.split(",").map(entry => /^\s*(.+?)\s+([A-Za-z0-9][\w.-]*(?::\d+)?)(?:\s+(\S+@\S+))?\s*$/.exec(entry)).filter(Boolean).map(m => {
        const name = m[1].toLowerCase();
        const game = ["minecraft", "terraria", "hytale"].find(g => name.includes(g)) ?? (/:(?!25565$)/.test(m[2]) ? "other" : "minecraft");
        return { name: m[1], game: game, address: m[2], login: m[3] ?? "" };
    });
}
