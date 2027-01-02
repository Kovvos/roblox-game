"""Every animal as a pile of plain bricks (src/shared/Bricks/*.luau). These are what players see.
lune run tools/export.luau all && PYTHONPATH=tools python3 tools/bricks.py [id ...]
Flesh is cut into a coarse grid and neighbouring cells of one colour are joined into bigger bricks. Eyes, teeth, horns and
flames keep their own size and tilt. The grid gets coarser until the whole animal fits its budget of parts."""
import json, os, re, sys
import numpy as np
from lowpoly import vivid, SOLID, FIRE, FACE
from voxelize import reach, sdf
def near(shapes, P, h):
    # Distance to the nearest shape. Anything thinner than a brick is fattened enough that legs never break into crumbs.
    D = np.full(len(P), 1e3)
    for s in shapes:
        a, b = reach(s); close = np.all((P > a - 2 * h) & (P < b + 2 * h), 1)
        if close.any(): thin = min(s['s']) / 2 if s['k'] == 'ball' else max(s['s'][0], s['s'][1]); D[close] = np.minimum(D[close], sdf(s, P[close]) - max(0, .74 * h - thin))
    return D
def whole(cells):
    # Drops crumbs: cells that touch nothing else of their own part.
    left, keep = set(cells), {}
    while left:
        todo = [left.pop()]; lump = list(todo)
        while todo:
            c = todo.pop()
            for d in ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1)):
                n = tuple(a + b for a, b in zip(c, d))
                if n in left: left.remove(n); todo.append(n); lump.append(n)
        if len(lump) > 2 or len(cells) <= 4: keep.update({c: cells[c] for c in lump})
    return keep
def grow(cells, most):
    left, out = dict(cells), []
    while left:
        a = min(left, key=lambda c: (c[1], c[0], c[2])); want = left[a]; size = [1, 1, 1]; go = [1, 1, 1]
        while any(go): # widens every way in turn, so bricks stay chunky instead of turning into long planks
            for ax in (0, 2, 1):
                if not go[ax]: continue
                t = list(size); t[ax] += 1
                if t[ax] > most or any(left.get((a[0] + i, a[1] + j, a[2] + l)) != want for i in range(t[0]) for j in range(t[1]) for l in range(t[2])): go[ax] = 0
                else: size = t
        for i in range(size[0]):
            for j in range(size[1]):
                for l in range(size[2]): del left[(a[0] + i, a[1] + j, a[2] + l)]
        out.append((want, *a, *size))
    return out
def cut(item, n):
    flesh = [s for s in item['shapes'] if s['g'] not in FIRE]; R = [reach(s) for s in flesh]; lo, hi = np.min([r[0] for r in R], 0), np.max([r[1] for r in R], 0)
    core = [r for s, r in zip(flesh, R) if s['g'] in ('body', 'belly')] or R; span = np.max([r[1] for r in core], 0) - np.min([r[0] for r in core], 0)
    w = max(max(span[1], span[2]) / n, (hi - lo).max() / (n * 2)); org = np.array([-(np.floor(-lo[0] / w) + 2) * w - w / 2, 0, lo[2] - 2 * w]); parts = {}
    for s in item['shapes']:
        if s['g'] not in SOLID and s['g'] not in FIRE: parts.setdefault(s['t'] or 'M', {}).setdefault(s['g'], []).append(s)
    out = {}
    for t, groups in parts.items():
        box = [reach(s) for L in groups.values() for s in L]; a = np.floor((np.min([b[0] for b in box], 0) - org) / w).astype(int) - 1; b = np.ceil((np.max([b[1] for b in box], 0) - org) / w).astype(int) + 1; a[1] = max(a[1], 0)
        C = np.stack(np.meshgrid(*[np.arange(a[k], b[k]) for k in range(3)], indexing='ij'), -1).reshape(-1, 3); P = org + (C + .5) * w; best = np.full(len(C), -1); names = sorted(groups, key=lambda g: g != 'body')
        for k, g in enumerate(names): best[near(groups[g], P, w) < .06 * w] = k
        cells = {tuple(int(x) for x in c): names[k] for c, k in zip(C, best) if k >= 0}
        for g, *b in grow(whole(cells), 6): out.setdefault((t, g), []).append(b)
    return w, org, out
def extras(item, budget):
    L = []
    for s in item['shapes']:
        if s['g'] in SOLID:
            c = np.array(s['m']); Q = c[3:].reshape(3, 3)
            if s['k'] == 'ball': L.append((1 if s['g'] in FACE else 2, s, np.array(s['s']) * .9, c[:3], Q))
            else: # a taper: a thick half and a thin half
                r0, r1, d = s['s'][0], s['s'][1], s['s'][2]
                for f, r in ((.25, r0 * .9 + r1 * .1), (.75, r0 * .35 + r1 * .65)): L.append((2, s, np.array([2 * r * .82, 2 * r * .82, d * .54]), c[:3] + Q @ np.array([0, 0, -d * f]), Q))
    F = [s for s in item['shapes'] if s['g'] in FIRE]; F.sort(key=lambda s: -np.prod(s['s'])); room = max(0, budget - len(L))
    for s in F[:room]: c = np.array(s['m']); L.append((3, s, np.array(s['s']), c[:3], c[3:].reshape(3, 3)))
    return L, len(F)
f2 = lambda v: ('%.2f' % v).rstrip('0').rstrip('.') if abs(v) >= .005 else '0'
only, files = set(sys.argv[1:]), {}
for item in json.load(open('build/sculpts.json')):
    if only and item['id'] not in only: continue
    boss = item['kind'] == 'boss'; L, fires = extras(item, 130 if boss else 80); most = (420 if boss else 200) - min(len(L), 90); n = 26 if boss else 20
    while True:
        w, org, out = cut(item, n); k = sum(map(len, out.values()))
        if k <= most or n <= 9: break
        n -= 1
    used = {g for _, g in out} | {s['g'] for _, s, *_ in L}
    looks = ', '.join('%s = { %d, %d, %d, %d }' % (g, *[round(x * 255) for x in (l['c'] if g in FACE or g in FIRE else vivid(l['c']))], l['glow']) for g, l in item['looks'].items() if g in used)
    boxes = ', '.join('%s_%s = "%s"' % (t, g, ' '.join(str(v) for b in bs for v in b)) for (t, g), bs in out.items())
    more = ';'.join(' '.join([s['t'] or 'M', s['g'], *map(f2, size), *map(f2, at), *map(f2, Q.ravel())]) for _, s, size, at, Q in L)
    files.setdefault(item['id'][:2], []).append('\t%s = { unit = %.4f, origin = { %.4f, %.4f, %.4f }, looks = { %s }, boxes = { %s }, more = "%s" },\n' % (item['id'], w, *org, looks, boxes, more)); print(item['id'], 'grid', n, 'bricks', k, 'carved', len(L), 'of', fires, 'fire')
if not only:
    os.makedirs('src/shared/Bricks', exist_ok=True)
    for z, rows in files.items(): open(f'src/shared/Bricks/{z}.luau', 'w').write('-- Animals as plain bricks, written by tools/bricks.py. Boxes are x y z width height depth on a grid. Do not edit by hand.\nreturn {\n' + ''.join(rows) + '}\n')
