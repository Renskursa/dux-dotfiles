.pragma library

// How large one pixel of the game is, so that so many across and down fit: a whole number of the screen's pixels, to stay
// sharp, or a part of one where there is no room for that. One of the screen's pixels may be lost to rounding.
function dot(width, height, across, down, dpr) {
    const whole = Math.floor(Math.min((width * dpr + 1) / across, (height * dpr + 1) / down));
    return (whole >= 1 ? whole : Math.max(0.1, Math.min(width * dpr / across, height * dpr / down))) / dpr;
}
