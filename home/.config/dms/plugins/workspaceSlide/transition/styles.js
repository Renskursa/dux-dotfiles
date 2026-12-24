.pragma library
// How workspaces change, by name. A theme has the one called as its window effect, or "transition" in its theme.json.
// motion: how niri moves the workspaces, and what the drawing follows. A spring, because only that goes on as fast as the
//         fingers let go. A lower stiffness is slower, a damping below 1 bounces.
// The drawing starts and ends with that movement: see unfolded().
var styles = {
    dissolve: { title: "Dissolve", about: "a soft edge of light", motion: { damping: 1, stiffness: 420 } },
    burn: { title: "Burn", about: "a line of fire that leaves embers", motion: { damping: 1, stiffness: 330 } },
    frost: { title: "Frost", about: "ice that grows, breaks and melts", motion: { damping: 1, stiffness: 380 } },
    rain: { title: "Rain", about: "a sheet of water that splashes", motion: { damping: 1, stiffness: 460 } },
    petals: { title: "Petals", about: "a gust of petals", motion: { damping: 1, stiffness: 250 } },
    beam: { title: "Beam", about: "the light of a lighthouse that sweeps by", motion: { damping: 1, stiffness: 280 } },
    snow: { title: "Snow", about: "a flurry over a drift of powder", motion: { damping: 1, stiffness: 270 } },
    warp: { title: "Warp", about: "stars that draw out into lines", motion: { damping: 0.9, stiffness: 440 } },
    fog: { title: "Fog", about: "a bank of fog that thins out", motion: { damping: 1, stiffness: 240 } },
    wave: { title: "Wave", about: "the Great Wave, with claws of foam", motion: { damping: 0.88, stiffness: 230 } },
    pixelate: { title: "Pixelate", about: "blocks of stone that crumble", motion: { damping: 1, stiffness: 540 } },
    crt: { title: "CRT", about: "the picture rolls, as on an old television", motion: { damping: 1, stiffness: 440 } },
    glitch: { title: "Glitch", about: "bands that slip and lose their colours", motion: { damping: 0.9, stiffness: 620 } }
};

// Where a spring is after some seconds. The same sums as niri's.
function moved(motion, from, to, speed, t) {
    if (t <= 0)
        return from;
    const own = Math.sqrt(motion.stiffness), beta = Math.min(motion.damping, 1) * own, x = from - to, left = Math.exp(-beta * t);
    if (motion.damping >= 1)
        return to + left * (x + (beta * x + speed) * t);
    const turn = Math.sqrt(own * own - beta * beta);
    return to + left * (x * Math.cos(turn * t) + (beta * x + speed) / turn * Math.sin(turn * t));
}
// Seconds until it is as good as there.
function lasts(motion) {
    return 6.6 / (Math.min(motion.damping, 1) * Math.sqrt(motion.stiffness));
}
// How much there is of the drawing, 0 to 1, with the workspaces somewhere between low and high: nothing while one fills the
// screen, more as the gap comes in from the edge, all of it around the middle, and less again as the gap goes out.
function unfolded(at, low, high) {
    const inside = Math.max(low, Math.min(high, at)), part = inside - Math.floor(inside), x = Math.min(1, Math.min(part, 1 - part) / 0.36);
    return x * x * (3 - 2 * x);
}
function faster(motion, times) {
    return { damping: motion.damping, stiffness: Math.round(motion.stiffness * times * times) };
}

// A swipe beyond the last workspace gives a little, and how much that takes from its speed.
function band(least, most, at) {
    const inside = Math.max(least, Math.min(most, at)), beyond = Math.abs(at - inside);
    return inside + (at < inside ? -1 : 1) * (1 - 1 / (beyond * 0.5 / 0.05 + 1)) * 0.05;
}
function give(least, most, at) {
    const beyond = Math.abs(at - Math.max(least, Math.min(most, at)));
    return beyond ? 0.5 * 0.05 * 0.05 / Math.pow(0.5 * beyond + 0.05, 2) : 1;
}

// For niri, and back from what Dux wrote for it.
function kdl(motion) {
    return `spring damping-ratio=${motion.damping.toFixed(2)} stiffness=${motion.stiffness} epsilon=0.0001`;
}
function read(text) {
    const spring = /workspace-switch \{\s*spring damping-ratio=([\d.]+) stiffness=([\d.]+)/.exec(text);
    return spring ? { damping: Number(spring[1]), stiffness: Number(spring[2]) } : { damping: 1, stiffness: 1000 };
}

// Fingers on a touchpad come in uneven steps, and not when a frame is due. This follows them smoothly: a guess at where
// they are and how fast they go, put right a little with each step. Times are in seconds.
function follow(track, t, position, arrived) {
    const late = arrived - t;
    if (!track || t - track.t > 0.06)
        return { t: t, at: position, speed: 0, late: Math.min(late, track?.late ?? late) };
    const time = Math.max(0.001, t - track.t), guess = track.at + track.speed * time, off = position - guess;
    return { t: t, at: guess + 0.5 * off, speed: track.speed + 0.25 * off / time, late: Math.min(late, track.late) };
}
// Where they are at a moment. Fingers that lie still send nothing, so then the guess calms down.
function foresee(track, now) {
    if (!track)
        return { at: 0, speed: 0 };
    const silent = Math.max(0, now - track.late - track.t), calm = Math.exp(-Math.max(0, silent - 0.02) / 0.02);
    return { at: track.at + track.speed * calm * Math.min(0.06, silent), speed: track.speed * calm };
}
