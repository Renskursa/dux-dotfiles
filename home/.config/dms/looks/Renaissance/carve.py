#!/usr/bin/env python3
"""Carves the pieces of this look: every ornament is a relief, gilded and lit from the upper left like the painting.

  carve.py [NAME ...]     all of them, or only these; needs numpy, OpenCV and Pillow, and DejaVu Sans for the zodiac

Places are in the units of the cards, one of which is a pixel on a screen 1080 high. The pictures have two for each."""
import os
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).parent
S, OUT = 4, 2  # pixels to a unit while carving, and in the files
GOLD = [(0, '#1c0d05'), (0.22, '#52300f'), (0.45, '#a06f22'), (0.62, '#cf9f45'), (0.8, '#efd188'), (1, '#fff6d6')]
rng = np.random.default_rng(1611)  # the year of The Tempest


def rgb(text):
    return np.array([int(text[i:i + 2], 16) for i in (1, 3, 5)]) / 255


def ramp(t, stops=GOLD):
    at = [s[0] for s in stops]
    return np.dstack([np.interp(t, at, [rgb(s[1])[c] for s in stops]) for c in range(3)])


def noise(shape, size, seed=0):
    r = np.random.default_rng(seed)
    small = r.standard_normal((max(2, int(shape[0] / size) + 2), max(2, int(shape[1] / size) + 2))).astype(np.float32)
    n = cv2.resize(small, (shape[1], shape[0]), interpolation=cv2.INTER_CUBIC)
    return n / (n.std() + 1e-6)


def soft(a, r):
    return cv2.GaussianBlur(a.astype(np.float32), (0, 0), max(0.3, r * S))


def step(d, edge=0.25):
    """1 where d is below 0, with a soft edge"""
    return np.clip(0.5 - d / edge / 2, 0, 1)


