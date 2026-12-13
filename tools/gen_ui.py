#!/usr/bin/env python3
"""Draws the UI skin (nine-patch panels, buttons, fields, bars, icons) into assets/ui.

Everything is drawn at 2x; UiSkin (scripts/core/ui_skin.gd) draws it at half size so
it stays sharp when the 1280x720 canvas is stretched to bigger screens.
Run: python3 tools/gen_ui.py   (needs numpy + Pillow)
"""
import os
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "ui")
INK = np.array([24, 16, 34]) / 255.0
GOLD = np.array([255, 196, 84]) / 255.0
GOLD_HI = np.array([255, 240, 180]) / 255.0
GOLD_LO = np.array([160, 96, 36]) / 255.0
TILE = 64


def rgb(*c):
    return np.array(c) / 255.0


def noise(w, h, seed=1, period=TILE):
    """Soft noise that repeats every `period` px, so nine-patch tiling has no seams."""
    rng = np.random.default_rng(seed)
    f = np.fft.fftfreq(period)
    fx, fy = np.meshgrid(f, f)
    k = np.sqrt(fx * fx + fy * fy)
    k[0, 0] = 1
    spec = (rng.normal(size=(period, period)) + 1j * rng.normal(size=(period, period))) / k ** 1.3
    spec[0, 0] = 0
    n = np.real(np.fft.ifft2(spec))
    n = (n - n.mean()) / (n.std() + 1e-9)
    ys, xs = np.mgrid[0:h, 0:w]
    return n[ys % period, xs % period]


