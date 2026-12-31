"""Melts the sculpts in build/sculpts.json into low-poly animals with studs and black outlines.

Writes assets/models/ID.glb, src/shared/ModelBounds.luau (where each piece sits) and src/shared/Shapes.luau
(the same sculpt as plain rounded parts, used until the meshes are uploaded).
Usage: lune run tools/export.luau all && python3 tools/lowpoly.py [id ...]
Pieces per moving part: solid (main colour), accent, face (never recoloured), any glowing colour, ink (outline).
"""
import json, os, re, sys
import numpy as np, trimesh, fast_simplification
from skimage import measure
from PIL import Image, ImageDraw
from voxelize import sdf, reach

FACE = {'eye', 'pupil', 'shine', 'dark', 'nose', 'tooth', 'cheek', 'iris', 'lid'}
CELL, SPAN = 128, 4.0  # one swatch is 128 px and covers 4 units of model

def role(g, glow): return g if glow else 'face' if g in FACE else 'solid' if g == 'body' else 'accent'

def melt(shapes, blend, h):
    lo = np.min([reach(s)[0] for s in shapes], 0) - 3 * h - blend; hi = np.max([reach(s)[1] for s in shapes], 0) + 3 * h + blend
    n = np.maximum(((hi - lo) / h).astype(int) + 1, 4); ax = [lo[k] + np.arange(n[k]) * h for k in range(3)]
    P = np.stack(np.meshgrid(*ax, indexing='ij'), -1); D = np.full(P.shape[:3], 1e3)
    for s in shapes:
        a, b = reach(s); i0 = np.clip(((a - lo) / h - 4 - blend / h).astype(int), 0, n); i1 = np.clip(((b - lo) / h + 5 + blend / h).astype(int), 0, n)
        sl = tuple(slice(p, q) for p, q in zip(i0, i1)); d = sdf(s, P[sl]); o = D[sl]
        k = np.clip(.5 + .5 * (o - d) / blend, 0, 1); D[sl] = np.where(o > 1e2, d, o + (d - o) * k - blend * k * (1 - k))
    if D.min() >= 0: return None
    v, f, _, _ = measure.marching_cubes(D, 0, spacing=(h, h, h)); m = trimesh.Trimesh(v + lo, f[:, ::-1], process=True)
    return m if m.volume >= 0 else trimesh.Trimesh(m.vertices, m.faces[:, ::-1])

def ball(s, sub):
    m = trimesh.creation.icosphere(sub, .5); c = np.array(s['m']); return trimesh.Trimesh((m.vertices * s['s']) @ c[3:].reshape(3, 3).T + c[:3], m.faces)

def shade(c, k): return tuple(int(np.clip(x * 255 * k + (10 if k < 1 else 0) * (i == 2), 0, 255)) for i, x in enumerate(c))

