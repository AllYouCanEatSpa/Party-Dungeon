#!/usr/bin/env python3
"""Generates the game's tileable textures (albedo + normal) into assets/textures/.

Everything here is made by this script from random numbers, so the output has no
third-party licence attached (see assets/LICENSES.md). Re-run after changing a
recipe:  python3 tools/gen_textures.py [name ...]
Needs numpy and Pillow.
"""
import os
import sys
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "textures")


# --- helpers ---------------------------------------------------------------------

def fbm(n, beta=2.0, seed=0, stretch=(1.0, 1.0)):
    """Tileable fractal noise in 0..1 (spectral synthesis). stretch>1 lengthens along (y, x)."""
    rng = np.random.default_rng(seed)
    fy = np.fft.fftfreq(n)[:, None] * stretch[0]
    fx = np.fft.fftfreq(n)[None, :] * stretch[1]
    f = np.sqrt(fx * fx + fy * fy)
    f[0, 0] = 1.0
    spec = (rng.normal(size=(n, n)) + 1j * rng.normal(size=(n, n))) / f ** (beta / 2.0)
    spec[0, 0] = 0
    out = np.real(np.fft.ifft2(spec))
    lo, hi = np.percentile(out, [0.5, 99.5])
    return np.clip((out - lo) / (hi - lo), 0, 1)


def blur(a, r):
    """Tileable gaussian blur."""
    n = a.shape[0]
    fy = np.fft.fftfreq(n)[:, None]
    fx = np.fft.fftfreq(n)[None, :]
    g = np.exp(-2 * (np.pi * r) ** 2 * (fx * fx + fy * fy))
    if a.ndim == 3:
        return np.stack([np.real(np.fft.ifft2(np.fft.fft2(a[..., c]) * g)) for c in range(a.shape[2])], -1)
    return np.real(np.fft.ifft2(np.fft.fft2(a) * g))


def normal_map(h, strength=4.0):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * strength * h.shape[0] / 512.0
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * strength * h.shape[0] / 512.0
    nz = np.ones_like(h) / 64.0 * 8.0
    l = np.sqrt(dx * dx + dy * dy + nz * nz)
    # OpenGL convention (Godot): +Y up in the texture means green points up
    return np.stack([-dx / l * 0.5 + 0.5, dy / l * 0.5 + 0.5, nz / l * 0.5 + 0.5], -1)


def ao_from_height(h, r=6.0, amount=1.0):
    """Cheap cavity shading: darker where the surface sits below its blurred surroundings."""
    return np.clip(1.0 + (h - blur(h, r)) * amount * 2.0, 0.0, 1.3)


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def col(*rgb):
    return np.array(rgb, dtype=np.float64)


def mix(a, b, t):
    if np.ndim(t) == 2 and (np.ndim(a) != 2 or np.ndim(b) != 2) and (np.ndim(a) in (1, 3) or np.ndim(b) in (1, 3)):
        t = t[..., None]
    return a * (1 - t) + b * t


def save(name, albedo, height=None, strength=4.0, normal=None):
    os.makedirs(OUT, exist_ok=True)
    a = (np.clip(albedo, 0, 1) * 255 + 0.5).astype(np.uint8)
    Image.fromarray(a, "RGB").save(os.path.join(OUT, name + "_albedo.jpg"), quality=90, subsampling=0)
    if normal is None and height is not None:
        # normals are stored at 512 at most: the detail lives in the albedo
        while height.shape[0] > 512:
            height = blur(height, 0.6)[::2, ::2]
        normal = normal_map(height, strength)
    if normal is not None:
        nm = (np.clip(normal, 0, 1) * 255 + 0.5).astype(np.uint8)
        Image.fromarray(nm, "RGB").save(os.path.join(OUT, name + "_normal.png"), optimize=True)
    print("wrote", name)


