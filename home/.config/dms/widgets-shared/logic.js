.pragma library

// What logic can be made of in the workshop, and the code that comes of it (Rule.qml, Act.qml). The blocks stay in the code, in a comment.

// What one can ask for: [what it is, its code, yes / number / text]. Of each widget, and then for all of them.
var values = {
    "Media Player": [["Song", "card.title", "text"], ["Artist", "card.presentation?.artist", "text"], ["Nothing is playing", "card.idle", "yes"]],
    "Discord Channel": [["Newest message", "card.messages[card.messages.length - 1]?.id", "text"], ["Channel", "card.channel?.name", "text"], ["A channel is open", "card.hasChannel", "yes"], ["Messages are hidden", "card.covered", "yes"]],
    "Continue Playing": [["Last game", "card.game?.name", "text"], ["A game is starting", "card.starting !== \"\"", "yes"]],
    "Game Servers": [["Players on all servers", "(card.servers ?? []).reduce((all, s) => all + (s.online ?? 0), 0)", "number"], ["Servers that are up", "(card.servers ?? []).filter(s => s.up).length", "number"], ["Still asking them", "card.servers === null && !card.empty", "yes"]],
    "Now Gaming": [["Heat of the graphics card", "(card.gpu?.temp ?? 0)", "number"], ["Load of the graphics card", "(card.gpu?.load ?? 0)", "number"], ["Minutes played", "card.minutes", "number"], ["Game", "card.game?.name", "text"]],
    "AI Sessions": [["Sessions that need you", "card.needing", "number"], ["Sessions at work", "card.working", "number"]],
    "Clock": [["Time", "card.hours + \":\" + card.minutes", "text"], ["Day", "card.day", "text"]]
};
var always = [
    ["The mouse is on it", "hovered", "yes"], ["Music is playing", "playing", "yes"], ["How loud the music is (%)", "(loud * 100)", "number"], ["A game is running", "gaming", "yes"],
    ["Your screen is shared", "sharing", "yes"], ["Windows are open here", "windows", "yes"], ["Hour of the day", "hour", "number"], ["Day of the week (Monday is 1)", "weekday", "number"]
];
var own = "Code of your own";

var moments = [["change", "something changes"], ["while", "something is so"], ["click", "it is clicked"], ["every", "some time went by"], ["start", "it appears"]];
var ways = { yes: [["yes", "is so"], ["no", "is not so"]], number: [[">", "is more than"], ["<", "is less than"], ["==", "is"]], text: [["==", "is"], ["!=", "is not"], ["has", "has in it"]] };

// [id, what it is, icon, [[key, what it is, kind, as it comes, least, most, unit]]]
var deeds = [
    ["redact", "Redact its text", "ink_marker", [["colour", "Bars", "colour", "#0d0d0d"]]],
    ["fade", "Fade it", "opacity", [["to", "To", "number", 30, 0, 100, "%"]]],
    ["size", "Grow or shrink it", "open_in_full", [["to", "To", "number", 106, 20, 200, "%"]]],
    ["move", "Move it", "open_with", [["x", "To the right", "number", 0, -400, 400, " px"], ["y", "Down", "number", -12, -400, 400, " px"]]],
    ["turn", "Tilt it", "rotate_right", [["by", "By", "number", 3, -180, 180, "°"]]],
    ["shake", "Shake it", "vibration", [["by", "By", "number", 5, 1, 40, " px"]]],
    ["blink", "Flicker", "flare", [["by", "How much", "number", 60, 5, 100, "%"]]],
    ["swell", "Pulse", "favorite", [["by", "By", "number", 5, 1, 50, "%"]]],
    ["tint", "Colour it", "format_paint", [["colour", "Colour", "colour", "#d3171c"], ["by", "How strong", "number", 30, 1, 100, "%"]]],
    ["say", "Write over it", "title", [["text", "Text", "text", "Hello"], ["colour", "Colour", "colour", "#ffffff"]]],
    ["notify", "Send a notification", "notifications", [["text", "Text", "text", "Something happened"]]],
    ["run", "Run a command", "terminal", [["command", "Command", "text", "true"]]],
    ["theme", "Change to a theme", "palette", [["name", "Theme", "theme", ""]]],
    ["code", "Code of your own", "code", [["code", "QML in an Act", "text", "shown: on ? 0.5 : 1"]]]
];
var paces = [["", "Normal"], ["quick", "Quick"], ["slow", "Slow"]];

function deed(id) {
    return deeds.find(d => d[0] === id) ?? deeds[0];
}
function fresh(id) {
    return deed(id)[3].reduce((all, f) => Object.assign(all, { [f[0]]: f[3] }), { do: id });
}
function blank(widget) {
    return { for: widget, when: "change", value: null, hold: 1.5, every: 60, only: [], acts: [fresh("redact")] };
}