class Canvas:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.rgb = np.zeros((h, w, 3))
        self.a = np.zeros((h, w))
        self.y, self.x = np.mgrid[0:h, 0:w] + 0.5

    def sdf(self, x0, y0, x1, y1, r):
        cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
        hx, hy = (x1 - x0) / 2 - r, (y1 - y0) / 2 - r
        qx = np.abs(self.x - cx) - hx
        qy = np.abs(self.y - cy) - hy
        return np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r

    def paint(self, color, alpha):
        color = np.asarray(color)
        if color.ndim == 1:
            color = np.broadcast_to(color, self.rgb.shape)
        alpha = np.clip(alpha, 0, 1)
        out_a = alpha + self.a * (1 - alpha)
        safe = np.where(out_a > 0, out_a, 1)
        self.rgb = (color * alpha[..., None] + self.rgb * (self.a * (1 - alpha))[..., None]) / safe[..., None]
        self.a = out_a

    def fill(self, d, color, opacity=1.0):
        self.paint(color, np.clip(0.5 - d, 0, 1) * opacity)

    def bevel(self, d, light, mid, dark):
        """Colour for a raised band: lit from the top-left."""
        gy, gx = np.gradient(d)
        l = np.clip(-(gx * 0.35 + gy * 0.95), -1, 1)[..., None]
        return np.where(l > 0, mid + (light - mid) * l, mid + (dark - mid) * -l)

    def save(self, name):
        img = np.dstack([self.rgb, self.a])
        Image.fromarray((np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save(os.path.join(OUT, name + ".png"))


def vgrad(c, top, bottom, y0, y1):
    t = np.clip((c.y - y0) / max(y1 - y0, 1), 0, 1)[..., None]
    return top + (bottom - top) * t


def panel(name, fill_top, fill_bottom, rim=True, pad=32, margin=44, radius=34, opacity=1.0, studs=True):
    s = pad * 2 + margin * 2 + TILE
    c = Canvas(s, s)
    x0, y0, x1, y1 = pad, pad, s - pad, s - pad
    d = c.sdf(x0, y0 + 10, x1, y1 + 10, radius)
    if pad > 8:
        c.paint(np.zeros(3), 0.5 * np.clip(1 - d / (pad - 6), 0, 1) ** 2)
    d = c.sdf(x0, y0, x1, y1, radius)
    c.fill(d, INK)
    inset = 3
    if rim:
        band = d + 3
        c.fill(band, c.bevel(np.clip(band, -12, 0) * -1 - np.clip(band + 8, -4, 0) * -2, GOLD_HI, GOLD, GOLD_LO))
        c.fill(d + 11, INK)
        inset = 14
    body = d + inset
    n = noise(s, s, 3)[..., None]
    base = (fill_top + fill_bottom) / 2 * (1 + 0.045 * n)
    shade = np.clip(1 - (-body) / 26.0, 0, 1)[..., None] ** 2
    base = base * (1 - 0.35 * shade)
    c.fill(body, base, opacity)
    # a thin highlight just inside the top edge
    hi = np.clip(1 - np.abs(body + 2.5) / 1.5, 0, 1) * np.clip((y0 + margin - c.y) / margin, 0, 1)
    c.paint(np.ones(3), hi * 0.12)
    if rim and studs:
        for sx in (x0 + 26, x1 - 26):
            for sy in (y0 + 26, y1 - 26):
                dd = np.hypot(c.x - sx, c.y - sy)
                c.fill(dd - 7, INK)
                g = np.clip(((c.x - sx) * 0.4 + (c.y - sy)) / 6.0, -1, 1)[..., None]
                c.fill(dd - 5, np.where(g < 0, GOLD + (GOLD_HI - GOLD) * -g, GOLD + (GOLD_LO - GOLD) * g))
    c.save(name)


def button(name, top, bottom, lip, outline=INK, pressed=False, glow=None, flat=False):
    pad, margin, radius, depth = 8, 26, 22, 8
    w = pad * 2 + margin * 2 + TILE
    h = pad * 2 + margin * 2 + 16
    c = Canvas(w, h)
    x0, y0, x1, y1 = pad, pad, w - pad, h - pad
    if glow is not None:
        d = c.sdf(x0, y0, x1, y1, radius)
        c.paint(glow, 0.55 * np.clip(1 - d / pad, 0, 1) ** 1.5)
    if flat:
        d = c.sdf(x0, y0 + 3, x1, y1, radius)
        c.fill(d, outline, 0.6)
        c.fill(d + 3, vgrad(c, top, bottom, y0, y1), 0.55)
        c.save(name)
        return
    d = c.sdf(x0, y0, x1, y1, radius)
    if pressed:
        y0 += depth - 2
        d = c.sdf(x0, y0, x1, y1, radius)
        c.fill(d, outline)
        face = c.sdf(x0 + 3, y0 + 3, x1 - 3, y1 - 3, radius - 3)
        c.fill(face, vgrad(c, bottom, top, y0, y1) * (1 + 0.012 * noise(w, h, 5)[..., None]))
        c.paint(np.zeros(3), np.clip(0.5 - face, 0, 1) * np.clip(1 - (-face) / 10.0, 0, 1) * np.clip((y0 + 20 - c.y) / 20, 0, 1) * 0.35)
        c.save(name)
        return
    c.fill(d, outline)
    c.fill(c.sdf(x0 + 3, y0 + 3, x1 - 3, y1 - 3, radius - 3), lip)
    face = c.sdf(x0 + 3, y0 + 3, x1 - 3, y1 - 3 - depth, radius - 3)
    c.fill(face, vgrad(c, top, bottom, y0, y1 - depth) * (1 + 0.012 * noise(w, h, 5)[..., None]))
    # gloss: a soft band on the upper half and a crisp line under the top edge
    gloss = c.sdf(x0 + 8, y0 + 7, x1 - 8, y0 + (y1 - y0 - depth) * 0.48, radius - 9)
    c.paint(np.ones(3), np.clip(0.5 - gloss, 0, 1) * 0.13)
    c.paint(np.ones(3), np.clip(1 - np.abs(face + 2.0) / 1.4, 0, 1) * np.clip((y0 + 22 - c.y) / 18, 0, 1) * 0.45)
    c.save(name)


def field(name, rim):
    pad, margin, radius = 4, 22, 18
    w = pad * 2 + margin * 2 + TILE
    h = pad * 2 + margin * 2 + 8
    c = Canvas(w, h)
    x0, y0, x1, y1 = pad, pad, w - pad, h - pad
    d = c.sdf(x0, y0, x1, y1, radius)
    c.fill(d, rim)
    inner = d + 3
    c.fill(inner, rgb(18, 12, 26))
    c.paint(np.zeros(3), np.clip(0.5 - inner, 0, 1) * np.clip(1 - (-inner) / 12.0, 0, 1) * np.clip((y0 + 22 - c.y) / 22, 0, 1) * 0.7)
    c.paint(np.ones(3), np.clip(1 - np.abs(d - 0.5) / 1.5, 0, 1) * np.clip((c.y - (y1 - 14)) / 14, 0, 1) * 0.12)
    c.save(name)


def bar(name, fill):
    pad, margin, radius = 2, 12, 11
    w = pad * 2 + margin * 2 + TILE
    h = pad * 2 + margin * 2
    c = Canvas(w, h)
    x0, y0, x1, y1 = pad, pad, w - pad, h - pad
    d = c.sdf(x0, y0, x1, y1, radius)
    if fill:
        c.fill(d + 3, vgrad(c, rgb(255, 255, 255), rgb(190, 190, 190), y0, y1))
        g = c.sdf(x0 + 7, y0 + 5, x1 - 7, y0 + 10, 2.5)
        c.paint(np.ones(3), np.clip(0.5 - g, 0, 1) * 0.55)
    else:
        c.fill(d, INK)
        c.fill(d + 3, rgb(14, 9, 20))
        c.paint(np.ones(3), np.clip(1 - np.abs(d - 0.2) / 1.2, 0, 1) * np.clip((c.y - (y1 - 8)) / 8, 0, 1) * 0.15)
    c.save(name)


def disc(c, cx, cy, r):
    return np.hypot(c.x - cx, c.y - cy) - r


def heart(name, full):
    s = 72
    c = Canvas(s, s)
    k = s * 0.74
    px = np.abs(c.x - s / 2) / k
    py = (s * 0.9 - c.y) / k
    top = np.hypot(px - 0.25, py - 0.75) - np.sqrt(2) / 4
    m = 0.5 * np.maximum(px + py, 0)
    low = np.sqrt(np.minimum(px ** 2 + (py - 1) ** 2, (px - m) ** 2 + (py - m) ** 2)) * np.sign(px - py)
    d = np.where(px + py > 1, top, low) * k + 4
    c.fill(d - 3.5, INK)
    if full:
        col = vgrad(c, rgb(255, 110, 130), rgb(214, 40, 84), 8, 62)
        c.fill(d + 0.5, col)
        c.paint(np.ones(3), np.clip(0.5 - disc(c, 24, 25, 6.5), 0, 1) * 0.75)
        c.paint(np.zeros(3), np.clip(0.5 - (d + 0.5), 0, 1) * np.clip(1 - (-d) / 7.0, 0, 1) * np.clip((c.y - 34) / 30, 0, 1) * 0.3)
    else:
        c.fill(d + 0.5, rgb(52, 36, 66))
        c.paint(np.zeros(3), np.clip(0.5 - (d + 0.5), 0, 1) * np.clip(1 - (-d) / 9.0, 0, 1) * 0.45)
    c.save(name)


def coin(name):
    s = 56
    c = Canvas(s, s)
    d = disc(c, s / 2, s / 2, 24)
    c.fill(d, INK)
    c.fill(d + 3, c.bevel(np.clip(-d - 3, 0, 5) * 1.0, GOLD_HI, GOLD, GOLD_LO))
    c.fill(d + 9, vgrad(c, rgb(255, 214, 110), rgb(226, 150, 50), 10, 46))
    star = np.maximum(np.abs(c.x - s / 2) * 0.95 + np.abs(c.y - s / 2) * 0.3, np.abs(c.x - s / 2) * 0.3 + np.abs(c.y - s / 2) * 0.95) - 6.5
    c.fill(star, GOLD_LO, 0.75)
    c.paint(np.ones(3), np.clip(0.5 - disc(c, 20, 19, 4), 0, 1) * 0.7)
    c.save(name)


def knob(name, color):
    s = 52
    c = Canvas(s, s)
    d = disc(c, s / 2, s / 2, 20)
    c.paint(np.zeros(3), 0.4 * np.clip(1 - disc(c, s / 2, s / 2 + 3, 20) / 5, 0, 1) ** 2)
    c.fill(d, INK)
    c.fill(d + 3, vgrad(c, color * 1.15, color * 0.72, 8, 44))
    c.paint(np.ones(3), np.clip(0.5 - disc(c, 20, 19, 5), 0, 1) * 0.6)
    c.save(name)


def check(name, on):
    s = 56
    c = Canvas(s, s)
    d = c.sdf(4, 4, s - 4, s - 4, 14)
    c.fill(d, INK)
    if on:
        c.fill(d + 3, vgrad(c, rgb(255, 214, 110), rgb(236, 156, 56), 4, 52))
        # tick: two capsules
        def seg(ax, ay, bx, by, r):
            px, py = c.x - ax, c.y - ay
            bx_, by_ = bx - ax, by - ay
            t = np.clip((px * bx_ + py * by_) / (bx_ * bx_ + by_ * by_), 0, 1)
            return np.hypot(px - bx_ * t, py - by_ * t) - r
        t = np.minimum(seg(16, 29, 25, 38, 4.2), seg(25, 38, 41, 18, 4.2))
        c.fill(t, INK)
    else:
        c.fill(d + 3, rgb(72, 54, 104))
        c.fill(d + 6, rgb(18, 12, 26))
    c.save(name)


def vignette(name):
    s = 256
    c = Canvas(s, s)
    r = np.hypot((c.x - s / 2) / (s / 2), (c.y - s / 2) / (s / 2))
    c.paint(rgb(10, 5, 16), np.clip((r - 0.45) / 0.95, 0, 1) ** 1.6 * 0.9)
    c.save(name)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    panel("panel", rgb(58, 42, 86), rgb(38, 27, 60))
    panel("panel_plain", rgb(52, 38, 78), rgb(38, 27, 60), rim=False, margin=30, radius=24, pad=20)
    panel("panel_hud", rgb(34, 24, 50), rgb(22, 15, 34), rim=False, margin=30, radius=24, pad=20, opacity=0.78)
    panel("panel_inset", rgb(26, 18, 40), rgb(30, 21, 46), rim=False, margin=24, radius=18, pad=4)
    button("button", rgb(128, 98, 180), rgb(96, 70, 144), rgb(56, 38, 92))
    button("button_hover", rgb(154, 122, 210), rgb(116, 86, 170), rgb(66, 46, 106), glow=GOLD)
    button("button_pressed", rgb(255, 206, 100), rgb(236, 150, 56), rgb(150, 84, 30), pressed=True)
    button("button_disabled", rgb(74, 62, 96), rgb(62, 52, 82), rgb(40, 32, 56), flat=True)
    button("button_gold", rgb(255, 216, 110), rgb(240, 160, 58), rgb(150, 84, 30))
    button("button_gold_hover", rgb(255, 234, 150), rgb(250, 182, 80), rgb(170, 98, 36), glow=GOLD_HI)
    button("button_red", rgb(240, 110, 120), rgb(200, 60, 86), rgb(120, 30, 56))
    button("button_red_hover", rgb(255, 140, 146), rgb(222, 80, 100), rgb(136, 38, 62), glow=rgb(255, 150, 150))
    field("field", rgb(86, 66, 120))
    field("field_focus", GOLD)
    bar("bar_bg", False)
    bar("bar_fill", True)
    heart("heart", True)
    heart("heart_empty", False)
    coin("coin")
    knob("knob", GOLD)
    knob("knob_hover", GOLD_HI)
    check("check_on", True)
    check("check_off", False)
    vignette("vignette")
    print("ok")