class Piece:
    """A relief of w by h units: height, and how much there is of it"""
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.y, self.x = np.mgrid[0:int(h * S), 0:int(w * S)].astype(np.float32) / S + 0.5 / S
        self.high = np.zeros(self.x.shape, np.float32)
        self.mask = np.zeros(self.x.shape, np.float32)

    # === Shapes: how far outside each place is ===
    def box(self, x, y, w, h, r=0):
        dx, dy = np.abs(self.x - x - w / 2) - w / 2 + r, np.abs(self.y - y - h / 2) - h / 2 + r
        return np.hypot(np.maximum(dx, 0), np.maximum(dy, 0)) + np.minimum(np.maximum(dx, dy), 0) - r

    def disc(self, x, y, r):
        return np.hypot(self.x - x, self.y - y) - r

    def poly(self, points):
        inside = np.zeros(self.x.shape, np.uint8)
        cv2.fillPoly(inside, [np.round(np.array(points) * S * 16).astype(np.int32)], 1, shift=4)
        return (cv2.distanceTransform(1 - inside, cv2.DIST_L2, 5) - cv2.distanceTransform(inside, cv2.DIST_L2, 5)) / S

    def arch(self, x, y, w, h):
        """A window with a round top"""
        r = w / 2
        return np.where(self.y < y + r, np.hypot(self.x - x - r, self.y - y - r) - r, self.box(x, y + r - 1, w, h - r + 1))

    # === Building up ===
    def slab(self, d, high, bevel=1.0):
        """A flat piece with slanted edges, on top of what is there"""
        self.high = np.where(d < 0, np.maximum(self.high, high * np.clip(-d / bevel, 0, 1) ** 0.6), self.high)
        self.mask = np.maximum(self.mask, step(d))

    def add(self, d, high, bevel=1.0):
        self.high += high * np.clip(-d / bevel, 0, 1)

    def rail(self, d, at, width, high):
        """A round moulding that follows the outline d"""
        t = (d - at) / (width / 2)
        self.high += high * np.sqrt(np.clip(1 - t * t, 0, 1))

    def groove(self, d, at, width, deep):
        t = (d - at) / (width / 2)
        self.high -= deep * np.sqrt(np.clip(1 - t * t, 0, 1))

    def cut(self, d):
        self.mask *= 1 - step(d)

    def dome(self, x, y, r, high=None, solid=True, base=0):
        """Half a ball"""
        self.leaf(x - r, y, 0, 2 * r, 2 * r, high or r, base, rib=0, power=0.5, solid=solid)

    def leaf(self, x, y, angle, long, wide, high, base=0, rib=0.35, power=None, solid=True):
        """A leaf that begins at x, y"""
        reach = long + wide
        x0, x1 = (int(np.clip(v * S, 0, self.x.shape[1])) for v in (x - reach, x + reach))
        y0, y1 = (int(np.clip(v * S, 0, self.x.shape[0])) for v in (y - reach, y + reach))
        if x0 >= x1 or y0 >= y1:
            return
        at = np.s_[y0:y1, x0:x1]
        c, s = np.cos(angle), np.sin(angle)
        u = ((self.x[at] - x) * c + (self.y[at] - y) * s) / long
        v = (-(self.x[at] - x) * s + (self.y[at] - y) * c) / (wide / 2)
        t = np.clip(u, 0, 1)
        half = np.sqrt(np.clip(4 * t * (1 - t), 0, 1)) if power else (np.sin(np.pi * t ** 0.62) ** 0.9)
        inside = (np.abs(v) < half) & (u > 0) & (u < 1)
        body = np.sqrt(np.clip(1 - (v / np.maximum(half, 1e-3)) ** 2, 0, 1)) * (half ** 0.5 if not power else half)
        body = body - rib * np.exp(-(v / 0.16) ** 2) * half
        self.high[at] = np.where(inside, np.maximum(self.high[at], base + high * body), self.high[at])
        if solid:
            self.mask[at] = np.maximum(self.mask[at], step((np.abs(v) - half) * wide / 2) * (u > 0) * (u < 1))

    def vine(self, points, thick, thin, high=1.0, base=0, solid=True):
        """A round stem along points, from thick to thin"""
        points = np.array(points, float)
        lengths = np.r_[0, np.cumsum(np.hypot(*np.diff(points, axis=0).T))]
        for t in np.arange(0, 1, 0.4 / max(lengths[-1], 1)):
            x, y = (np.interp(t * lengths[-1], lengths, points[:, i]) for i in (0, 1))
            r = thick + (thin - thick) * t
            self.dome(x, y, r, r * high, solid, base)

    def scroll(self, x, y, r, start, turns, way=1, thick=1.6, thin=0.7, high=1.0, base=0, leaves=True, solid=True):
        """A vine that rolls up around x, y, with leaves outside and a flower inside"""
        t = np.linspace(0, 1, 90)
        a, d = start + way * t * turns * 2 * np.pi, r * (1 - 0.82 * t)
        path = np.c_[x + d * np.cos(a), y + d * np.sin(a)]
        self.vine(path, thick, thin, high, base, solid)
        if leaves:
            for k in np.linspace(0.08, 0.6, 5):
                i = int(k * 89)
                out = a[i] + way * 0.75
                self.leaf(*path[i], out, r * 0.62 * (1 - k * 0.5), r * 0.3, thick * 1.1 * high, base, solid=solid)
        self.flower(x, y, r * 0.3, high * thick, base, solid=solid)

    def flower(self, x, y, r, high=1.0, base=0, petals=6, solid=True):
        for i in range(petals):
            self.leaf(x, y, i / petals * 2 * np.pi + 0.3, r, r * 0.85, high, base, solid=solid)
        self.dome(x, y, r * 0.32, high * 1.2, solid, base)

    def write(self, text, x, y, size, high, font='Cinzel.ttf', weight=700, turn=0.0, base=None):
        """Letters around x, y; negative when cut in"""
        side = int(size * S * (1.6 + 0.8 * len(text)))
        image = Image.new('L', (side, side))
        letters = ImageFont.truetype(str(HERE / font) if '/' not in font else font, size * S)
        if weight:
            letters.set_variation_by_axes([weight])
        ImageDraw.Draw(image).text((side / 2, side / 2), text, 255, letters, anchor='mm')
        a = np.asarray(image.rotate(-np.degrees(turn), Image.BICUBIC), np.float32) / 255
        a = cv2.GaussianBlur(a, (0, 0), 0.8)
        whole = np.zeros_like(self.x)
        left, top = round(x * S - side / 2), round(y * S - side / 2)
        x0, y0 = max(0, left), max(0, top)
        part = a[y0 - top:self.x.shape[0] - top, x0 - left:self.x.shape[1] - left]
        whole[y0:y0 + part.shape[0], x0:x0 + part.shape[1]] = part
        self.high += high * whole
        return whole

    # === Finishing ===
    def light(self, strength=1.0, wear=1.0, seed=1):
        h = soft(self.high + 0.05 * wear * noise(self.x.shape, 7, seed) + 0.03 * wear * noise(self.x.shape, 2.5, seed + 1), 0.12)
        gx, gy = cv2.Sobel(h, cv2.CV_32F, 1, 0, ksize=3) / 8 * S * strength, cv2.Sobel(h, cv2.CV_32F, 0, 1, ksize=3) / 8 * S * strength
        n = 1 / np.sqrt(1 + gx * gx + gy * gy)
        lit = (0.48 * gx + 0.62 * gy + 0.72) * n
        glint = np.clip((0.3 * gx + 0.4 * gy + 0.95) * n, 0, 1.08) ** 24
        shade = np.clip((soft(h * self.mask, 3.0) - h) * 0.16, 0, 0.45) + np.clip((soft(h * self.mask, 1.0) - h) * 0.25, 0, 0.3)
        return lit, glint, shade

    def gild(self, stops=GOLD, wear=1.0, seed=1, tone=0.0):
        lit, glint, shade = self.light(wear=wear, seed=seed)
        t = 0.02 + 0.74 * lit + 0.2 * glint * (lit > 0.5) - shade + tone + 0.022 * wear * noise(self.x.shape, 30, seed + 5)
        color = ramp(np.clip(t, 0, 1), stops)
        # Where the leaf is rubbed off, the red clay below it shows.
        worn = np.clip((noise(self.x.shape, 5, seed + 2) * 0.6 + noise(self.x.shape, 40, seed + 3) - 2.0) * 0.9, 0, 0.55)[..., None] * wear
        return color * (1 - worn) + worn * rgb('#7a2c17') * (0.45 + 0.8 * np.clip(lit, 0, 1.2)[..., None])

    def save(self, name, color, alpha=None, shadow=0.0):
        a = self.mask if alpha is None else alpha
        if shadow:
            # Moved without coming in again on the other side, and gone before the picture ends.
            down, right = int(2 * S), int(1.2 * S)
            fall = soft(np.pad(a, ((down, 0), (right, 0)))[:-down, :-right], 2.6) * shadow
            fall *= np.clip(np.minimum(np.minimum(self.x, self.w - self.x), np.minimum(self.y, self.h - self.y)) / 4, 0, 1)
            total = a + fall * (1 - a)
            color = color * (a / np.maximum(total, 1e-4))[..., None] + rgb('#0c0604') * (fall * (1 - a) / np.maximum(total, 1e-4))[..., None]
            a = total
        size = int(self.w * OUT), int(self.h * OUT)
        whole = cv2.resize(np.dstack([color * a[..., None], a]).astype(np.float32), size, interpolation=cv2.INTER_AREA)
        whole[..., :3] /= np.maximum(whole[..., 3:], 1e-4)
        out = np.round(np.clip(whole, 0, 1) * 255).astype(np.uint8)
        (HERE / 'pieces').mkdir(exist_ok=True)
        cv2.imwrite(str(HERE / 'pieces' / f'{name}.png'), out[..., [2, 1, 0, 3]], [cv2.IMWRITE_PNG_COMPRESSION, 9])


