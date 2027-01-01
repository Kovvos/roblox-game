"""Skin patterns: fur, scales, feathers, stone and sleek. Painted into every animal's texture by lowpoly.py, and
saved as materials (python3 tools/coats.py) for mutated animals, which are one colour but still need a coat."""
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

def pattern(coat, n):
    """A tiling height picture, 0 to 1, n pixels wide."""
    r = np.random.default_rng(5); k = n * 2; im = Image.new('L', (k * 3, k * 3), 120); d = ImageDraw.Draw(im); u = k / 64
    def each(x, y, f):
        for a in (0, 1, 2):
            for b in (0, 1, 2): f(x + a * k, y + b * k)
    if coat == 'fur':
        for i in range(150): # overlapping locks that all fall the same way
            x, y, w, h, c = r.uniform(0, k), (i / 150) * k, r.uniform(2.6, 4.6) * u, r.uniform(9, 15) * u, int(r.uniform(70, 235)); s = r.uniform(-2.5, 2.5) * u
            each(x, y, lambda X, Y: d.polygon([(X - w, Y), (X + w, Y), (X + w * .5 + s * .5, Y + h * .6), (X + s, Y + h), (X - w * .5 + s * .5, Y + h * .6)], fill=c, outline=max(0, c - 55)))
    elif coat in ('scale', 'feather'):
        rows, cols = (8, 6) if coat == 'scale' else (6, 5); w, h = k / cols, k / rows
        for j in range(rows * 3 + 1, -2, -1):
            for i in range(-1, cols * 3 + 1):
                x, y = (i + (j % 2) * .5) * w, j * h; c = 150 + int(r.integers(-28, 28)) if 0 else 150 + ((i % cols) * 37 + (j % rows) * 53) % 56 - 28
                if coat == 'scale': d.ellipse((x - w * .56, y - h * .9, x + w * .56, y + h * .95), fill=c, outline=52, width=max(1, int(1.6 * u))); d.arc((x - w * .36, y - h * .7, x + w * .36, y + h * .62), 200, 320, fill=min(255, c + 70), width=max(1, int(1.8 * u)))
                else:
                    d.polygon([(x - w * .52, y - h), (x + w * .52, y - h), (x + w * .5, y + h * .2), (x, y + h * 1.05), (x - w * .5, y + h * .2)], fill=c, outline=58); d.line((x, y - h * .8, x, y + h * .8), fill=min(255, c + 70), width=max(1, int(1.4 * u)))
    elif coat == 'stone':
        P = r.uniform(0, 1, (16, 2)); V = r.uniform(70, 220, 16); g = (np.stack(np.meshgrid(np.arange(k), np.arange(k)), -1) + .5) / k; D = np.abs(g[:, :, None] - P); D = np.minimum(D, 1 - D); D = np.sqrt((D ** 2).sum(-1)); o = np.sort(D, -1)
        a = V[D.argmin(-1)]; a = np.where(o[..., 1] - o[..., 0] < .022, 30, a); return np.asarray(Image.fromarray(a.astype(np.uint8)).resize((n, n), Image.LANCZOS), float) / 255
    else:
        for i in range(26):
            x, y, s, c = r.uniform(0, k), r.uniform(0, k), r.uniform(3, 10) * u, int(r.uniform(85, 190)); each(x, y, lambda X, Y: d.ellipse((X - s, Y - s * .7, X + s, Y + s * .7), fill=c))
        im = im.filter(ImageFilter.GaussianBlur(1.6 * u))
    return np.asarray(im.crop((k, k, 2 * k, 2 * k)).resize((n, n), Image.LANCZOS), float) / 255

DEPTH = {'fur': .30, 'scale': .30, 'feather': .28, 'stone': .30, 'sleek': .16}
if __name__ == '__main__':
    for coat in DEPTH:
        h = pattern(coat, 256); c = np.clip(1 - DEPTH[coat] * (1 - h) * 1.25, 0, 1); Image.fromarray((np.stack([c] * 3, -1) * 255).astype(np.uint8)).save(f'assets/art/coat_{coat}.png')
        gx, gy = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 2.4, (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 2.4; n = np.stack([-gx, gy, np.ones_like(h)], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True)
        Image.fromarray(((n * .5 + .5) * 255).astype(np.uint8)).save(f'assets/art/coat_{coat}_n.png')
    Image.fromarray(np.full((16, 16, 3), 236, np.uint8)).save('assets/art/coat_rough.png') # matte
    a = np.zeros((128, 128, 4), np.uint8); a[..., :3] = 255; a[:64, :64, 3] = a[64:, 64:, 3] = 255; Image.fromarray(a).save('assets/art/checker.png') # the two-tone squares on floors and walls