def voronoi(n, pts):
    """Tileable Voronoi. pts in 0..1 (k,2) as (y,x). Returns f1, f2 (in pixels), id, and the
    offset from each pixel to its cell's point."""
    k = len(pts)
    tiles = np.concatenate([pts + np.array([dy, dx]) for dy in (-1, 0, 1) for dx in (-1, 0, 1)]) * n
    ids = np.tile(np.arange(k), 9)
    f1 = np.full((n, n), 1e9)
    f2 = np.full((n, n), 1e9)
    idx = np.zeros((n, n), dtype=np.int32)
    off = np.zeros((n, n, 2))
    xs = np.arange(n)[None, :] + 0.5
    CH = 16
    for y0 in range(0, n, CH):
        ys = np.arange(y0, min(y0 + CH, n))[:, None] + 0.5
        d = np.sqrt((ys[..., None] - tiles[:, 0]) ** 2 + (xs[..., None] - tiles[:, 1]) ** 2)
        order = np.argpartition(d, 1, axis=2)[..., :2]
        a = np.take_along_axis(d, order, 2)
        swap = a[..., 0] > a[..., 1]
        first = np.where(swap, order[..., 1], order[..., 0])
        f1[y0:y0 + CH] = a.min(2)
        f2[y0:y0 + CH] = a.max(2)
        idx[y0:y0 + CH] = ids[first]
        off[y0:y0 + CH, :, 0] = ys - tiles[first, 0]
        off[y0:y0 + CH, :, 1] = xs - tiles[first, 1]
    return f1, f2, idx, off


def jittered(rows, cols, jitter, seed):
    rng = np.random.default_rng(seed)
    pts = []
    for r in range(rows):
        for c in range(cols):
            pts.append([(r + 0.5 + rng.uniform(-jitter, jitter)) / rows, (c + 0.5 + rng.uniform(-jitter, jitter)) / cols])
    return np.array(pts)


def per_id(idx, k, seed, lo=0.0, hi=1.0):
    rng = np.random.default_rng(seed)
    return rng.uniform(lo, hi, k)[idx]


# --- brick layout shared by the wall textures -------------------------------------

def bricks(n, rows, seed, min_len=0.18, max_len=0.34, gap=0.007):
    """Running rows of bricks of random length. Returns edge distance (0 at the mortar,
    growing inwards, in pixels), brick id, and the brick-local (v, u) in 0..1."""
    rng = np.random.default_rng(seed)
    edge = np.zeros((n, n))
    ids = np.zeros((n, n), dtype=np.int32)
    uv = np.zeros((n, n, 2))
    rh = n // rows
    x = np.arange(n)
    next_id = 0
    g = gap * n
    for r in range(rows):
        cuts = []
        c = rng.uniform(0, max_len)
        while c < 1.0 + 1e-9:
            cuts.append(c)
            c += rng.uniform(min_len, max_len)
        # make the row wrap cleanly: stretch the cuts to fill exactly one period
        cuts = np.array(cuts)
        span = cuts[-1] - cuts[0] + rng.uniform(min_len, max_len)
        cuts = (cuts - cuts[0]) / span + rng.uniform(0, 1)
        cuts = np.sort(cuts % 1.0) * n
        y0 = r * rh
        yy = np.arange(rh)
        dy = np.minimum(yy, rh - 1 - yy)[:, None] - g * 0.5
        for i in range(len(cuts)):
            a = cuts[i]
            b = cuts[(i + 1) % len(cuts)] + (n if i == len(cuts) - 1 else 0)
            xs = (x - a) % n
            inside = xs < (b - a)
            w = b - a
            dx = np.minimum(xs, w - xs)[None, :] - g * 0.5
            d = np.minimum(dx, dy)
            # rounded corners
            corner = g * 2.2
            cx = np.clip(corner - dx, 0, None)
            cy = np.clip(corner - dy, 0, None)
            d = np.where((dx < corner) & (dy < corner), corner - np.sqrt(cx * cx + cy * cy), d)
            m = np.broadcast_to(inside[None, :], (rh, n))
            edge[y0:y0 + rh][m] = d[m]
            ids[y0:y0 + rh][m] = next_id
            uv[y0:y0 + rh, :, 0][m] = np.broadcast_to((yy / rh)[:, None], (rh, n))[m]
            uv[y0:y0 + rh, :, 1][m] = np.broadcast_to((xs / w)[None, :], (rh, n))[m]
            next_id += 1
    return edge, ids, uv, next_id


def stone_palette(v, hue, warm):
    """Hand-painted stone colour from a value v (0..1), a hue wobble and a warm/cool pick."""
    cool = mix(col(0.30, 0.29, 0.40), col(0.66, 0.66, 0.76), v)
    warmc = mix(col(0.36, 0.30, 0.34), col(0.76, 0.69, 0.66), v)
    c = mix(cool, warmc, warm)
    c = c * (1.0 + (hue[..., None] - 0.5) * col(0.10, 0.0, -0.10))
    return c