def over(under, color, a):
    return under * (1 - a[..., None]) + color * a[..., None]


def eggs(p, x0, y0, x1, y1, step_, r, high, base):
    """Egg and dart along a line"""
    n = max(1, round(np.hypot(x1 - x0, y1 - y0) / step_))
    a = np.arctan2(y1 - y0, x1 - x0)
    for i in range(n):
        x, y = x0 + (x1 - x0) * (i + 0.5) / n, y0 + (y1 - y0) * (i + 0.5) / n
        p.dome(x, y, r, high, False, base)
        dx, dy = (x1 - x0) / n / 2, (y1 - y0) / n / 2
        p.leaf(x + dx - r * np.sin(a), y + dy + r * np.cos(a), a - np.pi / 2, 2 * r, r * 0.6, high * 0.7, base, solid=False)


# === Paper ===
def parchment(p, d, seed=3, dark=1.0):
    """A skin with a rough edge along d; gives its colour and shape"""
    s = p.x.shape
    edge = d + 0.55 * noise(s, 14, seed) + 0.3 * noise(s, 5, seed + 1) + 0.8 * noise(s, 90, seed + 2)
    a = step(edge + 1.2)
    t = 0.72 + 0.035 * noise(s, 160, seed + 3) + 0.03 * noise(s, 40, seed + 4) + 0.018 * noise(s, 3, seed + 5)
    t -= 0.34 * dark * np.exp(np.minimum(edge + 1, 0) / 7) + 0.12 * dark * np.exp(np.minimum(edge + 1, 0) / 30)
    color = ramp(np.clip(t, 0, 1), [(0, '#5a3a1a'), (0.35, '#a67f4a'), (0.6, '#dcc391'), (0.8, '#efdfb8'), (1, '#f8edd0')])
    fibre = cv2.GaussianBlur(np.random.default_rng(seed).standard_normal(s).astype(np.float32), (0, 0), sigmaX=9, sigmaY=0.8)
    return color * (1 + 0.012 * fibre / fibre.std())[..., None], a


def lapis(p, seed=8):
    s = p.x.shape
    t = 0.42 + 0.08 * noise(s, 60, seed) + 0.05 * noise(s, 12, seed + 1) + 0.03 * noise(s, 3, seed + 2)
    return ramp(np.clip(t, 0, 1), [(0, '#0b1220'), (0.4, '#1d2c42'), (0.7, '#334a68'), (1, '#6480a0')])


# === The pieces ===
ROMAN = ['XII', 'I', 'II', 'III', 'IIII', 'V', 'VI', 'VII', 'VIII', 'IX', 'X', 'XI']