def sheet(colors):
    im = Image.new('RGB', (CELL * 8, CELL * max(1, -(-len(colors) // 8)))); d = ImageDraw.Draw(im)
    for i, (c, plain) in enumerate(colors):
        x0, y0 = i % 8 * CELL, i // 8 * CELL; d.rectangle((x0, y0, x0 + CELL, y0 + CELL), fill=c)
        if plain: continue
        li, dk = tuple(min(255, int(v + (255 - v) * .20)) for v in c), tuple(int(v * .76) for v in c); q = CELL // 8
        for a in range(8):
            for b in range(8):
                x, y = x0 + a * q + 4, y0 + b * q + 4; d.line((x, y + 8, x, y, x + 8, y), fill=li, width=2); d.line((x + 8, y, x + 8, y + 8, x, y + 8), fill=dk, width=2)
    return im

def build(item):
    allr = [reach(s) for s in item['shapes']]; big = (np.max([r[1] for r in allr], 0) - np.min([r[0] for r in allr], 0)).max(); boss = item['kind'] == 'boss'
    parts = {}
    for s in item['shapes']: parts.setdefault((s['t'], s['g']), []).append(s)
    colors, pieces, hulls = [], {}, {}
    def swatch(c, plain):
        if (c, plain) not in colors: colors.append((c, plain))
        return colors.index((c, plain))
    for (t, g), shapes in parts.items():
        look = item['looks'][g]; r = role(g, look['glow'])
        if r == 'face' and all(s['k'] == 'ball' for s in shapes): m = trimesh.util.concatenate([ball(s, 2) for s in shapes])
        else:
            size = (np.max([reach(s)[1] for s in shapes], 0) - np.min([reach(s)[0] for s in shapes], 0)).max(); thin = min(min(s['s'][:2]) for s in shapes)
            h = max(min(size / 40, max(thin, .04) / 2.2), size / 110); m = melt(shapes, (.22 if g == 'body' else .10) * min(1, big / 5), h)
            if m is None or len(m.faces) < 8: m = trimesh.util.concatenate([ball(s, 1) for s in shapes if s['k'] == 'ball'] or [trimesh.creation.icosphere(1, .05)])
            m.merge_vertices(); goal = int(np.clip(m.area * (26 if g == 'body' else 34) * (6 / big) ** 1.2, 60, 1500 if boss else 900))
            if len(m.faces) > goal: v, f = fast_simplification.simplify(m.vertices.astype(np.float32), m.faces.astype(np.int32), target_count=goal, agg=4); m = trimesh.Trimesh(v, f, process=True)
        base = look['c']
        if not (g in ('shine', 'pupil', 'dark')): hulls.setdefault(t, []).append(m) if g != 'eye' or True else None
        V, F, N = m.vertices, m.faces, m.face_normals
        plain = r == 'face'; tone = np.where(N[:, 1] < -.45, 0, np.where(N[:, 1] > .72, 2, 1)); ids = [swatch(shade(base, k), plain) for k in ((.80, 1, 1.0) if plain else (.74, 1, 1.09))]
        pieces.setdefault((t, r), []).append((V[F], N, np.array(ids)[tone], look['glow'], base))
    # Outline: every part again, a little fatter and inside out, so only the rim shows.
    thick = .036 * (big / 5) ** .8
    for t, ms in hulls.items():
        tri = []
        for m in ms:
            w = trimesh.Trimesh(m.vertices, m.faces, process=True); w.merge_vertices(); tri.append((w.vertices + w.vertex_normals * thick)[w.faces[:, ::-1]])
        tri = np.concatenate(tri); pieces[(t, 'ink')] = [(tri, None, None, True, (.03, .025, .05))]
    img = sheet(colors); rows = img.height // CELL; scene, bounds, tris = trimesh.Scene(), {}, 0
    for (t, r), chunks in pieces.items():
        T = np.concatenate([c[0] for c in chunks]); name = f"{t or 'M'}_{r}"; V = T.reshape(-1, 3); F = np.arange(len(V)).reshape(-1, 3); m = trimesh.Trimesh(V, F, process=False)
        if r in ('solid', 'accent', 'face'):
            N = np.concatenate([c[1] for c in chunks]); I = np.concatenate([c[2] for c in chunks]); ax = np.abs(N).argmax(1); uv = np.empty((len(T), 3, 2))
            for a, (p, q) in enumerate(((2, 1), (0, 2), (0, 1))): k = ax == a; uv[k] = T[k][:, :, [p, q]]
            uv = uv / SPAN; step = 1 / 8; uv -= np.floor(uv.min(1, keepdims=True) / step) * step; uv = np.clip(uv, .01, .99)  # slide by whole studs so a triangle stays in its swatch
            uv = np.stack([(I[:, None] % 8 + uv[..., 0]) / 8, 1 - (I[:, None] // 8 + 1 - uv[..., 1]) / rows], -1)
            look = dict(name='palette', baseColorTexture=img, baseColorFactor=[1.0] * 4); vis = uv.reshape(-1, 2)
        else: vis, look = None, dict(name=name, baseColorFactor=[*chunks[0][4], 1.0])
        m.visual = trimesh.visual.TextureVisuals(uv=vis, material=trimesh.visual.material.PBRMaterial(roughnessFactor=.75, metallicFactor=0, **look)); _ = m.vertex_normals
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
        B.append((item['id'], '\t%s = { move = "%s", low = { %s }, high = { %s }, joints = { %s }, looks = { %s }, shapes = "%s" },' % (item['id'], item['move'], fmt(lo), fmt(hi), joints, looks, ';'.join(lines))))
        print(item['id'], tris, len(bounds), flush=True)
    merge('src/shared/ModelBounds.luau', A); merge('src/shared/Shapes.luau', B)
