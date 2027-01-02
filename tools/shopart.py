"""Backdrops for the shop: python3 tools/shopart.py   (writes prism, party, holo and twinkle to assets/art)"""
import numpy as np, colorsys
from PIL import Image, ImageDraw, ImageFilter
OUT = 'assets/art/'
def hsv(h, s, v):
    h = h % 1 * 6; i = np.floor(h).astype(int) % 6; f = h - np.floor(h); p = v * (1 - s); q = v * (1 - f * s); t = v * (1 - (1 - f) * s)
    return np.stack([np.choose(i, c) for c in ((v, q, p, p, t, v), (t, v, v, q, p, p), (p, p, t, v, v, q))], -1)
def save(a, n): Image.fromarray(np.clip(a * 255, 0, 255).astype(np.uint8)).save(OUT + n + '.png')
def dots(a, W, H, k=.05):
    y, x = np.mgrid[0:H, 0:W]; d = np.hypot(x % 10 - 5, y % 10 - 5); return a * (1 - k * (d < 2.6))[..., None]
def bokeh(a, W, H, n, seed, size=(8, 46), o=.16):
    r = np.random.default_rng(seed); im = Image.new('L', (W, H)); d = ImageDraw.Draw(im)
    for _ in range(n): x, y, s = r.uniform(0, W), r.uniform(0, H), r.uniform(*size); l = Image.new('L', (W, H)); ImageDraw.Draw(l).ellipse((x - s, y - s, x + s, y + s), fill=int(255 * r.uniform(.3, 1))); im = Image.fromarray(np.maximum(np.asarray(im), np.asarray(l)))
    m = np.asarray(im.filter(ImageFilter.GaussianBlur(1.2)), float)[..., None] / 255 * o; return a * (1 - m) + m
def prism(W=1024, H=400):
    y, x = np.mgrid[0:H, 0:W]; cx, cy = W * .17, H * .5; an = np.arctan2(y - cy, x - cx); r = np.hypot(x - cx, y - cy) / W
    hue = .5 - an / (2 * np.pi) * 1.0 + r * .55; rays = .5 + .5 * np.sign(np.sin(an * 15)) * np.clip(r * 7, 0, 1); v = .86 + .14 * rays; s = .86 - .2 * rays
    a = hsv(hue, s, v); glow = np.exp(-(r / .16) ** 2)[..., None]; a = a * (1 - glow * .45) + glow * .45; save(bokeh(dots(a, W, H), W, H, 12, 3), 'prism')
def party(W=1024, H=400):
    y, x = np.mgrid[0:H, 0:W]; u, t = x / W, y / H; a = np.stack([.2 + .22 * u, .05 + .03 * t, .5 + .18 * (1 - t)], -1)
    for px, ang, w, c in ((.08, .5, .07, (1, .25, .9)), (.2, .1, .06, (.2, .85, 1)), (.4, -.25, .07, (1, .75, .2)), (.62, .35, .07, (.35, .5, 1)), (.8, -.1, .06, (1, .3, .8)), (.97, -.45, .07, (.3, 1, .9))):
        d = np.abs((u - px) * W / H - t * np.tan(ang)) / (w + t * .22); a += (np.clip(1 - d, 0, 1) ** 1.3 * np.clip(1.15 - t, 0, 1) * .75)[..., None] * np.array(c)
    a += (np.exp(-((u - .15) ** 2 / .018 + (t - .62) ** 2 / .12)) * .8)[..., None] * np.array((1, .35, .8))
    a = bokeh(dots(a, W, H, .06), W, H, 16, 8, (4, 20), .28); im = Image.fromarray(np.clip(a * 255, 0, 255).astype(np.uint8)); r = np.random.default_rng(4); d = ImageDraw.Draw(im)
    for _ in range(90):
        X, Y, s, g = r.uniform(0, W), r.uniform(0, H), r.uniform(3, 8), r.uniform(0, 6.3); c = tuple(int(q * 255) for q in colorsys.hsv_to_rgb(r.uniform(), .7, 1)); d.polygon([(X + s * np.cos(g + k * np.pi / 2) * (1 if k % 2 else .55), Y + s * np.sin(g + k * np.pi / 2)) for k in range(4)], fill=c)
    im.save(OUT + 'party.png')
def holo(N=512):
    r = np.random.default_rng(2); n = 6; im = Image.new('RGB', (N, N)); d = ImageDraw.Draw(im); j = r.uniform(-.28, .28, (n, n, 2)); P = lambda i, k: ((i + j[i % n, k % n, 0]) * N / n, (k + j[i % n, k % n, 1]) * N / n)
    for i in range(-1, n + 1):
        for k in range(-1, n + 1):
            for tri in ((P(i, k), P(i + 1, k), P(i, k + 1)), (P(i + 1, k), P(i + 1, k + 1), P(i, k + 1))):
                q = np.mean(tri, 0) / N; h = (round(q[0] * 2, 3) / 2 + round(q[1] * 2, 3) / 2 + r.uniform(0, .12)) % 1; d.polygon([tuple(p) for p in tri], fill=tuple(int(c * 255) for c in colorsys.hsv_to_rgb(h, r.uniform(.3, .6), r.uniform(.82, 1))))
    im.save(OUT + 'holo.png')
def twinkle(N=128):
    y, x = np.mgrid[0:N, 0:N] / (N - 1) * 2 - 1; ax, ay = np.abs(x), np.abs(y); a = np.clip(1.25 - (ax ** .5 + ay ** .5), 0, 1) * 4; a = np.clip(a, 0, 1) + np.exp(-(x ** 2 + y ** 2) / .05) * .5; o = np.ones((N, N, 4)); o[..., 3] = np.clip(a * np.clip((1 - np.maximum(ax, ay)) * 8, 0, 1), 0, 1); save(o, 'twinkle')
prism(); party(); holo(); twinkle()
