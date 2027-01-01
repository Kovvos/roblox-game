"""Builds the sculpts in build/sculpts.json out of thin studded brick plates, with smooth horns, teeth and eyes and pixel flames.

Writes assets/models/ID.glb, src/shared/ModelBounds.luau (where each piece sits) and src/shared/Shapes.luau
(the same sculpt as plain rounded parts, used until the meshes are uploaded).
Usage: lune run tools/export.luau all && python3 tools/lowpoly.py [id ...]
Pieces per moving part: solid (main colour), accent, face (never recoloured), any glowing colour.
"""
import colorsys, json, os, re, sys
import numpy as np, trimesh
from PIL import Image
from voxelize import sdf, reach
from studs import stud

FACE = {'eye', 'pupil', 'shine', 'dark', 'nose', 'tooth', 'cheek', 'iris', 'lid', 'tongue', 'whisker'}
SOLID = {'eye', 'pupil', 'shine', 'iris', 'dark', 'glow', 'tooth', 'horn', 'whisker', 'lid', 'nose', 'gold'}  # single carved pieces
FIRE = {'fa', 'fb', 'fc'}
RUN, PX, COLS = 8, 24, 5  # a swatch holds 8 x 8 bricks
CELL = RUN * PX

def role(g, glow): return g if glow else 'face' if g in FACE else 'solid' if g == 'body' else 'accent'

def ball(s, sub):
    m = trimesh.creation.icosphere(sub, .5); c = np.array(s['m']); return trimesh.Trimesh((m.vertices * s['s']) @ c[3:].reshape(3, 3).T + c[:3], m.faces)

def vivid(c):
    """Pushes a colour toward pure and bright. Near-greys stay as they are."""
    h, s, v = colorsys.rgb_to_hsv(*c); return colorsys.hsv_to_rgb(h, min(1, s * 1.18) if s > .12 else s, min(1, v * 1.06 + .03))

def shade(c, k): return tuple(int(np.clip(x * 255 * k, 0, 255)) for x in c)

