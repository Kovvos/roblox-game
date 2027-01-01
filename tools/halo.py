# The ring of light under the glove on screen. White, so the game can tint it to match the glove.
import numpy as np
from PIL import Image
W, H = 768, 384
y, x = np.mgrid[0:H, 0:W].astype(float)
cx, cy, rx, ry = W / 2, H * .7, W * .44, H * .24
r = np.hypot((x - cx) / rx, (y - cy) / ry)
a = np.zeros((H, W))
line = lambda at, w, s: s * np.clip((w - abs(r - at)) / .012 + .5, 0, 1)
a = np.maximum(a, line(.9, .035, 1))
ang = np.arctan2((y - cy) / ry, (x - cx) / rx)
dash = (np.sin(ang * 12) > -.1)
a = np.maximum(a, line(.72, .03, .75) * dash)
a = np.maximum(a, .38 * np.clip(1 - r, 0, 1) ** .6)                    # glow on the floor
a = np.maximum(a, .5 * np.exp(-np.clip(r - .9, 0, 9) * 14) * (r > .9)) # bloom outside
up = np.clip((cy - y) / (H * .66), 0, 1)                               # light rising off it
wide = 1 - np.clip(abs(x - cx) / (rx * (.72 + up * .22)), 0, 1)
a = np.maximum(a, .34 * (y < cy) * (1 - up) ** 1.5 * np.clip(wide * 5, 0, 1))
out = np.full((H, W, 4), 255, np.uint8); out[..., 3] = np.clip(a * 255, 0, 255)
Image.fromarray(out).save('assets/art/halo.png')
