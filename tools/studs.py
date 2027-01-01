"""The stud: a raised square with a soft dark L on two sides and a light edge on the others, like the classic Roblox one."""
import numpy as np
from PIL import Image, ImageFilter
def stud(n, seam=.035):
    """One n x n tile of brightness, from -.3 (shadow) to +.2 (light)."""
    k = 8; N = n * k; y, x = np.mgrid[0:N, 0:N] / N; a = np.zeros((N, N)); lo, hi, w = .2, .8, .085
    inx, iny = (x > lo - w) & (x < hi + w), (y > lo - w) & (y < hi + w)
    a[((x < lo) & (x > lo - w) & iny) | ((y > hi) & (y < hi + w) & inx)] = -.3           # shadow: left and bottom
    a[((x > hi) & (x < hi + w * .6) & iny) | ((y < lo) & (y > lo - w * .6) & inx)] = .14  # light: right and top
    a[(x > lo) & (x < hi) & (y > lo) & (y < hi)] = .05
    line = .03; a[(x < line) | (x > 1 - line) | (y < line) | (y > 1 - line)] = -seam     # a faint seam
    im = Image.fromarray(((a + .5) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(k * n / 90)).resize((n, n), Image.BOX); return np.asarray(im, float) / 255 - .5