def dial():
    """An astrolabe, 560 wide: hours outside, the zodiac inside, glazed blue so that the sea shows through"""
    p = Piece(560, 560)
    c = 280
    r, a = np.hypot(p.x - c, p.y - c), np.arctan2(p.y - c, p.x - c)
    ring = np.maximum(r - 268, 196 - r)
    p.slab(ring, 5, 2)
    for at, wide, high in ((262, 7, 3), (253, 2.4, 1.2), (203, 6, 2.6), (211, 2, 1)):
        p.rail(r, at, wide, high)
    enamel = step(np.maximum(r - 249, 214 - r))
    p.high -= 1.6 * enamel
    # Beads around the outside.
    for i in range(120):
        t = i / 120 * 2 * np.pi
        p.dome(c + 262 * np.cos(t), c + 262 * np.sin(t), 4.3 if i % 5 == 0 else 2.6, 3.4, False, 7)
    raised = np.zeros_like(r)
    for i, text in enumerate(ROMAN):
        t = i / 12 * 2 * np.pi - np.pi / 2
        raised = np.maximum(raised, p.write(text, c + 229 * np.cos(t), c + 229 * np.sin(t), 27, 1.8, turn=t + np.pi / 2))
    # All sixty at once: how far each place is from the nearest one.
    nearest = np.round(a / (np.pi / 30))
    off = a - nearest * np.pi / 30
    tick = step(np.maximum(np.abs(r * np.sin(off)) - np.where(nearest % 5 == 0, 1.1, 0.5), np.maximum(r * np.cos(off) - 249, 243.5 - r * np.cos(off))))
    raised = np.maximum(raised, tick)
    p.high += tick * 1.2
    for i in range(12):  # a flower between the hours
        t = (i + 0.5) / 12 * 2 * np.pi
        was = p.high.copy()
        p.flower(c + 229 * np.cos(t), c + 229 * np.sin(t), 5, 1.8, 4.2, solid=False)
        raised = np.maximum(raised, np.clip((p.high - was) * 3, 0, 1))
    # The zodiac.
    p.slab(np.maximum(r - 152, 116 - r), 4, 1.5)
    p.rail(r, 149.5, 5, 1.8)
    p.rail(r, 118.5, 5, 1.8)
    band = step(np.maximum(r - 145, 123 - r))
    p.high -= 1.2 * band
    signs = np.zeros_like(r)
    for i in range(12):
        t = -(i + 0.5) / 12 * 2 * np.pi + np.pi  # Aries begins on the left, and they go around as in the sky
        signs = np.maximum(signs, p.write(chr(0x2648 + i), c + 134 * np.cos(t), c + 134 * np.sin(t), 18, 1.5, '/usr/share/fonts/TTF/DejaVuSans.ttf', 0, t + np.pi / 2))
        t = -i / 12 * 2 * np.pi + np.pi
        across, along = -(p.x - c) * np.sin(t) + (p.y - c) * np.cos(t), (p.x - c) * np.cos(t) + (p.y - c) * np.sin(t)
        line = step(np.maximum(np.abs(across) - 0.7, np.maximum(along - 146, 122 - along)))
        signs, p.high = np.maximum(signs, line), p.high + line * 1.2
    # What holds them together: one vine that winds between the rings, rolling up at every turn.
    k = np.linspace(0, 2 * np.pi, 400)
    p.vine(np.c_[c + (174 + 18 * np.cos(8 * k)) * np.cos(k), c + (174 + 18 * np.cos(8 * k)) * np.sin(k)], 2.1, 2.1, 1.2)
    for i in range(16):
        t = i / 16 * 2 * np.pi
        p.scroll(c + 174 * np.cos(t), c + 174 * np.sin(t), 17, t + (np.pi if i % 2 else 0), 1.3, -1 if i % 2 else 1, 2.0, 0.9, 1.3)
    for i in range(4):
        t = (i + 0.5) / 4 * 2 * np.pi
        p.leaf(c + 118 * np.cos(t), c + 118 * np.sin(t), t + np.pi, 34, 12, 3, 1)
        p.vine([(c + 40 * np.cos(t), c + 40 * np.sin(t)), (c + 118 * np.cos(t), c + 118 * np.sin(t))], 1.5, 2.0, 1.2)
    p.slab(np.maximum(r - 46, 38 - r), 3, 1.2)
    p.rail(r, 42, 5, 1.6)
    for i in range(24):  # the rose in the middle
        t = i / 24 * 2 * np.pi
        p.leaf(c + 12 * np.cos(t), c + 12 * np.sin(t), t, 27 if i % 2 else 22, 6.5, 2.4, 0.5)
    p.slab(p.disc(c, c, 16), 4, 3)

    gold = p.gild()
    blue = lapis(p) * (0.75 + 0.4 * np.clip(p.light()[0], 0, 1.3))[..., None]
    gold = over(gold, blue, enamel * (1 - np.clip(raised, 0, 1)))
    red = np.clip(blue * 0 + rgb('#6d2114') * (0.7 + 0.45 * np.clip(p.light()[0], 0, 1.3))[..., None], 0, 1)
    gold = over(gold, red, band * (1 - np.clip(signs, 0, 1)))
    # Glass, with stars.
    glass = 0.5 * step(r - 200)
    stars = np.zeros_like(r)
    for _ in range(90):
        t, d = rng.uniform(0, 2 * np.pi), np.sqrt(rng.uniform(0.05, 1)) * 194
        x, y, s = c + d * np.cos(t), c + d * np.sin(t), rng.uniform(0.5, 1.5)
        at = np.s_[int((y - 5) * S):int((y + 5) * S), int((x - 5) * S):int((x + 5) * S)]
        dx, dy = np.abs(p.x[at] - x), np.abs(p.y[at] - y)
        stars[at] = np.maximum(stars[at], np.clip(1.2 - (np.sqrt(dx) + np.sqrt(dy)) / np.sqrt(s * 2.2), 0, 1))
    under = over(lapis(p, 21) * 0.62, np.broadcast_to(rgb('#f6dc97'), gold.shape), stars)
    fall = soft(np.roll(p.mask, (3 * S, 2 * S), (0, 1)), 2.5) * step(r - 200) * 0.4
    whole = np.maximum(glass, np.maximum(stars * 0.9, fall))
    a = p.mask + whole * (1 - p.mask)
    under = over(under, np.broadcast_to(rgb('#050810'), gold.shape), fall)
    p.save('dial', (gold * p.mask[..., None] + under * (whole * (1 - p.mask))[..., None]) / np.maximum(a, 1e-4)[..., None], a, 0.55)


def sun(p, x, y, r, high=3):
    for i in range(16):
        t = i / 16 * 2 * np.pi
        if i % 2:
            p.leaf(x + r * 0.7 * np.cos(t), y + r * 0.7 * np.sin(t), t, r * 1.05, r * 0.36, high * 0.8)
        else:  # the wavy ones
            k = np.linspace(0, 1, 12)
            d, side = r * (0.8 + 1.15 * k), r * 0.12 * np.sin(k * 2 * np.pi)
            p.vine(np.c_[x + d * np.cos(t) - side * np.sin(t), y + d * np.sin(t) + side * np.cos(t)], r * 0.15, r * 0.03, 1.4)
    p.slab(p.disc(x, y, r), high, r * 0.5)
    p.rail(p.disc(x, y, 0), r * 0.92, r * 0.16, high * 0.3)
    # A face.
    for side in (-1, 1):
        p.dome(x + side * r * 0.32, y - r * 0.12, r * 0.13, high * 0.25, False, high)
        p.vine([(x + side * r * 0.52, y - r * 0.28), (x + side * r * 0.32, y - r * 0.38), (x + side * r * 0.12, y - r * 0.26)], r * 0.05, r * 0.05, 2, high, False)
        p.dome(x + side * r * 0.45, y + r * 0.25, r * 0.18, high * 0.14, False, high)
    p.leaf(x, y - r * 0.28, np.pi / 2, r * 0.6, r * 0.24, high * 0.35, high, 0, solid=False)
    p.vine([(x - r * 0.24, y + r * 0.46), (x, y + r * 0.54), (x + r * 0.24, y + r * 0.46)], r * 0.06, r * 0.06, 2, high, False)


