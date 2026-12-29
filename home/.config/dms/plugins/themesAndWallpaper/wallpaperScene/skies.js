.pragma library

// What each kind of weather looks like. 1 is the normal amount.
//   dust: specks in the light   shade: shadows of clouds   dim: a darker wall   mist, front: fog behind and before them
//   rain, snow, hail: how much falls   pace: how fast   wind: at least this many km/h
var looks = {
    clear: { dust: 1 },
    clouds: { dust: 0.6, shade: 0.55 },
    overcast: { shade: 0.6, dim: 0.22 },
    fog: { mist: 1, front: 0.6 },
    drizzle: { rain: 0.5, fine: true, shade: 0.3, mist: 0.25 },
    rain: { rain: 1, shade: 0.4, mist: 0.15 },
    downpour: { rain: 2.4, pace: 1.15, dim: 0.2, mist: 0.45, front: 0.25, wind: 12 },
    sleet: { rain: 0.6, snow: 0.8, pace: 1.3, dim: 0.12, mist: 0.2 },
    hail: { hail: 1, rain: 0.8, dim: 0.28, mist: 0.2, lightning: true },
    flurries: { snow: 0.45 },
    snow: { snow: 1 },
    heavysnow: { snow: 2.6, pace: 1.1, mist: 0.3, front: 0.12 },
    blizzard: { snow: 7, pace: 1.9, mist: 0.7, front: 0.45, wind: 45 },
    thunder: { rain: 1.8, pace: 1.1, dim: 0.32, mist: 0.3, wind: 15, lightning: true }
};
// What can be switched on and off, and what goes with it.
var effects = { rain: ["rain", "hail"], snow: ["snow"], fog: ["mist", "front"], lightning: ["lightning"], dust: ["dust"], clouds: ["shade", "dim"] };
var calm = ["clear", "clouds", "overcast"];

// The weather codes of the WMO, as Open-Meteo and Dux use them.
function kindOf(code, wind) {
    if (code === 0 || code === 1) return "clear";
    if (code === 2) return "clouds";
    if (code === 3) return "overcast";
    if (code === 45 || code === 48) return "fog";
    if (code >= 51 && code <= 55) return "drizzle";
    if ([56, 57, 66, 67].includes(code)) return "sleet";
    if ([65, 82].includes(code)) return "downpour";
    if ((code >= 61 && code <= 63) || code === 80 || code === 81) return "rain";
    if ([73, 75, 86].includes(code) && wind >= 38) return "blizzard";
    if ([75, 86].includes(code)) return "heavysnow";
    if (code === 73) return "snow";
    if ([71, 77, 85].includes(code)) return "flurries";
    if (code === 95) return "thunder";
    if (code === 96 || code === 99) return "hail";
    return "";
}