def sheet(colors):
    """Every swatch comes twice as tall as needed: brick tops with studs, then brick sides in thin layers. Each brick is a hair lighter or darker."""
    r = np.random.default_rng(5); top = np.tile(stud(PX, .02), (RUN, RUN)); y, x = np.mgrid[0:CELL, 0:CELL]; row, cx = y // (PX // 2), x
    shift = (row % 2) * (PX // 2); col = ((x + shift) // PX); side = np.zeros((CELL, CELL)); fy, fx = y % (PX // 2), (x + shift) % PX
    side[fy == PX // 2 - 1] = -.2; side[fy == 0] = .09; side[(fx == 0)] = np.minimum(side[fx == 0], -.13)
    jt = r.normal(0, .028, (RUN, RUN)).repeat(PX, 0).repeat(PX, 1); js = r.normal(0, .035, (RUN * 2, RUN + 2))[row, col]
    out = np.zeros((CELL * max(1, -(-len(colors) // COLS)), CELL * COLS, 3))
    for i, (c, kind) in enumerate(colors):
        x0, y0 = i % COLS * CELL, i // COLS * CELL; c = np.array(c, float); k = (top + jt if kind == 'top' else side + js if kind == 'side' else np.zeros_like(top))[..., None]
        out[y0:y0 + CELL, x0:x0 + CELL] = np.where(k > 0, c + (255 - c) * k * .5, c * (1 + k))
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8)).quantize(128).convert('RGB')

def near(shapes, P, h):
    """Distance to the nearest of these shapes. Anything thinner than a brick is fattened to one brick."""
    D = np.full(len(P), 1e3)
    for s in shapes:
        a, b = reach(s); close = np.all((P > a - 2 * h) & (P < b + 2 * h), 1)
        if close.any(): thin = min(s['s']) / 2 if s['k'] == 'ball' else max(s['s'][0], s['s'][1]); D[close] = np.minimum(D[close], sdf(s, P[close]) - max(0, .5 * h - thin))
    return D

def quads(cells, solid, paint, runs):
    """Walks the outside of a pile of bricks and joins neighbouring faces of one colour into rectangles."""
    out = []
    for axis in range(3):
        p, q = [(2, 1), (0, 2), (0, 1)][axis]; most = runs[1] if q == 1 else runs[0]
        for sign in (1, -1):
            layers = {}
            for c in cells:
                n = list(c); n[axis] += sign
                if tuple(n) not in solid: layers.setdefault(c[axis], {})[(c[p], c[q])] = paint(c, axis, sign)
            for d, grid in layers.items():
                for start in sorted(grid, key=lambda k: (k[1], k[0])):
                    if start not in grid: continue
                    col = grid[start]; u, v = start; w = 1
                    while w < runs[0] and grid.get((u + w, v)) == col: w += 1
                    t = 1
                    while t < most and all(grid.get((u + i, v + t)) == col for i in range(w)): t += 1
                    for i in range(w):
                        for k in range(t): del grid[(u + i, v + k)]
                    out.append((axis, sign, d, u, v, w, t, col))
    return out

def block(s):
    """Flat faces of one chunk as (corners, normal, flat coordinates or None). Balls become bevelled boxes, cones tapered posts."""
    c = np.array(s['m']); R, O = c[3:].reshape(3, 3), c[:3]; out = []
    def face(P, axis=None):
        P = np.array(P, float); n = np.cross(P[1] - P[0], P[2] - P[0]); l = np.linalg.norm(n)
        if l < 1e-9 and len(P) > 3: n = np.cross(P[2] - P[0], P[3] - P[0]); l = np.linalg.norm(n)
        if l < 1e-9: return
        n /= l
        if np.dot(n, P.mean(0) - mid) < 0: P, n = P[::-1], -n
        flat = None
        if axis is not None:
            u = np.eye(3)[axis]; u = u - n * (u @ n); u /= np.linalg.norm(u); w = np.cross(n, u); w = w if abs(w[1]) < .3 or w[1] > 0 else -w; flat = np.stack([P @ u, P @ w], 1)
        out.append((P @ R.T + O, R @ n, flat))
    if s['k'] == 'ball':
        H = np.array(s['s']) / 2 * .93; b = min(H) * .4; mid = np.zeros(3); I = H - b
        for a in range(3):
            p, q = [(2, 1), (0, 2), (0, 1)][a]
            for g in (1, -1):
                P = []
                for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1)): v = np.zeros(3); v[a] = g * H[a]; v[p] = x * I[p]; v[q] = y * I[q]; P.append(v)
                face(P, p)
            for x in (1, -1):
                for y in (1, -1): # the twelve bevels
                    P = []
                    for e, k in ((-1, 0), (1, 0), (1, 1), (-1, 1)): v = np.zeros(3); v[a] = e * I[a]; v[p] = x * (H[p] if k == 0 else I[p]); v[q] = y * (I[q] if k == 0 else H[q]); P.append(v)
                    face(P)
        for g in np.ndindex(2, 2, 2):
            g = np.array(g) * 2 - 1; face([g * np.where(np.arange(3) == a, H, I) for a in range(3)])
    else:
        r0, r1, L = s['s'][0] * .9, s['s'][1] * .9, s['s'][2]; mid = np.array([0, 0, -L / 2])
        ring = lambda r, z: [np.array([x * r, y * r, z]) for x, y in ((1, -.55), (1, .55), (.55, 1), (-.55, 1), (-1, .55), (-1, -.55), (-.55, -1), (.55, -1))]
        rs = [ring(r0 * .62, r0 * .55), ring(r0, 0), ring(r1, -L), ring(r1 * .62, -L - r1 * .55)]
        for A, B in zip(rs, rs[1:]):
            for k in range(8): face([A[k], A[(k + 1) % 8], B[(k + 1) % 8], B[k]], 2 if A is rs[1] and k % 2 == 0 else None)
        face(rs[0]); face(rs[3])
    return out

def build(item):
    flesh = [s for s in item['shapes'] if s['g'] not in FIRE]; allr = [reach(s) for s in flesh]; lo, hi = np.min([r[0] for r in allr], 0), np.max([r[1] for r in allr], 0); tall = max(hi[1], 1e-6); boss = item['kind'] == 'boss'
    core = [r for s, r in zip(flesh, allr) if s['g'] in ('body', 'belly')] or allr; span = np.max([r[1] for r in core], 0) - np.min([r[0] for r in core], 0)
    w = max(max(span[1], span[2]) / (38 if boss else 32), (hi - lo).max() / 60); S = np.array([w, w / 2, w]); org = np.array([-(np.floor(-lo[0] / w) + 3) * w - w / 2, 0, lo[2] - 3 * w])
    colors, pieces, parts, piles = [], {}, {}, {}
    def swatch(c, kind):
        if (c, kind) not in colors: colors.append((c, kind))
        return colors.index((c, kind))
    def add(name, T, N, I, U, base): pieces.setdefault(name, []).append((np.array(T), np.array(N), np.array(I), np.array(U), base))
    for s in item['shapes']:
        if s['g'] not in SOLID and s['g'] not in FIRE: parts.setdefault(s['t'], {}).setdefault(s['g'], []).append(s); continue
        look, g = item['looks'][s['g']], s['g']; r = role(g, look['glow']); base = look['c'] if r == 'face' or g in FIRE else vivid(look['c']); T, N, I, U = [], [], [], []
        if g in FIRE: faces = []; c = np.array(s['m']); R = c[3:].reshape(3, 3); e = np.array(s['s']) / 2
        if g in FIRE:
            for a in range(3):
                p, q = [(2, 1), (0, 2), (0, 1)][a]
                for k in (1, -1):
                    P = np.zeros((4, 3)); P[:, a] = k * e[a]; P[:, p] = np.array([-1, 1, 1, -1]) * e[p] * (1 if k * (1 if a != 1 else 1) > 0 else -1); P[:, q] = np.array([-1, -1, 1, 1]) * e[q]; n = np.zeros(3); n[a] = k
                    if np.dot(np.cross(P[1] - P[0], P[2] - P[0]), n) < 0: P = P[::-1]
                    faces.append((P @ R.T + c[:3], R @ n, None))
        else: faces = block(s)
        for P, n, _ in faces:
            col = shade(base, 1 if r == 'face' else 1.08 if n[1] > .7 else .74 if n[1] < -.6 else .94); i = swatch(col, 'plain') if r in ('solid', 'accent', 'face') else 0
            for a in range(1, len(P) - 1): T.append(P[[0, a, a + 1]]); N.append([n] * 3); I.append([i]); U.append(np.full((3, 2), .5))
        add(f"{s['t'] or 'M'}_{r}", T, N, I, U, base)
    # Each moving part sits a hair off the others, so two surfaces never share one place and flicker.
    kin = lambda t: t[0] + t[2:] if len(t) > 1 and t[1] in 'LR' else t
    names = sorted({kin(t) for t in parts}); away = lambda n, k: ((n * k) % 1 * .5 + .25) * (1 if n % 2 else -1)
    home = {t: org + (0 if t == '' else w * .22) * np.array([away(names.index(kin(t)), .618) * (-1 if t[1:2] == 'L' else 1), away(names.index(kin(t)) + 3, .414), away(names.index(kin(t)) + 6, .732)]) for t in parts}
    for t, groups in parts.items():
        box = [reach(s) for L in groups.values() for s in L]; a = np.floor((np.min([b[0] for b in box], 0) - org) / S).astype(int) - 2; b = np.ceil((np.max([b[1] for b in box], 0) - org) / S).astype(int) + 2; a[1] = max(a[1], 0)
        C = np.stack(np.meshgrid(*[np.arange(a[k], b[k]) for k in range(3)], indexing='ij'), -1).reshape(-1, 3); P = home[t] + (C + .5) * S; best = np.full(len(C), -1); names = sorted(groups, key=lambda g: g != 'body')
        for n, g in enumerate(names): inside = near(groups[g], P, w) < .04 * w; best[inside] = n
        piles[t] = {tuple(c): names[n] for c, n in zip(C, best) if n >= 0}
    # Shoulders: every moving part carries a hidden lump of the body around its joint, so nothing opens up when it turns.
    for t, pile in piles.items():
        parent = {'J': 'H'}.get(t, t[:-1] if len(t) == 3 else '')
        if t in ('', 'O', 'C') or t not in item['joints'] or parent not in piles or not pile: continue
        J = np.array(item['joints'][t]); pts = np.array([org + (np.array(c) + .5) * S for c in pile]); close = pts[np.linalg.norm(pts - J, axis=1) < 6 * w]; r = float(np.clip((np.sort(np.ptp(close, 0))[1] + w) * .5 if len(close) else 2 * w, 1.5 * w, 5 * w))
        c0 = np.floor((J - r - org) / S).astype(int); c1 = np.ceil((J + r - org) / S).astype(int); up = piles[parent]
        for c in np.ndindex(*(c1 - c0 + 1)):
            c = tuple(int(x) for x in np.array(c) + c0)
            if c not in pile and c in up and np.linalg.norm(org + (np.array(c) + .5) * S - J) <= r and all((c[0] + x, c[1] + y, c[2] + z) in up for x, y, z in ((1, 0, 0), (-1, 0, 0), (0, 2, 0), (0, -2, 0), (0, 0, 1), (0, 0, -1))): pile[c] = up[c]
    for t, pile in piles.items():
        roles = {c: role(g, item['looks'][g]['glow']) for c, g in pile.items()}; solid = set(pile)
        for r in sorted(set(roles.values())):
            plain = r not in ('solid', 'accent', 'face')
            def paint(c, axis, sign):
                look = item['looks'][pile[c]]
                if plain: return pile[c]
                y = (c[1] + .5) * S[1] / tall; k = 1.08 if axis == 1 and sign > 0 else .68 if axis == 1 else (.98 if axis == 2 else .9) * (1 if y > .3 else .93); return (shade(look['c'] if r == 'face' else vivid(look['c']), k), 'top' if axis == 1 else 'side')
            T, N, I, U, base = [], [], [], [], None
            for axis, sign, d, u, v, n1, n2, col in quads([c for c in pile if roles[c] == r], solid, paint, (64, 64) if plain else (RUN, RUN * 2)):
                p, q = [(2, 1), (0, 2), (0, 1)][axis]; X = np.zeros((4, 3)); X[:, axis] = d + (sign > 0); X[:, p] = u + np.array([0, 1, 1, 0]) * n1; X[:, q] = v + np.array([0, 0, 1, 1]) * n2; X = home[t] + X * S; n = np.zeros(3); n[axis] = sign
                f = [(0, 1, 2), (0, 2, 3)] if np.dot(np.cross(X[1] - X[0], X[2] - X[0]), n) > 0 else [(0, 2, 1), (0, 3, 2)]
                if plain: i, uv = 0, np.zeros((4, 2)); base = item['looks'][col]['c']
                else: i = swatch(*col); tv = n2 / RUN if axis == 1 else n2 / RUN / 2; o = np.array([(u * 3 + v) % max(1, RUN - n1 + 1) / RUN, 0]); uv = np.clip(np.array([(0, 0), (n1 / RUN, 0), (n1 / RUN, tv), (0, tv)]) + o, .003, .997)
                for tri in f: T.append(X[list(tri)]); N.append([n] * 3); I.append([i]); U.append(uv[list(tri)])
            if T: add(f"{t or 'M'}_{r}", T, N, I, U, base)
    img = sheet(colors); rows = img.height // CELL; scene, bounds, tris = trimesh.Scene(), {}, 0
    for name, chunks in pieces.items():
        T = np.concatenate([c[0] for c in chunks]); V = T.reshape(-1, 3); F = np.arange(len(V)).reshape(-1, 3); m = trimesh.Trimesh(V, F, vertex_normals=np.concatenate([c[1] for c in chunks]).reshape(-1, 3), process=False)
        if name.split('_', 1)[1] in ('solid', 'accent', 'face'):
            I = np.concatenate([c[2] for c in chunks]); uv = np.concatenate([c[3] for c in chunks])
            vis = np.stack([(I % COLS + uv[..., 0]) / COLS, 1 - (I // COLS + 1 - uv[..., 1]) / rows], -1).reshape(-1, 2); look = dict(name='palette', baseColorTexture=img, baseColorFactor=[1.0] * 4)
        else: vis, look = None, dict(name=name, baseColorFactor=[*next(c[4] for c in chunks if c[4] is not None), 1.0])
        m.visual = trimesh.visual.TextureVisuals(uv=vis, material=trimesh.visual.material.PBRMaterial(roughnessFactor=.75, metallicFactor=0, **look))
        scene.add_geometry(m, node_name=name, geom_name=name); bounds[name] = [*((V.min(0) + V.max(0)) / 2), *(V.max(0) - V.min(0))]; tris += len(F)
    return scene, bounds, tris

fmt = lambda v: ', '.join(('%.3f' % x).rstrip('0').rstrip('.') for x in v)
def merge(path, rows):
    text = open(path).read()
    for name, row in rows: 
        old = re.search(r'^\t%s = \{.*\},\n' % name, text, re.M); text = text.replace(old.group(0), row + '\n') if old else text.rstrip()[:-1] + row + '\n}\n'
    open(path, 'w').write(text)

if __name__ == '__main__':
    only = set(sys.argv[1:]); os.makedirs('assets/models', exist_ok=True); A, B = [], []
    if not os.path.exists('src/shared/Shapes.luau'): open('src/shared/Shapes.luau', 'w').write('-- Every animal as rounded parts, written by tools/lowpoly.py: tag group kind sizeX sizeY sizeZ then the frame. Do not edit by hand.\nreturn {\n}\n')
    for item in json.load(open('build/sculpts.json')):
        if only and item['id'] not in only: continue
        scene, bounds, tris = build(item); scene.export(f"assets/models/{item['id']}.glb", include_normals=True)
        A.append((item['id'], '\t%s = { %s },' % (item['id'], ', '.join('%s = { %s }' % (k, fmt(v)) for k, v in bounds.items()))))
        lines = [' '.join([s['t'] or 'M', s['g'], s['k'][0], *('%.2f' % x for x in s['s']), *('%.2f' % x for x in s['m'])]) for s in item['shapes'] if s['g'] not in FIRE]
        looks = ', '.join('%s = { %d, %d, %d, %d }' % (g, *[round(x * 255) for x in l['c']], l['glow']) for g, l in item['looks'].items() if any(s['g'] == g for s in item['shapes']))
        joints = ', '.join('%s = { %s }' % (k, fmt(v)) for k, v in item['joints'].items() if k != '_')
        core = [np.array(v) for k, v in bounds.items() if k.split('_')[0] not in ('O', 'C') and k.split('_')[1] not in FIRE]  # halos and orbiting shards don't count as size
        lo = np.min([v[:3] - v[3:] / 2 for v in core], 0); hi = np.max([v[:3] + v[3:] / 2 for v in core], 0)
        B.append((item['id'], '\t%s = { move = "%s", coat = "%s", low = { %s }, high = { %s }, joints = { %s }, looks = { %s }, shapes = "%s" },' % (item['id'], item['move'], item.get('coat') or 'fur', fmt(lo), fmt(hi), joints, looks, ';'.join(lines))))
        print(item['id'], tris, len(bounds), flush=True)
    merge('src/shared/ModelBounds.luau', A); merge('src/shared/Shapes.luau', B)