def hands():
    """Both point up, and turn around the middle of the picture's bottom part"""
    p = Piece(70, 260)  # turns at 35, 225
    p.vine([(35, 225), (35, 60)], 2.8, 2.0, 1.5)
    sun(p, 35, 128, 13)
    for side in (-1, 1):
        p.leaf(35, 84, -np.pi / 2 + side * 0.8, 20, 8, 3)
        p.scroll(35 + side * 8, 178, 7, np.pi / 2 - side * np.pi / 2, 1.0, side, 1.3, 0.6, 1.4, leaves=False)
    p.leaf(35, 82, -np.pi / 2, 40, 13, 4, 1)
    p.leaf(35, 222, np.pi / 2, 34, 13, 4, 1)
    p.save('hour', p.gild(tone=0.08, wear=0.5), shadow=0.7)

    p = Piece(50, 300)  # turns at 25, 255
    p.vine([(25, 255), (25, 40)], 2.3, 1.3, 1.5)
    p.leaf(25, 46, -np.pi / 2, 38, 8, 3.2, 1)
    for side in (-1, 1):
        p.leaf(25, 56, -np.pi / 2 + side * 0.75, 17, 6, 2.6)
        p.leaf(25, 56, np.pi / 2 - side * 0.6, 12, 5, 2)
    p.dome(25, 54, 3.6, 4)
    p.leaf(25, 150, -np.pi / 2, 30, 8, 3, 1)
    p.leaf(25, 150, np.pi / 2, 30, 8, 3, 1)
    p.leaf(25, 250, np.pi / 2, 40, 9, 3.4, 1)
    p.save('minute', p.gild(tone=0.1, wear=0.5), shadow=0.7)

    p = Piece(28, 28)
    p.slab(p.disc(14, 14, 11), 4, 3)
    p.flower(14, 14, 10, 2.5, 4)
    p.save('pin', p.gild(tone=0.05, wear=0.5), shadow=0.6)

    p = Piece(44, 44)
    sun(p, 22, 22, 10, 2.6)
    p.save('sun', p.gild(tone=0.12, wear=0.3), shadow=0.6)


def moon():
    """Its phases next to each other, 32 of them from new to new, each 36 wide"""
    n, w = 32, 36
    p = Piece(n * w, w)
    color, alpha = np.zeros((*p.x.shape, 3)), np.zeros_like(p.x)
    face = 0.8 + 0.1 * noise((w * S, w * S), 22, 4) + 0.05 * noise((w * S, w * S), 8, 5)
    for i in range(n):
        at = np.s_[:, i * w * S:(i + 1) * w * S]
        x, y = (p.x[at] - (i + 0.5) * w) / 12.5, (p.y[at] - w / 2) / 12.5
        z = np.sqrt(np.clip(1 - x * x - y * y, 0, 1))
        t = i / n * 2 * np.pi
        lit = np.clip((x * np.sin(t) - z * np.cos(t)) * 3 + 0.1, 0, 1) * (0.55 + 0.45 * z)
        silver = ramp(np.clip(face, 0, 1), [(0, '#6f7480'), (0.6, '#b9bcc0'), (1, '#fbf6e6')])
        color[at] = rgb('#0c1424') * (0.7 + z[..., None]) * (1 - lit[..., None]) + silver * lit[..., None]
        rim = np.hypot(x, y) * 12.5
        edge = np.sqrt(np.clip(1 - ((rim - 13.6) / 2) ** 2, 0, 1))
        ringed = ramp(np.clip(0.45 + 0.4 * edge - 0.03 * (x + y) * 12.5 * np.sign(rim - 13.6), 0, 1))
        color[at] = over(color[at], ringed, step(np.abs(rim - 13.6) - 1.9))
        alpha[at] = step(rim - 15.5)
    p.save('moon', np.clip(color, 0, 1), alpha, 0.5)


def ribbon():
    """A strip of parchment with folded ends, 470 by 74"""
    p = Piece(470, 74)
    bend = 5 * np.sin((p.x - 235) / 235 * np.pi * 0.5) ** 2
    color, alpha = np.zeros((*p.x.shape, 3)), np.zeros_like(p.x)
    for side in (-1, 1):  # the ends, behind
        x = (p.x - 235) * side
        d = np.maximum(np.maximum(165 - x, np.abs(p.y - 47 + 2 * np.sin(x / 9)) - 17), x - 226 + 13 * (1 - np.abs(p.y - 47) / 17))
        skin, a = parchment(p, d, 30 + side)
        fold = np.clip((x - 165) / 30, 0, 1)
        color, alpha = over(color, skin * (0.42 + 0.42 * fold)[..., None] * rgb('#fff0dc'), a), np.maximum(alpha, a)
    d = np.maximum(np.abs(p.x - 235) - 190, np.abs(p.y - 31 - bend) - 20)
    skin, a = parchment(p, d, 41, 0.8)
    x = np.abs(p.x - 235)
    skin = skin * (1 - 0.3 * np.clip((x - 150) / 40, 0, 1) ** 2 + 0.07 * np.exp(-((x - 135) / 14) ** 2))[..., None]
    line = step(np.abs(np.abs(p.y - 31 - bend) - 15.5) - 0.35) * step(x - 180)
    skin = over(skin, np.broadcast_to(rgb('#8e2a1a'), skin.shape), line * 0.75)
    color, alpha = over(color, skin, a), np.maximum(alpha, a)
    p.save('ribbon', np.clip(color, 0, 1), alpha, 0.6)


