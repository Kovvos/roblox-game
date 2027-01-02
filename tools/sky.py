"""Paints the two skies: python3 tools/sky.py   (writes assets/art/sky_*.png)
Every side blends into its neighbours and the top whichever way round it is used, so there are no seams."""
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
N = 1024
def sky(name, low, mid, high, clouds, stars, seed):
    t = np.linspace(0, 1, N)[:, None, None]; up = np.array(high, float); m = np.array(mid, float); lo = np.array(low, float)
    k = np.clip((t - .08) / .42, 0, 1); k2 = np.clip((t - .42) / .16, 0, 1); ease = lambda x: x * x * (3 - 2 * x)
    base = up * (1 - ease(k)) + m * ease(k); base = base * (1 - ease(k2)) + lo * ease(k2); base = np.repeat(base, N, 1)
    edge = np.minimum(np.minimum(np.arange(N), np.arange(N)[::-1]) / 190, 1)[None, :] * np.clip((np.arange(N)[:, None] - 20) / 160, 0, 1)
    for side in range(4):
        r = np.random.default_rng(seed + side); a = np.zeros((N, N, 3))
        for c in clouds: # soft drifting colour
            g = sum(np.asarray(Image.fromarray(r.uniform(0, 255, (s, s)).astype(np.uint8)).resize((N, N), Image.BICUBIC), float) / 255 * w for s, w in ((4, .5), (8, .28), (17, .14), (36, .08)))
            g = np.clip((g - .5) * 4.2, 0, 1) * np.clip((560 - np.arange(N)[:, None]) / 260, 0, 1) * edge; a += g[..., None] * np.array(c, float)
        im = Image.fromarray(np.clip(base + a, 0, 255).astype(np.uint8)); dots(im, r, stars, 540); im.save(f'assets/art/sky_{name}{side + 1}.png')
    r = np.random.default_rng(seed + 9); im = Image.new('RGB', (N, N), tuple(int(x) for x in high)); dots(im, r, stars * 2, N); im.save(f'assets/art/sky_{name}_up.png')
    Image.new('RGB', (64, 64), tuple(int(x) for x in low)).save(f'assets/art/sky_{name}_dn.png')
def dots(im, r, n, bottom):
    glow = Image.new('RGB', im.size); g = ImageDraw.Draw(glow); d = ImageDraw.Draw(im)
    for i in range(n):
        x, y = r.uniform(24, N - 24), r.uniform(24, bottom - 24) ** 1.0; s = r.choice([1.2, 1.6, 2.2, 3.2], p=[.5, .28, .16, .06]); c = [(255, 255, 255), (190, 220, 255), (255, 226, 190)][int(r.integers(3))]
        if s > 3: d.polygon([(x, y - 11), (x + 2.2, y - 2.2), (x + 11, y), (x + 2.2, y + 2.2), (x, y + 11), (x - 2.2, y + 2.2), (x - 11, y), (x - 2.2, y - 2.2)], fill=c); g.ellipse((x - 12, y - 12, x + 12, y + 12), fill=(70, 90, 150))
        else: d.ellipse((x - s, y - s, x + s, y + s), fill=c)
    im.paste(Image.fromarray(np.clip(np.asarray(im, int) + np.asarray(glow.filter(ImageFilter.GaussianBlur(7)), int), 0, 255).astype(np.uint8)))
sky('day', (24, 84, 255), (6, 44, 224), (6, 18, 134), [(70, 40, 120), (10, 70, 90)], 90, 3)
sky('night', (112, 48, 214), (52, 22, 150), (16, 8, 74), [(150, 30, 150), (10, 60, 130)], 190, 40)

def whirl(name): # a spiral overhead, with its arms sweeping past on every side
    y, x = np.mgrid[0:N, 0:N]; u, v = (x - N / 2) / (N / 2), (y - N / 2) / (N / 2); r = np.hypot(u, v); a = np.arctan2(v, u)
    def paint(s, k): # s: arm brightness 0..1, k: 0 rim .. 1 heart
        c = np.zeros((N, N, 3)) + np.array((48, 6, 150)); c += s[..., None] * np.array((150, 30, 110)); c += np.clip(s - .6, 0, 1)[..., None] * np.array((170, 170, 120)); return c
    arms = (np.sin(a * 2 + np.log(r + .06) * 7) * .5 + .5) ** 2 * np.clip(1.25 - r * .7, 0, 1); arms = arms * .8 + (np.sin(a * 3 + np.log(r + .05) * 11) * .5 + .5) ** 4 * .35
    edge = np.clip((1 - np.maximum(abs(u), abs(v))) / .25, 0, 1); im = paint(arms * edge + .22 * (1 - edge), 0) ; im *= np.clip((r - .1) / .08, 0, 1)[..., None]
    q = Image.fromarray(np.clip(im, 0, 255).astype(np.uint8)); dots(q, np.random.default_rng(5), 260, N); q.save(f'assets/art/sky_{name}_up.png')
    for side in range(4):
        t = y / N; e = np.minimum(np.minimum(x, N - 1 - x) / 200, 1) * np.clip(t / .12, 0, 1) * np.clip((.6 - t) / .2, 0, 1); s = (np.sin(t * 34 + np.sin(x / N * np.pi * 2 + side) * 2.2) * .5 + .5) ** 2 * .8
        im = paint(s * e + .22 * (1 - e), 0); q = Image.fromarray(np.clip(im, 0, 255).astype(np.uint8)); dots(q, np.random.default_rng(60 + side), 150, 560); q.save(f'assets/art/sky_{name}{side + 1}.png')
    Image.new('RGB', (64, 64), (81, 13, 174)).save(f'assets/art/sky_{name}_dn.png')
whirl('galaxy')
