"""Builds the sculpts in build/sculpts.json out of chunky bevelled blocks with studs.

Writes assets/models/ID.glb, src/shared/ModelBounds.luau (where each piece sits) and src/shared/Shapes.luau
(the same sculpt as plain rounded parts, used until the meshes are uploaded).
Usage: lune run tools/export.luau all && python3 tools/lowpoly.py [id ...]
Pieces per moving part: solid (main colour), accent, face (never recoloured), any glowing colour.
"""
import colorsys, json, os, re, sys
import numpy as np, trimesh
from PIL import Image
from voxelize import reach
from studs import stud

FACE = {'eye', 'pupil', 'shine', 'dark', 'nose', 'tooth', 'cheek', 'iris', 'lid', 'tongue', 'whisker'}
ROUND = {'eye', 'pupil', 'shine', 'iris', 'dark'}  # eyes stay smooth and glossy
RUN, PX, COLS = 6, 32, 5  # a swatch holds 6 x 6 studs of 32 px
CELL = RUN * PX

def role(g, glow): return g if glow else 'face' if g in FACE else 'solid' if g == 'body' else 'accent'

def ball(s, sub):
    m = trimesh.creation.icosphere(sub, .5); c = np.array(s['m']); return trimesh.Trimesh((m.vertices * s['s']) @ c[3:].reshape(3, 3).T + c[:3], m.faces)

def vivid(c):
    """Pushes a colour toward pure and bright. Near-greys stay as they are."""
    h, s, v = colorsys.rgb_to_hsv(*c); return colorsys.hsv_to_rgb(h, min(1, s * 1.18) if s > .12 else s, min(1, v * 1.06 + .03))

def shade(c, k): return tuple(int(np.clip(x * 255 * k, 0, 255)) for x in c)

def sheet(colors):
    h = np.tile(stud(PX), (RUN, RUN)); out = np.zeros((CELL * max(1, -(-len(colors) // COLS)), CELL * COLS, 3))
    for i, (c, plain) in enumerate(colors):
        x0, y0 = i % COLS * CELL, i // COLS * CELL; c = np.array(c, float); k = h[..., None] * (0 if plain else 1)
        out[y0:y0 + CELL, x0:x0 + CELL] = np.where(k > 0, c + (255 - c) * k * .5, c * (1 + k))
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8)).quantize(128).convert('RGB')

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
    allr = [reach(s) for s in item['shapes']]; lo, hi = np.min([r[0] for r in allr], 0), np.max([r[1] for r in allr], 0); tall = max(hi[1], 1e-6)
    core = [r for s, r in zip(item['shapes'], allr) if s['g'] == 'body'] or allr; span = (np.max([r[1] for r in core], 0) - np.min([r[0] for r in core], 0)); step = max(span[1], span[2]) / 9  # one stud
    colors, pieces = [], {}
    def swatch(c, plain):
        if (c, plain) not in colors: colors.append((c, plain))
        return colors.index((c, plain))
    for s in item['shapes']:
        look, g, t = item['looks'][s['g']], s['g'], s['t'] or 'M'; r = role(g, look['glow']); into = pieces.setdefault(f'{t}_{r}', [])
        base = look['c'] if r == 'face' else vivid(look['c'])
        if g in ROUND and s['k'] == 'ball':
            m = ball(s, 2); i = swatch(shade(base, 1), True) if r == 'face' else 0
            into.append((m.vertices[m.faces], m.vertex_normals[m.faces], np.full((len(m.faces), 1), i), np.full((len(m.faces), 3, 2), .5), base)); continue
        T, N, I, U = [], [], [], []
        for P, n, flat in block(s):
            y = P[:, 1].mean() / tall; k = (1.1 if n[1] > .7 else .7 if n[1] < -.6 else 1 - .12 * (n[1] < -.2)) * (.9 if y < .22 else 1); col = shade(base, k if r != 'face' else 1)
            studded = flat is not None and r in ('solid', 'accent') and min(np.ptp(flat, 0)) > step * .95
            if studded:
                w = np.ptp(flat, 0); q = max(step, w.max() / (RUN - .1)); n_ = np.maximum(np.round(w / q), 1); uv = (flat - flat.min(0)) / w * n_ / RUN; uv = np.clip(uv, .004, .996)  # whole studs only
            else: uv = np.full((len(P), 2), .5 / RUN)
            i = swatch(col, r == 'face') if r in ('solid', 'accent', 'face') else 0
            for a in range(1, len(P) - 1): T.append(P[[0, a, a + 1]]); N.append([n] * 3); I.append([i]); U.append(uv[[0, a, a + 1]])
        into.append((np.array(T), np.array(N), np.array(I), np.array(U), base))
    img = sheet(colors); rows = img.height // CELL; scene, bounds, tris = trimesh.Scene(), {}, 0
    for name, chunks in pieces.items():
        T = np.concatenate([c[0] for c in chunks]); V = T.reshape(-1, 3); F = np.arange(len(V)).reshape(-1, 3); m = trimesh.Trimesh(V, F, vertex_normals=np.concatenate([c[1] for c in chunks]).reshape(-1, 3), process=False)
        if name.split('_', 1)[1] in ('solid', 'accent', 'face'):
            I = np.concatenate([c[2] for c in chunks]); uv = np.concatenate([c[3] for c in chunks])
            vis = np.stack([(I % COLS + uv[..., 0]) / COLS, 1 - (I // COLS + 1 - uv[..., 1]) / rows], -1).reshape(-1, 2); look = dict(name='palette', baseColorTexture=img, baseColorFactor=[1.0] * 4)
        else: vis, look = None, dict(name=name, baseColorFactor=[*chunks[0][4], 1.0])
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
        lines = [' '.join([s['t'] or 'M', s['g'], s['k'][0], *('%.2f' % x for x in s['s']), *('%.2f' % x for x in s['m'])]) for s in item['shapes']]
        looks = ', '.join('%s = { %d, %d, %d, %d }' % (g, *[round(x * 255) for x in l['c']], l['glow']) for g, l in item['looks'].items() if any(s['g'] == g for s in item['shapes']))
        joints = ', '.join('%s = { %s }' % (k, fmt(v)) for k, v in item['joints'].items() if k != '_')
        core = [np.array(v) for k, v in bounds.items() if k.split('_')[0] not in ('O', 'C')]  # halos and orbiting shards don't count as size
        lo = np.min([v[:3] - v[3:] / 2 for v in core], 0); hi = np.max([v[:3] + v[3:] / 2 for v in core], 0)
        B.append((item['id'], '\t%s = { move = "%s", coat = "%s", low = { %s }, high = { %s }, joints = { %s }, looks = { %s }, shapes = "%s" },' % (item['id'], item['move'], item.get('coat') or 'fur', fmt(lo), fmt(hi), joints, looks, ';'.join(lines))))
        print(item['id'], tris, len(bounds), flush=True)
    merge('src/shared/ModelBounds.luau', A); merge('src/shared/Shapes.luau', B)