def column(p, x, y0, y1, w, base):
    """A fluted column with its capital, x is its middle"""
    d = np.maximum(np.abs(p.x - x) - w / 2, np.maximum(y0 + 16 - p.y, p.y - y1 + 8))
    round_ = np.sqrt(np.clip(1 - ((p.x - x) / (w / 2)) ** 2, 0, 1))
    flutes = 0.9 * np.abs(np.sin((p.x - x) / w * 5 * np.pi))
    p.high = np.where(d < 0, base + 5 * round_ + flutes, p.high)
    p.mask = np.maximum(p.mask, step(d))
    for y, wide, tall in ((y1 - 7, w + 3, 5), (y1 - 3, w + 7, 6), (y0 + 1.5, w + 9, 4), (y0 + 17, w + 2, 3)):
        p.slab(p.box(x - wide / 2, y - tall / 2, wide, tall, 1), base + 6, 2)
    for k in (-1, 0, 1):
        p.leaf(x + k * w * 0.3, y0 + 17, -np.pi / 2 + k * 0.35, 13, 8, 4, base + 4)
    for k in (-1, 1):
        p.scroll(x + k * w * 0.42, y0 + 6, 3.4, 0, 1, k, 1, 0.5, 1.3, base + 5, leaves=False)


def tabernacle():
    """The frame of the music card, 310 by 440: a window of 200 at 55, 96 and below it a panel of 262 by 116 at 24, 310"""
    p = Piece(310, 440)
    # Pediment
    roof = p.poly([(155, 4), (300, 62), (10, 62)])
    p.slab(roof, 5, 1.5)
    p.rail(roof, -4, 7, 3)
    p.rail(roof, -10, 3, 1.4)
    p.high -= 2.5 * step(roof + 13)
    was = p.high.copy()
    sun(p, 155, 42, 9, 3)
    for side in (-1, 1):
        p.scroll(155 + side * 38, 48, 8, np.pi / 2 + side * 0.5, 1.1, -side, 1.4, 0.6, 1.3, 2.5, solid=False)
        p.scroll(155 + side * 62, 52, 5, np.pi / 2 + side * 0.5, 1.1, -side, 1.1, 0.5, 1.3, 2.5, solid=False)
    tympanum = step(roof + 13) * (1 - np.clip((p.high - was) * 3, 0, 1))
    # Entablature
    p.slab(p.box(4, 60, 302, 8, 1), 9, 2)
    p.slab(p.box(10, 67, 290, 20), 6, 1.2)
    eggs(p, 12, 73, 298, 73, 8, 2.9, 2.6, 6)
    p.rail(p.y, 84, 4, 1.6)
    # The wall, with its opening
    p.slab(p.box(16, 86, 278, 216), 4, 1)
    hole = p.box(55, 96, 200, 200)
    p.rail(hole, 6.5, 7, 3)
    p.rail(hole, 1.5, 3, 1.4)
    for x in (30, 280):
        column(p, x, 88, 302, 19, 4)
    # Predella
    p.slab(p.box(6, 300, 298, 134, 1.5), 7, 2)
    panel = p.box(24, 310, 262, 114, 1)
    p.rail(panel, 9, 7, 2.4)
    p.rail(panel, 2, 3.4, 1.8)
    for x in (15, 295):
        for y in (309, 425):
            p.flower(x, y, 6.5, 2.4, 7.5, solid=False)
    p.slab(p.box(2, 430, 306, 9, 2), 9, 2.5)
    p.high = np.where(panel < 0, 3.0, p.high)
    p.cut(hole)
    color = p.gild(seed=11)
    lit = np.clip(p.light()[0], 0, 1.3)[..., None]
    blue = lapis(p, 50)
    color = over(color, blue * (0.7 + 0.4 * lit), tympanum)
    inner = np.clip(-panel, 0, 60)
    color = over(color, blue * (0.72 - 0.35 * np.exp(-inner / 5))[..., None], step(panel))
    # The frame's shadow falls on the picture.
    fall = 0.75 * np.exp(-np.clip(np.minimum(p.x - 55, p.y - 96), 0, None) / 4) * step(hole) + 0.25 * np.exp(-np.clip(-hole, 0, None) / 3) * step(hole)
    fall = np.clip(fall, 0, 0.85) * (1 - p.mask)
    a = p.mask + fall
    color = (color * p.mask[..., None] + rgb('#080402') * fall[..., None]) / np.maximum(a, 1e-4)[..., None]
    p.save('tabernacle', color, a, 0.55)