// A number, or "=id" for a setting of the theme
function number(it, without, times) {
    if (/^=\w+$/.test(it))
        return times ? `${setting(it)} ${times}` : setting(it);
    const n = Number(it);
    const exact = it === "" || it === null || !isFinite(n) ? without : n;
    return String(times === "/ 100" ? exact / 100 : exact);
}
function setting(it) {
    return `Themes.option(${JSON.stringify(it.slice(1))}, 0)`;
}
// {card.title} in a text is what that says
function words(it) {
    if (/^=\w+$/.test(it))
        return setting(it).replace(", 0)", ', "")');
    const text = String(it ?? "");
    return /\{[^{}]+\}/.test(text) ? "`" + text.split(/(\{[^{}]+\})/).map((p, i) => i % 2 ? "$" + p.replace(/\bcard\./g, "card?.") : p.replace(/[\\`$]/g, "\\$&")).join("") + "`" : JSON.stringify(text);
}
function code(value) {
    return (value?.code ?? "").trim().replace(/\bcard\./g, "card?.") || "false";
}
function test(c) {
    const it = code(c.value), kind = c.value?.kind ?? "yes";
    if (kind === "yes")
        return c.way === "no" ? `!(${it})` : `(${it})`;
    if (kind === "number")
        return `${it} ${ways.number.some(w => w[0] === c.way) ? c.way : ">"} ${number(c.to, 0)}`;
    return c.way === "has" ? `String(${it} ?? "").includes(${words(c.to)})` : `${it} ${c.way === "!=" ? "!==" : "==="} ${words(c.to)}`;
}
function tell(b) {
    const of = b.value?.text ?? "something";
    const how = c => `${(c.value?.text ?? "something")} ${(ways[c.value?.kind ?? "yes"].find(w => w[0] === c.way) ?? ways[c.value?.kind ?? "yes"][0])[1]}${(c.value?.kind ?? "yes") === "yes" ? "" : " " + (c.to ?? "")}`;
    const when = { change: `When this changes: ${of}`, while: `While: ${how(b)}`, click: "At a click", every: `Every ${b.every} seconds`, start: "As it appears" }[b.when];
    return [when, ...b.only.map(c => "only if: " + how(c))].join(", ") + " → " + b.acts.map(a => deed(a.do)[1].toLowerCase()).join(", ");
}

function act(a) {
    const parts = {
        redact: () => `redact: ${words(a.colour)}`,
        fade: () => `shown: on ? ${number(a.to, 30, "/ 100")} : 1`,
        size: () => `size: on ? ${number(a.to, 100, "/ 100")} : 1`,
        move: () => `moveX: on ? ${number(a.x, 0)} : 0; moveY: on ? ${number(a.y, 0)} : 0`,
        turn: () => `turn: on ? ${number(a.by, 0)} : 0`,
        shake: () => `shake: ${number(a.by, 5)}`,
        blink: () => `blink: ${number(a.by, 60, "/ 100")}`,
        swell: () => `swell: ${number(a.by, 5, "/ 100")}`,
        tint: () => `tint: ${words(a.colour)}; strength: ${number(a.by, 30, "/ 100")}`,
        say: () => `say: ${words(a.text)}; ink: ${words(a.colour)}`,
        notify: () => `onBegan: Quickshell.execDetached(["notify-send", "--", ${words(a.text)}])`,
        run: () => `onBegan: Quickshell.execDetached(["systemd-run", "--user", "--scope", "--collect", "--quiet", "sh", "-c", ${JSON.stringify(String(a.command ?? ""))}])`,
        theme: () => `onBegan: if (Themes.current !== ${JSON.stringify(String(a.name ?? ""))}) Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/dux-theme", ${JSON.stringify(String(a.name ?? ""))}])`,
        code: () => String(a.code ?? "")
    };
    const more = [Number(a.after) > 0 ? `after: ${Math.round(a.after * 1000)}` : "", a.pace ? `pace: ${JSON.stringify(a.pace)}` : ""].filter(Boolean).map(p => p + "; ").join("");
    return `    Act { ${more}${parts[deed(a.do)[0]]()} }`;
}

// shared: the way to widgets-shared from the folder it goes in
function write(b, shared, off) {
    const when = {
        change: `    changes: ${code(b.value)}`,
        while: `    on: ${test(b)}`,
        click: "    click: true",
        every: `    every: ${number(b.every, 60)}`,
        start: "    start: true"
    }[b.when];
    return [
        "import QtQuick", "import Quickshell", "import qs.Common", "import qs.Services", `import "${shared}"`, "",
        "// " + tell(b).replace(/\s+/g, " "),
        ...(b.for ? ["// for: " + b.for] : []), ...(off ? ["// off"] : []),
        "// blocks: " + JSON.stringify(b),
        "Rule {",
        when,
        ...(b.only.length ? [`    only: ${b.only.map(test).join(" && ")}`] : []),
        ...(b.when !== "while" ? [`    hold: ${/^=/.test(b.hold) ? number(b.hold, 1.5) + " * 1000" : Math.round(number(b.hold, 1.5) * 1000)}`] : []),
        "", ...b.acts.map(act), "}", ""
    ].join("\n");
}
// What is still to choose, without which it never happens
function lacks(b) {
    const empty = c => !(c.value?.code ?? "").trim();
    return ["change", "while"].includes(b.when) && empty(b) ? "Choose what it waits for: until then it does nothing." : b.only.some(empty) ? "One \"only if\" has nothing chosen: until then it does nothing." : "";
}
// The blocks that a code was made of, or null where it was written or changed by hand
function read(text) {
    const at = /^\/\/ blocks: (\{.*\})$/m.exec(text), shared = /^import "([^"]*widgets-shared)"$/m.exec(text);
    if (!at || !shared)
        return null;
    try {
        const b = JSON.parse(at[1]);
        return write(b, shared[1], isOff(text)) === text ? b : null;
    } catch (e) {
        return null;
    }
}
function isOff(text) {
    return /^\/\/ off$/m.test(text);
}
function turned(text, off) {
    const without = text.replace(/^\/\/ off\n/m, "");
    if (!off)
        return without;
    return /^\/\/ blocks: /m.test(without) ? without.replace(/^\/\/ blocks: /m, "// off\n// blocks: ") : "// off\n" + without;
}