def tex_stone_wall(n=1024, seed=11, name="stone_wall", snow=False, moss=False):
    edge, ids, uv, k = bricks(n, 8, seed)
    grain = fbm(n, 2.2, seed + 1)
    fine = fbm(n, 1.9, seed + 2)
    face = smooth(0.0, n * 0.014, edge)  # 0 in mortar, 1 on the face
    tilt_y = per_id(ids, k, seed + 3, -1, 1)
    tilt_x = per_id(ids, k, seed + 4, -1, 1)
    lift = per_id(ids, k, seed + 5)
    chips = smooth(0.62, 0.8, fbm(n, 1.8, seed + 6)) * (1 - smooth(0.0, n * 0.05, edge))
    h = face * (0.55 + 0.25 * lift + 0.10 * tilt_y * (uv[..., 0] - 0.5) + 0.10 * tilt_x * (uv[..., 1] - 0.5))
    h = h + 0.10 * grain * face + 0.03 * fine - 0.25 * chips
    cracks = fbm(n, 2.6, seed + 7)
    crack = (1 - smooth(0.0, 0.012, np.abs(cracks - 0.5))) * (per_id(ids, k, seed + 8) > 0.72) * face
    h -= 0.2 * crack
    value = 0.42 + 0.30 * per_id(ids, k, seed + 9) + 0.22 * (grain - 0.5) + 0.10 * (fine - 0.5)
    # painted top light / bottom shade on each brick
    value += 0.10 * (0.5 - uv[..., 0]) * 2.0 * smooth(0.0, 0.5, 1 - np.abs(uv[..., 0] - 0.5) * 2 + 0.3)
    warm = (per_id(ids, k, seed + 10) > 0.7) * 0.8 + 0.1
    a = stone_palette(np.clip(value, 0, 1), fbm(n, 2.5, seed + 12), warm[..., None])
    mortar = mix(col(0.15, 0.13, 0.19), col(0.24, 0.21, 0.27), fine[..., None])
    a = mix(mortar, a, face)
    a = a * (1 - 0.45 * crack[..., None]) * (1 - 0.25 * chips[..., None])
    a = a * ao_from_height(h, 10.0, 1.3)[..., None]
    if moss:
        m = smooth(0.45, 0.75, fbm(n, 2.0, seed + 20) * 0.7 + (1 - face) * 0.5 + uv[..., 0] * 0.25)
        green = mix(col(0.13, 0.24, 0.13), col(0.34, 0.46, 0.20), fbm(n, 1.5, seed + 21)[..., None])
        a = mix(a, green, m * 0.85)
        h = h + 0.08 * m * fbm(n, 1.0, seed + 22)
    if snow:
        s = smooth(0.25, 0.05, uv[..., 0]) * face * smooth(0.3, 0.6, fbm(n, 2.0, seed + 20) + 0.25)
        white = mix(col(0.78, 0.86, 0.96), col(0.96, 0.98, 1.0), fbm(n, 1.5, seed + 21)[..., None])
        a = mix(a * col(0.95, 0.98, 1.04), white, s)
        h = h + 0.15 * s
    save(name, a, h, 5.0)


