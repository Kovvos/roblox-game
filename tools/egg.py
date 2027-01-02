"""Builds the Snowglobe Egg from plain bricks (src/shared/Voxels.luau), sorted into twelve shell pieces so it can crack open:
python3 tools/egg.py      It is made of ordinary parts on purpose: an uploaded mesh of it did not show up in the real game."""
import re, numpy as np
N, ROWS, H = 12, 17, 2.64; h = H / ROWS
r = np.random.default_rng(11); k = np.arange(N) + .5; ph = np.arccos(1 - 2 * k / N); th = np.pi * (1 + 5 ** .5) * k
seeds = np.stack([np.cos(th) * np.sin(ph), np.cos(ph), np.sin(th) * np.sin(ph)], 1)
LOOK = dict(snow=(250, 253, 255), ice=(150, 226, 255), sky=(96, 160, 255), deep=(122, 74, 255), gold=(255, 200, 40), pink=(255, 79, 190), mint=(74, 255, 208))
def inside(x, y, z, s=1):
    w = .98 * s * np.sqrt(max(0, 1 - ((y - .42) / (.58 if y > .42 else .42) / (1 if s == 1 else .9)) ** 2)); return x * x + z * z <= w * w
cells = {}; M = 7
for a in np.ndindex(2 * M + 1, ROWS, 2 * M + 1):
    x, y, z = (a[0] - M) * h, (a[1] + .5) / ROWS, (a[2] - M) * h
    if not inside(x, y, z) or inside(x, y, z, .76): continue
    u = np.array([x, (y - .46) * H * .8, z]); u /= np.linalg.norm(u); turn = int(round(np.arctan2(z, x) / np.pi * 8)) % 4; row = a[1] - (0 if turn in (0, 2) else 1 if turn == 1 else -1)
    drip = ROWS - 4 + (int(round(np.arctan2(z, x) / np.pi * 6)) % 3 == 0)
    col = 'pink' if row == 7 else 'gold' if row == 8 else "snow" if a[1] >= drip else 'mint' if (a[0] * 7 + a[2] * 3 + a[1] * 5) % 19 == 0 else 'ice' if a[1] > 9 else 'sky' if a[1] > 3 else 'deep'
    cells[a] = (int((u @ seeds.T).argmax()), col)
boxes = {}; left = dict(cells)
while left: # greedy: grow each brick as far as its colour and piece go
    a = min(left); want = left[a]; size = [1, 1, 1]
    for ax in (0, 2, 1):
        while True:
            t = list(size); t[ax] += 1
            if t[ax] > 4 or any(left.get((a[0] + i, a[1] + j, a[2] + l)) != want for i in range(t[0]) for j in range(t[1]) for l in range(t[2])): break
            size = t
    for i in range(size[0]):
        for j in range(size[1]):
            for l in range(size[2]): del left[(a[0] + i, a[1] + j, a[2] + l)]
    boxes.setdefault(f'S{chr(97 + want[0])}_{want[1]}', []).append([*a, *size])
row = '\tegg = {\n\t\torigin = { %.4f, 0, %.4f }, unit = %.4f, joints = {  },\n' % (-(M + .5) * h, -(M + .5) * h, h) + '\t\tlooks = { ' + ', '.join('%s = { %d, %d, %d, 0 }' % (n, *c) for n, c in LOOK.items()) + ' },\n\t\tboxes = { ' + ', '.join('%s = "%s"' % (n, ' '.join(str(v) for b in bs for v in b)) for n, bs in boxes.items()) + ' },\n\t},\n'
p = 'src/shared/Voxels.luau'; t = open(p).read(); t = re.sub(r'^\tegg = \{\n.*?^\t\},\n', '', t, flags=re.S | re.M); i = t.index('return {\n') + 9; open(p, 'w').write(t[:i] + row + t[i:])
for p in ('src/shared/Shapes.luau', 'src/shared/ModelBounds.luau'):
    t = open(p).read(); open(p, 'w').write(re.sub(r'^\tegg = .*\n', '', t, flags=re.M))
print('egg', sum(map(len, boxes.values())), 'bricks')
