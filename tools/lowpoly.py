"""Melts the sculpts in build/sculpts.json into low-poly animals with painted coats and carved shading.

Writes assets/models/ID.glb, src/shared/ModelBounds.luau (where each piece sits) and src/shared/Shapes.luau
(the same sculpt as plain rounded parts, used until the meshes are uploaded).
Usage: lune run tools/export.luau all && python3 tools/lowpoly.py [id ...]
Pieces per moving part: solid (main colour), accent, face (never recoloured), any glowing colour.
"""
import colorsys, io, json, os, re, sys
import numpy as np, trimesh, fast_simplification
from skimage import measure
from PIL import Image, ImageDraw
from voxelize import sdf, reach
from coats import pattern, DEPTH

FACE = {'eye', 'pupil', 'shine', 'dark', 'nose', 'tooth', 'cheek', 'iris', 'lid', 'tongue', 'whisker'}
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

def smooth(m):
    """Soft normals, so the animals look rounded instead of crumpled. Averaged twice to hide the triangles."""
    n = np.array(m.vertex_normals); e = m.edges_unique
    for _ in range(2):
        a = n.copy(); np.add.at(a, e[:, 0], n[e[:, 1]] * .5); np.add.at(a, e[:, 1], n[e[:, 0]] * .5); n = a / np.maximum(np.linalg.norm(a, axis=1, keepdims=True), 1e-9)
    return n

def chisel(m, plain):
    """Flat facets, like cut blocks. Eyes stay smooth."""
    s, k = smooth(m)[m.faces], 0 if plain else .94; n = s * (1 - k) + m.face_normals[:, None] * k; return n / np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-9)

def shade(c, k): return tuple(int(np.clip(x * 255 * k + (10 if k < 1 else 0) * (i == 2), 0, 255)) for i, x in enumerate(c))

def sheet(colors, coat):
    """One square per colour, with the animal's coat drawn into it twice across, so it tiles every 2 units."""
    h = np.tile(pattern(coat, CELL // 2), (2, 2)); out = np.zeros((CELL * max(1, -(-len(colors) // 8)), CELL * 8, 3))
    for i, (c, plain) in enumerate(colors):
        x0, y0 = i % 8 * CELL, i // 8 * CELL; k = np.ones_like(h) if plain else 1 + DEPTH[coat] * (h - .58) * .35
        out[y0:y0 + CELL, x0:x0 + CELL] = np.array(c) * k[..., None] + (0 if plain else 9) * (k[..., None] - 1)
    f = io.BytesIO(); Image.fromarray(np.clip(out, 0, 255).astype(np.uint8)).save(f, 'JPEG', quality=88, subsampling=0); f.seek(0); return Image.open(f)  # a tenth of the size of a PNG

def vivid(c):
    """Pushes a colour toward pure and bright. Near-greys stay as they are."""
    h, s, v = colorsys.rgb_to_hsv(*c); return colorsys.hsv_to_rgb(h, min(1, s * 1.22) if s > .12 else s, min(1, v * 1.1 + .05))

TONES = (.62, .8, 1, 1.13, 1.26)
def tones(m, lo, hi):
    """Dark underneath, bright on top, in clear steps, so the shape reads from across the map."""
    y = (m.triangles_center[:, 1] - lo) / max(hi - lo, 1e-6); r = np.random.default_rng(len(m.faces)).normal(0, .2, len(m.faces))
    return np.clip(np.round(2 + m.face_normals[:, 1] * 1.25 + (y - .5) * 1.3 + r), 0, 4).astype(int)

def build(item):
    allr = [reach(s) for s in item['shapes']]; low, high = min(r[0][1] for r in allr), max(r[1][1] for r in allr); big = (np.max([r[1] for r in allr], 0) - np.min([r[0] for r in allr], 0)).max(); boss = item['kind'] == 'boss'
    parts = {}
    for s in item['shapes']: parts.setdefault((s['t'], s['g']), []).append(s)
    colors, pieces = [], {}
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
            m.merge_vertices(); goal = int(np.clip(m.area * (13 if g == 'body' else 17) * (6 / big) ** 1.2, 60, 1100 if boss else 620))
            if len(m.faces) > goal: v, f = fast_simplification.simplify(m.vertices.astype(np.float32), m.faces.astype(np.int32), target_count=goal, agg=4); m = trimesh.Trimesh(v, f, process=True)
        base = look['c'] if r == 'face' else vivid(look['c'])
        V, F, N = m.vertices, m.faces, m.face_normals
        plain = r == 'face'; tone = np.zeros(len(F), int) if plain or look['glow'] else tones(m, low, high); ids = [swatch(shade(base, k), plain) for k in ((1,) if plain else TONES)]
        pieces.setdefault((t, r), []).append((V[F], N, np.array(ids)[tone], look['glow'], base, chisel(m, plain)))
    img = sheet(colors, item.get('coat') or 'fur'); rows = img.height // CELL; scene, bounds, tris = trimesh.Scene(), {}, 0
    for (t, r), chunks in pieces.items():
        T = np.concatenate([c[0] for c in chunks]); name = f"{t or 'M'}_{r}"; V = T.reshape(-1, 3); F = np.arange(len(V)).reshape(-1, 3); m = trimesh.Trimesh(V, F, vertex_normals=np.concatenate([c[5] for c in chunks]).reshape(-1, 3), process=False)
        if r in ('solid', 'accent', 'face'):
            N = np.concatenate([c[1] for c in chunks]); I = np.concatenate([c[2] for c in chunks]); ax = np.abs(N).argmax(1); uv = np.empty((len(T), 3, 2))
            for a, (p, q) in enumerate(((2, 1), (0, 2), (0, 1))): k = ax == a; uv[k] = T[k][:, :, [p, q]]
            uv = uv / SPAN; step = 1 / 2; uv -= np.floor(uv.min(1, keepdims=True) / step) * step; uv = np.clip(uv, .01, .99)  # slide by whole pattern repeats so a triangle stays in its swatch
            uv = np.stack([(I[:, None] % 8 + uv[..., 0]) / 8, 1 - (I[:, None] // 8 + 1 - uv[..., 1]) / rows], -1)
            look = dict(name='palette', baseColorTexture=img, baseColorFactor=[1.0] * 4); vis = uv.reshape(-1, 2)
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