def tex_stone_floor(n=1024, seed=31, name="stone_floor", snow=False, moss=False):
    pts = jittered(5, 5, 0.33, seed)
    k = len(pts)
    f1, f2, ids, off = voronoi(n, pts)
    edge = (f2 - f1) * 0.5
    grain = fbm(n, 2.2, seed + 1)
    fine = fbm(n, 1.9, seed + 2)
    face = smooth(n * 0.0005, n * 0.006, edge)
    tx = per_id(ids, k, seed + 3, -1, 1)
    ty = per_id(ids, k, seed + 4, -1, 1)
    h = face * (0.6 + 0.2 * per_id(ids, k, seed + 5) + (off[..., 0] * ty + off[..., 1] * tx) / n * 0.5)
    h = h + 0.08 * grain * face + 0.025 * fine
    cracks = fbm(n, 2.6, seed + 7)
    crack = (1 - smooth(0.0, 0.010, np.abs(cracks - 0.5))) * (per_id(ids, k, seed + 8) > 0.6) * face
    h -= 0.18 * crack
    pits = smooth(0.7, 0.85, fbm(n, 1.4, seed + 13)) * face
    h -= 0.06 * pits
    value = 0.40 + 0.30 * per_id(ids, k, seed + 9) + 0.25 * (grain - 0.5) + 0.10 * (fine - 0.5)
    value += 0.06 * smooth(n * 0.02, n * 0.08, edge)  # worn, paler middles
    warm = (per_id(ids, k, seed + 10) > 0.65) * 0.7 + 0.15
    a = stone_palette(np.clip(value, 0, 1), fbm(n, 2.5, seed + 12), warm[..., None])
    gap = mix(col(0.20, 0.18, 0.25), col(0.30, 0.27, 0.34), fine[..., None])
    a = mix(gap, a, face)
    a = a * (1 - 0.45 * crack[..., None]) * (1 - 0.15 * pits[..., None])
    a = a * ao_from_height(h, 8.0, 0.7)[..., None]
    if moss:
        m = smooth(0.5, 0.8, fbm(n, 2.0, seed + 20) * 0.75 + (1 - face) * 0.6)
        green = mix(col(0.13, 0.24, 0.13), col(0.34, 0.46, 0.20), fbm(n, 1.5, seed + 21)[..., None])
        a = mix(a, green, m * 0.9)
        h = h + 0.10 * m * fbm(n, 1.0, seed + 22)
    if snow:
        s = smooth(0.42, 0.62, fbm(n, 2.2, seed + 20) * 0.8 + (1 - face) * 0.4)
        white = mix(col(0.76, 0.85, 0.96), col(0.97, 0.99, 1.0), fbm(n, 1.5, seed + 21)[..., None])
        a = mix(a * col(0.94, 0.98, 1.05), white, s)
        h = mix(h, 0.75 + 0.1 * blur(fbm(n, 2.0, seed + 23), 4), s)
    save(name, a, h, 4.0)


def tex_cobble(n=512, seed=51):
    pts = jittered(9, 9, 0.42, seed)
    k = len(pts)
    f1, f2, ids, off = voronoi(n, pts)
    edge = (f2 - f1) * 0.5
    fine = fbm(n, 1.9, seed + 2)
    dome = smooth(0.0, n * 0.035, edge)
    h = dome * (0.6 + 0.3 * per_id(ids, k, seed + 5)) + 0.05 * fbm(n, 2.0, seed + 1)
    value = 0.38 + 0.36 * per_id(ids, k, seed + 9) + 0.16 * (fbm(n, 2.0, seed + 3) - 0.5)
    value += 0.10 * (-off[..., 0] / (n * 0.06)).clip(-1, 1) * dome  # light from the top
    warm = (per_id(ids, k, seed + 10) > 0.6) * 0.8 + 0.1
    a = stone_palette(np.clip(value, 0, 1), fbm(n, 2.5, seed + 12), warm[..., None])
    gap = mix(col(0.14, 0.12, 0.13), col(0.25, 0.20, 0.18), fine[..., None])
    a = mix(gap, a, smooth(0.0, n * 0.012, edge))
    a = a * ao_from_height(h, 6.0, 1.2)[..., None]
    save("cobble", a, h, 5.0)