def triptych():
    """The frame of the games, 440 by 236: arched windows, 176 by 150 at 132, 18 and 92 by 138 at 22, 34 and 326, 34"""
    p = Piece(440, 236)
    middle, wings = p.arch(132, 18, 176, 150), [p.arch(22, 42, 92, 130), p.arch(326, 42, 92, 130)]
    for x, w in zip((8, 312), wings):
        d = np.maximum(p.arch(x, 28, 120, 160), 0 * p.x - 99)
        p.slab(d, 5, 1.5)
        p.rail(d, -4, 6, 2.6)
        p.rail(w, 1.8, 3.4, 1.8)
        p.rail(w, 5.5, 2, 1)
    body = p.arch(118, 4, 204, 184)
    p.high = np.where(body < 0, 0, p.high)
    p.slab(body, 8, 2)
    p.rail(body, -4, 7, 3)
    p.rail(middle, 2, 4, 2)
    p.rail(middle, 7, 2, 1)
    for i in range(33):  # pearls in the arch
        t = np.pi + i / 32 * np.pi
        p.dome(220 + 94.5 * np.cos(t), 106 + 94.5 * np.sin(t), 2.1, 1.8, False, 8)
    for y in range(112, 184, 6):
        for x in (125.5, 314.5):
            p.dome(x, y, 2.1, 1.8, False, 8)
    for x in (120, 320):  # hinges
        for y in (124, 168):
            p.slab(p.box(x - 3, y - 6, 6, 12, 2), 11, 2.5)
    # The step below, with room for a name
    p.slab(p.box(2, 182, 436, 50, 2), 8, 2)
    plate = p.box(20, 191, 400, 32, 1)
    p.rail(plate, 5, 5, 2)
    p.rail(plate, 1, 2.4, 1.4)
    for x in (10.5, 429.5):
        p.flower(x, 207, 6.5, 2.4, 8, solid=False)
    p.high = np.where(plate < 0, 4.0, p.high)
    for w in (middle, *wings):
        p.cut(w)
    color = p.gild(seed=23)
    inner = np.clip(-plate, 0, 60)
    color = over(color, lapis(p, 60) * (0.72 - 0.35 * np.exp(-inner / 4))[..., None], step(plate))
    fall = np.zeros_like(p.x)
    for w in (middle, *wings):
        near = np.roll(1 - step(w), (4 * S, 3 * S), (0, 1))
        fall = np.maximum(fall, (0.85 * soft(near, 2.4)) * step(w))
    fall *= 1 - p.mask
    a = p.mask + fall
    color = (color * p.mask[..., None] + rgb('#080402') * fall[..., None]) / np.maximum(a, 1e-4)[..., None]
    p.save('triptych', color, a, 0.55)


def letter():
    """The chat, 310 by 430"""
    p = Piece(310, 430)
    skin, a = parchment(p, p.box(3, 3, 304, 424, 2), 71)
    p.save('letter', np.clip(skin, 0, 1), a, 0.6)


def leaf_():
    """A page for what the AI tools do, 330 by 236, with a painted border on the left and room from 62"""
    p = Piece(330, 236)
    skin, a = parchment(p, p.box(3, 3, 324, 230, 2), 83)
    was = np.full((*p.x.shape, 3), 0.0)
    ink = np.zeros_like(p.x)
    paints = ['#23467c', '#a93220', '#3f6b3a', '#23467c', '#a93220']
    v = Piece(330, 236)
    stem = [(34 + 7 * np.sin(t * 2.5 * np.pi), 222 - 206 * t) for t in np.linspace(0, 1, 60)]
    v.vine(stem, 1.3, 0.7, 1.5)
    was, ink = v.gild(wear=0), v.mask.copy()
    for i in range(15):
        t = (i + 0.5) / 15
        x, y = 34 + 7 * np.sin(t * 2.5 * np.pi), 222 - 206 * t
        side = 1 if i % 2 else -1
        q = Piece(330, 236)
        q.leaf(x, y, -np.pi / 2 + side * 1.05, 19, 10, 2.2)
        q.leaf(x, y, -np.pi / 2 + side * 0.4, 13, 6, 1.6)
        c = rgb(paints[i % 5]) * (0.62 + 0.6 * np.clip(q.light(wear=0)[0], 0, 1.2))[..., None]
        was, ink = over(was, np.clip(c, 0, 1), q.mask), np.maximum(ink, q.mask)
        g = Piece(330, 236)
        g.dome(x + side * 14, y + 6, 2.3, 2.6)
        was, ink = over(was, g.gild(wear=0, tone=0.1), g.mask), np.maximum(ink, g.mask)
    bar = Piece(330, 236)  # a golden rule beside it
    d = bar.box(56, 14, 2.4, 208, 1)
    bar.slab(d, 1.4, 1)
    was, ink = over(was, bar.gild(wear=0), bar.mask), np.maximum(ink, bar.mask)
    p.save('leaf', np.clip(over(skin, was, ink), 0, 1), a, 0.6)


def wax(name, draw, color, size=64):
    """A seal; draw puts something on it"""
    p = Piece(size, size)
    c = size / 2
    a = np.arctan2(p.y - c, p.x - c)
    k = size / 64
    wobble = k * (1.5 * np.sin(3 * a + 1) + 1.1 * np.sin(5 * a + 2.2) + 0.7 * np.sin(8 * a))
    d = p.disc(c, c, 27 * k) + wobble
    p.slab(d, 5 * k, 6 * k)
    ring = p.disc(c, c, 19.5 * k)
    p.high -= 2.2 * k * soft(step(ring), 0.5 * k)
    p.rail(ring, 0.8 * k, 3 * k, 0.9 * k)
    draw(p, c, k)
    lit, glint, shade = p.light(1.0, 0.5, 5)
    t = 0.05 + 0.62 * lit - shade * 0.8
    dark, mid, light = color
    skin = ramp(np.clip(t, 0, 1), [(0, dark), (0.5, mid), (1, light)]) + 0.5 * (np.clip(glint, 0, 1) ** 2 * (lit > 0.85))[..., None] * 0.6
    p.save(name, np.clip(skin, 0, 1), shadow=0.6)


RED, BLUE_WAX = ('#2c0503', '#a3200f', '#e8644a'), ('#060c18', '#1f3a66', '#6d93c4')