def tex_wood(n=512, seed=71, planks=4, name="wood"):
    pw = n // planks
    x = np.arange(n)
    y = np.arange(n)
    pid = (x // pw)[None, :].repeat(n, 0)
    rng = np.random.default_rng(seed)
    # each plank gets its own slice of stretched noise, and plank ends at a random height
    grain = np.zeros((n, n))
    ends = np.zeros((n, n))
    tone = np.zeros((n, n))
    base = fbm(n, 3.0, seed + 1, stretch=(12.0, 1.0))
    rings = fbm(n, 3.2, seed + 2, stretch=(8.0, 1.0))
    for p in range(planks):
        sl = slice(p * pw, (p + 1) * pw)
        shift = rng.integers(0, n)
        g = np.roll(base, shift, 0)[:, sl]
        r = np.roll(rings, shift * 3, 0)[:, sl]
        grain[:, sl] = 0.5 + 0.5 * np.sin((r * 5.0 + g * 1.5) * np.pi * 2)
        cut = rng.integers(0, n)
        d = np.minimum((y - cut) % n, (cut - y) % n)[:, None]
        ends[:, sl] = d
        tone[:, sl] = rng.uniform(0, 1)
    lx = (x % pw)[None, :].repeat(n, 0)
    edge = np.minimum(np.minimum(lx, pw - 1 - lx), ends)
    face = smooth(0.5, n * 0.012, edge)
    fine = fbm(n, 2.0, seed + 5, stretch=(10.0, 1.0))
    h = face * (0.7 + 0.08 * grain + 0.05 * fine + 0.06 * tone)
    dark = col(0.30, 0.17, 0.09)
    lightc = col(0.72, 0.50, 0.28)
    v = 0.38 + 0.30 * tone + 0.16 * grain + 0.14 * (fine - 0.5)
    a = mix(dark, lightc, np.clip(v, 0, 1)[..., None])
    a = a * (1 + (fbm(n, 2.5, seed + 6)[..., None] - 0.5) * col(0.14, 0.02, -0.10))
    a = mix(col(0.10, 0.06, 0.04), a, face)
    # nails near plank ends
    nails = np.zeros((n, n))
    for p in range(planks):
        cx = p * pw + pw / 2
        col_ends = np.argmin(ends[:, p * pw])
        for oy in (-n * 0.03, n * 0.03):
            cy = (col_ends + oy) % n
            for ox in (-pw * 0.28, pw * 0.28):
                dy = np.minimum((y - cy) % n, (cy - y) % n)[:, None]
                dx = np.abs(x - (cx + ox))[None, :]
                nails = np.maximum(nails, 1 - smooth(n * 0.006, n * 0.011, np.sqrt(dx * dx + dy * dy)))
    a = mix(a, col(0.20, 0.20, 0.24), nails)
    h = h + 0.08 * nails
    a = a * ao_from_height(h, 6.0, 1.0)[..., None]
    save(name, a, h, 3.5)


def tex_bark(n=512, seed=91):
    ridges = fbm(n, 3.0, seed, stretch=(1.0, 7.0))
    r2 = fbm(n, 2.4, seed + 1, stretch=(1.0, 4.0))
    h = np.abs(ridges - 0.5) * 2.0
    h = smooth(0.0, 0.35, h)  # plates with grooves between
    h = h * 0.7 + r2 * 0.3
    a = mix(col(0.20, 0.12, 0.08), col(0.56, 0.38, 0.22), np.clip(h * 1.1 - 0.05, 0, 1)[..., None])
    a = a * (1 + (fbm(n, 2.5, seed + 6)[..., None] - 0.5) * col(0.15, 0.05, -0.10))
    a = a * ao_from_height(h, 6.0, 1.0)[..., None]
    save("bark", a, h, 5.0)


def tex_metal(n=512, seed=111):
    """Riveted plate, kept near neutral grey so it can be tinted to iron, brass or gold."""
    half = n // 2
    x = np.arange(n)
    lx = (x % half)[None, :].repeat(n, 0)
    ly = (x % half)[:, None].repeat(n, 1)
    edge = np.minimum(np.minimum(lx, half - 1 - lx), np.minimum(ly, half - 1 - ly))
    face = smooth(0.5, n * 0.012, edge)
    scratch = fbm(n, 1.4, seed, stretch=(10.0, 1.0)) * 0.5 + fbm(n, 1.4, seed + 1, stretch=(1.0, 10.0)) * 0.5
    blot = fbm(n, 2.6, seed + 2)
    riv = np.zeros((n, n))
    step = half / 4.0
    for py in range(2):
        for px in range(2):
            for i in range(4):
                for (cx, cy) in ((px * half + step * (i + 0.5), py * half + n * 0.04), (px * half + step * (i + 0.5), (py + 1) * half - n * 0.04),
                                 (px * half + n * 0.04, py * half + step * (i + 0.5)), ((px + 1) * half - n * 0.04, py * half + step * (i + 0.5))):
                    d = np.sqrt((x[None, :] - cx) ** 2 + (x[:, None] - cy) ** 2)
                    riv = np.maximum(riv, 1 - smooth(n * 0.008, n * 0.016, d))
    h = face * 0.6 + 0.25 * riv + 0.04 * scratch + 0.05 * blot
    v = 0.62 + 0.14 * (scratch - 0.5) + 0.20 * (blot - 0.5) + 0.12 * riv
    v *= 0.55 + 0.45 * face
    edge_wear = smooth(n * 0.03, n * 0.012, edge) * face * 0.12
    a = (np.clip(v + edge_wear, 0, 1))[..., None] * col(1.0, 1.0, 1.02)
    a = a * ao_from_height(h, 5.0, 0.8)[..., None]
    save("metal", a, h, 4.0)


def tex_fabric(n=256, seed=131):
    x = np.arange(n)
    u = (x[None, :] * 32.0 / n) * np.pi * 2
    v = (x[:, None] * 32.0 / n) * np.pi * 2
    weave = 0.5 + 0.25 * np.sin(u) * np.cos(v * 0.5) + 0.25 * np.cos(u * 0.5) * np.sin(v)
    fuzz = fbm(n, 1.0, seed)
    h = weave * 0.7 + fuzz * 0.3
    val = 0.80 + 0.14 * (weave - 0.5) + 0.10 * (fbm(n, 2.4, seed + 1) - 0.5)
    a = np.clip(val, 0, 1)[..., None] * col(1.0, 0.99, 0.97)
    save("fabric", a, h, 2.0)


def tex_ice(n=512, seed=151):
    pts = jittered(4, 4, 0.45, seed)
    f1, f2, ids, off = voronoi(n, pts)
    crack = 1 - smooth(0.0, n * 0.006, (f2 - f1) * 0.5)
    pts2 = jittered(9, 9, 0.45, seed + 1)
    g1, g2, _, _ = voronoi(n, pts2)
    hair = (1 - smooth(0.0, n * 0.003, (g2 - g1) * 0.5)) * smooth(0.45, 0.7, fbm(n, 2.0, seed + 2))
    depth = fbm(n, 2.6, seed + 3)
    a = mix(col(0.42, 0.62, 0.82), col(0.80, 0.92, 1.0), depth[..., None])
    a = mix(a, col(0.94, 0.98, 1.0), np.clip(crack * 0.8 + hair * 0.5, 0, 1))
    frost = smooth(0.55, 0.8, fbm(n, 1.6, seed + 4))
    a = mix(a, col(0.93, 0.96, 1.0), frost * 0.5)
    h = 0.6 - 0.3 * crack - 0.1 * hair + 0.08 * blur(depth, 3) + 0.05 * frost
    save("ice", a, h, 3.0)


def tex_grass(n=512, seed=171):
    blot = fbm(n, 2.4, seed)
    blades = fbm(n, 0.6, seed + 1, stretch=(3.0, 1.0))
    blades2 = fbm(n, 0.8, seed + 2, stretch=(1.0, 2.0))
    v = 0.30 + 0.40 * blot + 0.30 * (blades - 0.5) + 0.18 * (blades2 - 0.5)
    a = mix(col(0.16, 0.34, 0.14), col(0.52, 0.72, 0.26), np.clip(v, 0, 1)[..., None])
    yellow = smooth(0.62, 0.85, fbm(n, 2.0, seed + 3))
    a = mix(a, col(0.70, 0.74, 0.30), yellow * 0.35)
    flowers = smooth(0.965, 0.985, fbm(n, 0.4, seed + 4)) * smooth(0.4, 0.6, fbm(n, 2.2, seed + 5))
    a = mix(a, col(0.98, 0.95, 0.80), blur(flowers, 0.8).clip(0, 1))
    h = 0.5 * blot + 0.35 * blades + 0.15 * blades2
    a = a * ao_from_height(h, 4.0, 0.6)[..., None]
    save("grass", a, h, 2.5)


def tex_dirt(n=512, seed=191):
    blot = fbm(n, 2.4, seed)
    fine = fbm(n, 1.8, seed + 1)
    pts = jittered(14, 14, 0.5, seed + 2)
    f1, f2, ids, off = voronoi(n, pts)
    size = per_id(ids, len(pts), seed + 3, 0.2, 1.0) * n * 0.022
    pebble = (1 - smooth(size * 0.6, size, f1)) * (per_id(ids, len(pts), seed + 4) > 0.7)
    v = 0.35 + 0.35 * blot + 0.2 * (fine - 0.5)
    a = mix(col(0.24, 0.17, 0.14), col(0.58, 0.44, 0.32), np.clip(v, 0, 1)[..., None])
    stone = stone_palette(per_id(ids, len(pts), seed + 5, 0.2, 0.55), fbm(n, 2.5, seed + 6), 0.4)
    a = mix(a, stone, pebble)
    h = 0.4 * blot + 0.2 * fine + 0.5 * pebble
    a = a * ao_from_height(h, 5.0, 1.0)[..., None]
    save("dirt", a, h, 3.5)


def tex_rock(n=512, seed=211):
    """Dark rough bedrock for pits and the world outside the walls."""
    a1 = fbm(n, 2.6, seed)
    ridged = 1 - np.abs(fbm(n, 3.0, seed + 1) - 0.5) * 2
    strata = fbm(n, 2.4, seed + 2, stretch=(6.0, 1.0))
    h = 0.45 * a1 + 0.35 * ridged ** 2 + 0.2 * strata
    v = np.clip(h * 1.1 - 0.1 + 0.06 * (fbm(n, 2.0, seed + 3) - 0.5), 0, 1)
    a = stone_palette(0.15 + 0.55 * v, fbm(n, 2.5, seed + 4), 0.25)
    a = a * ao_from_height(h, 6.0, 1.2)[..., None]
    save("rock", a, h, 5.0)


def tex_scales(n=512, seed=231):
    """Overlapping scales for the shop beast's hide. Neutral so it can be tinted."""
    rows, cols = 10, 8
    y = (np.arange(n)[:, None] + 0.5) / n * rows
    x = (np.arange(n)[None, :] + 0.5) / n * cols
    best = np.zeros((n, n))
    shade = np.zeros((n, n))
    rng = np.random.default_rng(seed)
    tone = rng.uniform(0, 1, (rows + 4, cols))
    for dr in (-2, -1, 0, 1):
        r = np.floor(y) + dr
        xo = x + (r % 2) * 0.5
        c = np.floor(xo)
        lx = xo - c - 0.5
        ly = (y - r) / 2.0  # each scale is two rows tall, the lower half shows
        d = np.sqrt((lx * 1.05) ** 2 + (ly - 0.5) ** 2 * 1.0)
        inside = (d < 0.56) & (ly > 0.0)
        hgt = np.where(inside, (r + 2) / (rows + 4) * 0.0 + 0.35 + 0.65 * ly - 0.5 * d, 0.0) + (r - np.floor(y)) * 0.001
        t = tone[(r.astype(int) % rows), (c.astype(int) % cols)]
        take = inside & (hgt >= best)
        take = inside  # later rows (lower on screen) overlap earlier ones
        best = np.where(take, 0.3 + 0.7 * smooth(0.0, 0.5, ly) * (1 - smooth(0.4, 0.56, d) * 0.6), best)
        shade = np.where(take, 0.5 + 0.3 * t + 0.25 * (ly - 0.5) - 0.35 * smooth(0.44, 0.56, d), shade)
    h = best + 0.05 * fbm(n, 1.5, seed + 1)
    v = np.clip(shade + 0.12 * (fbm(n, 2.2, seed + 2) - 0.5), 0, 1)
    a = (0.35 + 0.6 * v)[..., None] * col(1.0, 1.0, 1.0)
    a = a * ao_from_height(h, 5.0, 0.9)[..., None]
    save("scales", a, h, 4.5)


def tex_noise(n=256, seed=251):
    """Soft tiling noise used by shaders (fire, slime, magic)."""
    a = np.stack([fbm(n, 2.2, seed), fbm(n, 1.6, seed + 1), fbm(n, 3.0, seed + 2)], -1)
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray((a * 255 + 0.5).astype(np.uint8), "RGB").save(os.path.join(OUT, "noise.png"), optimize=True)
    print("wrote noise")


RECIPES = {
    "stone_wall": tex_stone_wall,
    "stone_wall_moss": lambda: tex_stone_wall(name="stone_wall_moss", moss=True),
    "stone_wall_snow": lambda: tex_stone_wall(name="stone_wall_snow", snow=True),
    "stone_floor": tex_stone_floor,
    "stone_floor_moss": lambda: tex_stone_floor(name="stone_floor_moss", moss=True),
    "stone_floor_snow": lambda: tex_stone_floor(name="stone_floor_snow", snow=True),
    "cobble": tex_cobble,
    "wood": tex_wood,
    "bark": tex_bark,
    "metal": tex_metal,
    "fabric": tex_fabric,
    "ice": tex_ice,
    "grass": tex_grass,
    "dirt": tex_dirt,
    "rock": tex_rock,
    "scales": tex_scales,
    "noise": tex_noise,
}

if __name__ == "__main__":
    names = sys.argv[1:] or list(RECIPES)
    for nm in names:
        RECIPES[nm]()