def seals():
    def ship(p, c, k):
        base = 2.8 * k
        hull = p.poly([(c - 12 * k, c + 4 * k), (c + 13 * k, c + 2 * k), (c + 8 * k, c + 10 * k), (c - 8 * k, c + 10 * k)])
        p.add(hull, 1.6 * k, 1.5 * k)
        p.vine([(c, c + 4 * k), (c, c - 13 * k)], 0.7 * k, 0.6 * k, 1.5, base, False)
        for x0, y0, w, h in ((-9, -9, 8, 11), (1.5, -11, 9, 13)):
            p.leaf(c + (x0 + w / 2) * k, c + (y0 + h) * k, -np.pi / 2, h * k, w * k * 1.1, 2 * k, base, 0, solid=False)
        p.vine([(c - 14 * k + i * k, c + 13 * k + 1.2 * k * np.sin(i * 0.9)) for i in range(29)], 0.7 * k, 0.7 * k, 1.5, base, False)
    wax('seal', ship, RED, 72)
    wax('sealblue', ship, BLUE_WAX, 72)
    wax('bead', lambda p, c, k: p.flower(c, c, 14 * k, 2.4 * k, 2.8 * k, solid=False), RED, 26)


def coins():
    """Buttons, 40 wide"""
    signs = {
        'play': [[(-4.5, -7), (8, 0), (-4.5, 7)]], 'pause': [[(-6, -7), (-2, -7), (-2, 7), (-6, 7)], [(2, -7), (6, -7), (6, 7), (2, 7)]],
        'next': [[(-6, -6), (4, 0), (-6, 6)], [(4, -6), (6.6, -6), (6.6, 6), (4, 6)]], 'previous': [[(6, -6), (-4, 0), (6, 6)], [(-4, -6), (-6.6, -6), (-6.6, 6), (-4, 6)]]}
    for name, shapes in signs.items():
        p = Piece(40, 40)
        d = p.disc(20, 20, 17)
        p.slab(d, 4, 2)
        p.rail(d, -2, 3.6, 1.4)
        for i in range(36):
            p.dome(20 + 12.8 * np.cos(i / 18 * np.pi), 20 + 12.8 * np.sin(i / 18 * np.pi), 0.8, 0.7, False, 4)
        sign = np.zeros_like(p.x)
        for s in shapes:
            e = p.poly([(20 + x * 0.9, 20 + y * 0.9) for x, y in s])
            p.add(e, 1.8, 1.2)
            sign = np.maximum(sign, step(e))
        gold = p.gild(tone=0.04, wear=0.4, seed=31)
        p.save('coin' + name, over(gold, rgb('#7c1f12') * (0.55 + 0.65 * np.clip(p.light(wear=0)[0], 0, 1.3))[..., None], sign), shadow=0.6)


def cartouche():
    """The lock screen's shield, 620 by 300, with room inside from 70, 60 to 550, 240"""
    p = Piece(620, 300)
    d = p.box(40, 36, 540, 228, 26)
    for cx, cy in ((40, 36), (580, 36), (40, 264), (580, 264)):  # hollow corners
        d = np.maximum(d, 34 - np.hypot(p.x - cx, p.y - cy))
    p.slab(d, 7, 2)
    p.rail(d, -5, 9, 3.4)
    p.rail(d, -13, 3.5, 1.6)
    field = step(d + 17)
    p.high -= 3.5 * field
    was = p.high.copy()
    for sx in (-1, 1):
        for sy in (-1, 1):
            x, y = 310 + sx * 268, 150 + sy * 112
            p.scroll(x, y, 21, np.arctan2(-sy, -sx) + 0.4 * sx * sy, 1.25, sx * sy, 3.6, 1.4, 1.5, 2)
            p.leaf(x - sx * 16, y + sy * 6, 0 if sx < 0 else np.pi, 74, 17, 5, 4)
            p.leaf(x + sx * 4, y - sy * 18, -sy * np.pi / 2, 58, 15, 5, 4)
    for sy in (-1, 1):
        y = 150 + sy * 116
        for k in (-1, 1):
            p.scroll(310 + k * 40, y, 13, np.pi / 2 - k * np.pi / 2, 1.15, k * sy, 2.6, 1.1, 1.5, 3)
            p.leaf(310 + k * 52, y, 0 if k > 0 else np.pi, 54, 13, 4, 3)
    sun(p, 310, 32, 14, 6)
    for i in range(7):  # a shell below
        t = np.pi / 2 + (i - 3) * 0.36
        p.leaf(310, 250, t, 36, 13, 5, 5)
    p.dome(310, 252, 7, 7, True, 6)
    field *= 1 - np.clip((p.high - was) * 2, 0, 1)
    color = p.gild(seed=41)
    inner = np.clip(-d - 17, 0, 90)
    color = over(color, lapis(p, 90) * (0.7 - 0.35 * np.exp(-inner / 8))[..., None], field)
    p.save('cartouche', color, shadow=0.6)


PIECES = dict(dial=dial, hands=hands, moon=moon, ribbon=ribbon, tabernacle=tabernacle, triptych=triptych, letter=letter, leaf=leaf_, seals=seals, coins=coins, cartouche=cartouche)
if __name__ == '__main__':
    # Next to each other, but not all at once: a large one takes about a gigabyte.
    cv2.setNumThreads(1)
    with ProcessPoolExecutor(min(3, os.cpu_count() or 1)) as pool:
        for name, done in [(n, pool.submit(PIECES[n])) for n in sys.argv[1:] or PIECES]:
            done.result()
            print(name)
