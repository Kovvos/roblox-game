"""Turns the soft sculpts in build/sculpts.json into detailed pixel models.

Writes, for every model:
  assets/models/ID.glb            fine voxels with studs, for uploading
  src/shared/Voxels.luau          the same model as a short list of boxes, used until meshes are uploaded
  src/shared/ModelBounds.luau     where each mesh piece belongs
Usage: python3 tools/voxelize.py [id ...]    (naming ids only rewrites those .glb files)
"""
import json, os, re, sys
import numpy as np
from scipy import ndimage
import trimesh
from PIL import Image

FINE = {'pupil': 9, 'shine': 10, 'eye': 8, 'dark': 7, 'nose': 7, 'tooth': 6, 'glow': 6, 'gold': 5, 'spot': 4, 'cheek': 4, 'inner': 4, 'plate': 4,
        'window': 6, 'door': 6, 'berry': 5, 'dot': 5, 'rib': 4, 'ember': 5, 'hot': 5, 'lava': 4, 'under': 3, 'horn': 4, 'water': 4}
FIRE = [(255, 240, 130), (255, 184, 44), (255, 112, 26), (222, 46, 22)]
ICE = [(246, 254, 255), (178, 236, 255), (112, 196, 255), (84, 144, 240)]
STAR = [(255, 252, 224), (255, 158, 232), (162, 116, 255), (112, 226, 255)]
LEAF = [(255, 246, 170), (255, 170, 204), (150, 232, 112), (92, 196, 96)]
BOLT = [(255, 255, 214), (255, 238, 96), (255, 206, 48), (150, 146, 255)]
SAND = [(255, 246, 206), (255, 214, 120), (240, 160, 76), (120, 226, 214)]
CANDY = [(255, 255, 255), (255, 150, 180), (255, 90, 120), (120, 236, 160)]
AURA = {'z1r6': BOLT, 'z1r7': ICE, 'z1r8': LEAF, 'z2r6': FIRE, 'z2r7': SAND, 'z2r8': SAND, 'z3r6': ICE, 'z3r7': ICE, 'z3r8': ICE, 'z4r5': FIRE, 'z4r6': FIRE,
        'z4r7': FIRE, 'z4r8': FIRE, 'z5r5': STAR, 'z5r6': STAR, 'z5r7': STAR, 'z5r8': STAR, 'boss3': ICE, 'boss4': FIRE, 'boss5': STAR, 'boss2': SAND,
        'z6r7': CANDY, 'z6r8': STAR, 'z7r5': FIRE, 'z7r6': ICE}
STRIPES = {'z1r4', 'z1r6', 'z2r1', 'z2r5', 'z2r6', 'z3r6', 'z3r7', 'z3r8', 'z4r2', 'z4r3', 'z4r5', 'z4r8', 'z5r2', 'z5r6', 'z5r7', 'z5r8', 'z1r8', 'boss1', 'boss2', 'boss3', 'boss4', 'boss5', 'z6r2', 'z6r6', 'z6r8', 'z7r6'}
BIG = {'isle': 40, 'mesa': 34, 'arch': 34, 'spire': 38, 'volcano': 46, 'bigtree': 48, 'balloon': 32, 'ribs': 34, 'cloud': 22}

def sdf(s, P):
    m = np.array(s['m']); R = m[3:].reshape(3, 3); q = (P - m[:3]) @ R; z = np.array(s['s'])
    if s['k'] == 'ball':
        r = z / 2; a = np.linalg.norm(q / r, axis=-1); b = np.linalg.norm(q / (r * r), axis=-1)
        return np.where(b > 1e-9, a * (a - 1) / np.maximum(b, 1e-9), -r.min())
    if s['k'] == 'box':
        e = np.abs(q) - z / 2; return np.linalg.norm(np.maximum(e, 0), axis=-1) + np.minimum(e.max(-1), 0)
    if s['k'] == 'disc':
        a, b = np.abs(q[..., 0]) - z[0] / 2, np.hypot(q[..., 1], q[..., 2]) - z[1] / 2
        return np.hypot(np.maximum(a, 0), np.maximum(b, 0)) + np.minimum(np.maximum(a, b), 0)
    t = -q[..., 2]; rho = np.hypot(q[..., 0], q[..., 1]); u = np.clip(t / z[2], 0, 1); r = z[0] + (z[1] - z[0]) * u
    if s['k'] == 'taper': return np.maximum(rho - r, np.maximum(-t, t - z[2]))
    return np.hypot(rho, t - u * z[2]) - r

def reach(s):
    m = np.array(s['m']); R = m[3:].reshape(3, 3); c = m[:3]; z = np.array(s['s'])
    if s['k'] in ('cone', 'taper'):
        e = c - R[:, 2] * z[2]; r = max(z[0], z[1]); return np.minimum(c, e) - r, np.maximum(c, e) + r
    e = np.abs(R) @ (z / 2); return c - e, c + e

def thin(s):
    z = s['s']; return min(z) / 2 if s['k'] in ('ball', 'box', 'disc') else (z[0] + z[1]) / 2

def noise(shape, seed, soft):
    n = ndimage.gaussian_filter(np.random.default_rng(seed).random(shape), soft, mode='wrap'); r = n.argsort(axis=None).argsort().reshape(shape)
    return r / r.size

def voxels(item, N, fine):
    """Returns origin, voxel size, and grids of colour index and moving-part index."""
    lo = np.min([reach(s)[0] for s in item['shapes']], 0); hi = np.max([reach(s)[1] for s in item['shapes']], 0)
    h = (hi - lo).max() / N; pad = 5 if item['id'] in AURA else 1
    half = int(np.ceil(max(-lo[0], hi[0]) / h)) + pad  # the grid is symmetric in x, so faces come out even
    ny, z0, z1 = int(np.ceil((hi[1] - lo[1]) / h)) + pad + 6, int(np.floor(lo[2] / h)) - pad, int(np.ceil(hi[2] / h)) + pad
    org = np.array([-half * h, lo[1] if item['kind'] != 'egg' else lo[1], z0 * h]); dims = (2 * half, ny, z1 - z0)
    best = np.full(dims, 1e9); group = np.full(dims, -1, int); rank = np.zeros(dims, int); tag = np.zeros(dims, int)
    groups = list(item['looks']); tags = list(dict.fromkeys([''] + [s['t'] for s in item['shapes']]))
    for s in item['shapes']:
        if item['kind'] in ('animal', 'boss') and (s['g'] in ('eye', 'pupil', 'shine') or (s['g'] == 'dark' and s['k'] == 'cone')): continue  # drawn by hand below
        a, b = reach(s); i0 = np.clip(np.floor((a - org) / h).astype(int) - 1, 0, dims); i1 = np.clip(np.ceil((b - org) / h).astype(int) + 1, 0, dims)
        if (i1 <= i0).any(): continue
        sl = tuple(slice(p, q) for p, q in zip(i0, i1)); ax = [org[k] + (np.arange(i0[k], i1[k]) + .5) * h for k in range(3)]
        d = sdf(s, np.stack(np.meshgrid(*ax, indexing='ij'), -1)); p = FINE.get(s['g'], 0)
        if item['kind'] == 'egg': p = 0 if s['g'] == 'Shell' else 5
        inside = d < max(0, .56 * h - thin(s)) + (.12 * h if p else 0)
        win = inside & ((p > rank[sl]) | ((p == rank[sl]) & (d < best[sl])))
        best[sl] = np.where(win, d, best[sl]); group[sl] = np.where(win, groups.index(s['g']), group[sl])
        rank[sl] = np.where(win, p, rank[sl]); tag[sl] = np.where(win, tags.index(s['t']), tag[sl])
    # Eyes are painted flat onto the face: white, a big pupil toward the nose, and one bright pixel.
    for s in [s for s in item['shapes'] if s['g'] == 'eye' and item['kind'] in ('animal', 'boss')]:
        c = np.array(s['m'][:3]); big = max(s['s'][:2]); w = max(2, round(s['s'][0] / h * .95)); t = max(2, round(s['s'][1] / h))
        brows = [o for o in item['shapes'] if o['k'] == 'cone' and o['g'] == 'body' and np.linalg.norm(np.array(o['m'][:3]) - c) < big]
        mates = [o['m'][0] for o in item['shapes'] if o['g'] == 'eye' and o is not s and abs(o['m'][1] - c[1]) < .01]; mid = min(mates, key=lambda m: abs(m - c[0])) if mates else 0
        gx, gy, gz = (c - org) / h; x0 = int(round(gx - w / 2)); y0 = int(round(gy - t / 2)); start = max(0, int(gz - big / h * 1.3)); wide = max(1, round(w * .6))
        for i in range(w):
            for j in range(t):
                x, y = x0 + i, y0 + j; hit = np.nonzero(group[x, y, start:] >= 0)[0]
                if not len(hit): continue
                inner = i if mid < c[0] else w - 1 - i  # 0 touches the nose side
                look = 'pupil' if inner < wide and j < t - (t > 3) else 'eye'
                if t > 3 and j == t - 2 and inner == wide - 1: look = 'eye'
                if brows and j == t - 1: look = 'dark'
                group[x, y, start + hit[0]] = groups.index(look)
    return org, h, group, tag, groups, tags

def shift(a, axis, by, fill):
    b = np.full_like(a, fill); s = [slice(None)] * 3; t = [slice(None)] * 3
    s[axis], t[axis] = (slice(by, None), slice(None, -by)) if by > 0 else (slice(None, by), slice(-by, None)); b[tuple(s)] = a[tuple(t)]; return b

def paint(item, org, h, group, tag, groups, tags, fine):
    """Pixel shading: light tops, dark undersides, soft patches, stripes, armour and auras."""
    seed = sum(map(ord, item['id'])) * 7; dims = group.shape; solid = group >= 0
    top = solid & ~shift(solid, 1, -1, False); Y = np.linspace(0, 1, dims[1])[None, :, None]
    patch = noise(dims, seed, 1.3 if fine else .8); val = .55 * patch + .3 * Y + .28 * top
    palette, keys, color = {}, [], np.full(dims, -1, int)
    def use(key, rgb, glow):
        if key not in palette: palette[key] = (tuple(int(np.clip(round(x), 0, 255)) for x in rgb), bool(glow)); keys.append(key)
        return keys.index(key)
    rare = int(item['id'][3]) if re.match(r'z\dr\d$', item['id']) else 6 if item['kind'] == 'boss' else 0
    zz = np.arange(dims[2])[None, None, :]; xx = np.arange(dims[0])[:, None, None] - dims[0] / 2 + .5; wide = max(2, round(.42 / h))
    for gi, g in enumerate(groups):
        look = dict(item['looks'][g], glow=item['looks'][g]['glow'] and not g.startswith('wing')); c = np.array(look['c']) * 255; m = group == gi
        if not m.any(): continue
        name = re.sub(r'\W', '', g)
        if FINE.get(g, 0) >= 7 or g == 'tooth': color[m] = use(name, c, look['glow']); continue
        color[m] = use(name, c, look['glow'])
        color[m & (val < (.3 if fine else .24))] = use(name + 'D', c * .8 + np.array([4, 0, 10]) if not look['glow'] else c * .86, look['glow'])
        color[m & (val > (.72 if fine else .8))] = use(name + 'L', c + (255 - c) * .24, look['glow'])
        if g == 'body' and item['kind'] in ('animal', 'boss') and fine:
            deep = m & (patch > .955); color[deep] = use(name + 'P', c * .62, False)
            if item['id'] in STRIPES:
                wave = ((zz + (np.abs(xx) * .6).astype(int)) // wide) % 4 == 0
                color[m & wave & (Y > .3) & (patch > .22) & (tag == 0)] = use(name + 'S', c * .58, False)
    if rare >= 5 and fine is not None:  # armour bands on the legs
        for t in ('FL', 'FR', 'BL', 'BR'):
            if t not in tags or 'body' not in groups: continue
            joint = item['joints'][t]; y = (np.arange(dims[1]) + .5) * h + org[1]; band = (y > joint[1] * .36) & (y < joint[1] * .36 + max(.24, 1.05 * h))
            color[(tag == tags.index(t)) & (group == groups.index('body')) & band[None, :, None]] = use('armor', (255, 206, 72), False)
    if item['id'] in AURA:
        flame = AURA[item['id']]; rng = np.random.default_rng(seed); ids = [use('aura%d' % i, c, True) for i, c in enumerate(flame)]
        if 'A' not in tags: tags.append('A')
        H = np.where(solid.any((0, 2)))[0].max() + 1; base = solid[:, :max(2, H // 3)].any(1); near = ndimage.distance_transform_edt(~base)
        cx, cz = np.array(np.nonzero(base)).mean(1); X, Z = np.meshgrid(np.arange(dims[0]), np.arange(dims[2]), indexing='ij'); ang = np.arctan2(X - cx, Z - cz)
        zfront = np.nonzero(base.any(0))[0].min(); power = {5: .22, 6: .34, 7: .4, 8: .48}.get(rare, .4) if item['kind'] != 'boss' else .42
        tongue = np.abs(np.sin(ang * 5.5 + seed % 6)) ** 5 * .95 + np.abs(np.sin(ang * 11 + 1)) ** 7 * .5 + (rng.random(X.shape) - .5) * .4
        ring = (near >= 1.5) & (near < (4 if fine else 2.4)) & (rng.random(X.shape) > .2) & (Z > zfront + .22 * dims[2])
        tall = (tongue * power * H * (1.3 - near / 6)).astype(int); tall[~ring | (tall < 1)] = 0
        for x, z in zip(*np.nonzero(tall)):
            for y in range(min(tall[x, z], dims[1])):
                if not solid[x, y, z]:
                    f = y / max(1, tall[x, z]); color[x, y, z] = ids[min(3, int(f * 3.1 + rng.random() * .9))]; tag[x, y, z] = tags.index('A')
        # Sparks licking off the back, wings and tail.
        spots = np.argwhere(top & np.isin(group, [i for i, g in enumerate(groups) if g in ('body', 'accent', 'wing', 'wing2', 'mane', 'horn', 'tuft')]) & (noise(dims, seed + 1, .9) > (.8 if fine else .9)))
        for x, y, z in spots:
            for k in range(1, 1 + rng.integers(1, 4 if fine else 2)):
                if y + k < dims[1] and color[x, y + k, z] < 0: color[x, y + k, z] = ids[min(3, k - 1 + rng.integers(0, 2))]; tag[x, y + k, z] = tag[x, y, z]
    return color, keys, palette

def exposed(color, tag, axis, by):
    full = color >= 0; n = shift(color, axis, -by, -1) >= 0; same = shift(tag, axis, -by, -1) == tag
    return full & ~(n & same)

def boxes(color, tag, count):
    out = []
    shell = np.zeros(color.shape, bool)
    for ax in range(3):
        for by in (1, -1): shell |= exposed(color, tag, ax, by)
    left = shell.copy(); filled = color >= 0
    order = np.argwhere(shell)
    for x, y, z in order:
        if not left[x, y, z]: continue
        c, t = color[x, y, z], tag[x, y, z]; ok = filled & (tag == t) & ((color == c) | ~shell); a, b = [x, y, z], [x + 1, y + 1, z + 1]
        grew = True
        while grew:
            grew = False
            for ax in (0, 2, 1):
                if b[ax] < color.shape[ax]:
                    s = [slice(p, q) for p, q in zip(a, b)]; s[ax] = slice(b[ax], b[ax] + 1)
                    if ok[tuple(s)].all(): b[ax] += 1; grew = True
        left[a[0]:b[0], a[1]:b[1], a[2]:b[2]] = False; out.append((t, c, *a, *[q - p for p, q in zip(a, b)]))
        if len(out) > count: return None
    return out

def mesh(item, org, h, color, tag, keys, palette, tags, studs=True):
    quads = {}
    def add(key, corners, n):
        quads.setdefault(key, []).append((corners, n))
    for ax in range(3):
        u, v = [(1, 2), (2, 0), (0, 1)][ax]
        for by in (1, -1):
            face = exposed(color, tag, ax, by)
            for d in np.nonzero(face.any((u, v) if u < v else (v, u)))[0]:
                f = np.moveaxis(face, (ax, u, v), (0, 1, 2))[d]; C = np.moveaxis(color, (ax, u, v), (0, 1, 2))[d]; T = np.moveaxis(tag, (ax, u, v), (0, 1, 2))[d]
                left = f.copy()
                for i, j in np.argwhere(f):
                    if not left[i, j]: continue
                    same = left & (C == C[i, j]) & (T == T[i, j]); j1 = j + 1
                    while j1 < f.shape[1] and same[i, j1]: j1 += 1
                    i1 = i + 1
                    while i1 < f.shape[0] and same[i1, j:j1].all(): i1 += 1
                    left[i:i1, j:j1] = False; p = np.zeros((4, 3)); p[:, ax] = d + (by > 0); p[:, u] = [i, i1, i1, i]; p[:, v] = [j, j, j1, j1]
                    add((T[i, j], C[i, j]), p if by > 0 else p[::-1], None)
    if studs:
        up = exposed(color, tag, 1, 1) & ~np.isin(color, [i for i, k in enumerate(keys) if k.startswith(('aura', 'eye', 'pupil', 'shine', 'dark', 'tooth'))])
        spots = np.argwhere(up)
        if len(spots) > 420: spots = spots[(spots[:, 0] + spots[:, 2]) % 2 == 0]
        for x, y, z in spots[:520]:
            a, b, t = .24, .76, .2; q = np.array([[a, 0, a], [b, 0, a], [b, 0, b], [a, 0, b]]) + [x, y + 1, z]; w = q + [0, t, 0]; key = (tag[x, y, z], color[x, y, z])
            add(key, w[::-1], None)
            for k in range(4): n = (k + 1) % 4; add(key, np.array([q[k], w[k], w[n], q[n]]), None)
    scene, bounds, tris = trimesh.Scene(), {}, 0
    # Everything solid on one moving part shares a mesh, coloured from a palette picture. Glowing colours stay separate.
    sheet = np.zeros((128, 128, 3), np.uint8)
    for i, k in enumerate(keys): sheet[i // 8 * 16:i // 8 * 16 + 16, i % 8 * 16:i % 8 * 16 + 16] = palette[k][0]
    swatches = Image.fromarray(sheet); merged = {}
    for (t, c), qs in quads.items():
        glowing = palette[keys[c]][1] and not (keys[c].startswith('aura') and tags[t] not in ('', 'A'))
        merged.setdefault((t, keys[c] if glowing else 'solid'), []).extend((q, c) for q, _ in qs)
    for (t, part), qs in merged.items():
        V = np.concatenate([q for q, _ in qs]) * h + org; F = np.concatenate([[[i, i + 1, i + 2], [i, i + 2, i + 3]] for i in range(0, len(V), 4)])
        name = f"{tags[t] or 'M'}_{part}"; m = trimesh.Trimesh(V, F, process=False)
        if part == 'solid':
            UV = np.concatenate([np.repeat([[(c % 8 + .5) / 8, 1 - (c // 8 + .5) / 8]], len(q), 0) for q, c in qs])
            look = dict(baseColorTexture=swatches, baseColorFactor=[1.0] * 4)
        else: UV, look = None, dict(baseColorFactor=[x / 255 for x in palette[part][0]] + [1.0])
        m.visual = trimesh.visual.TextureVisuals(uv=UV, material=trimesh.visual.material.PBRMaterial(name=name if UV is None else 'palette', roughnessFactor=.8, metallicFactor=0, **look))
        _ = m.vertex_normals; scene.add_geometry(m, node_name=name, geom_name=name); bounds[name] = [*((V.min(0) + V.max(0)) / 2), *(V.max(0) - V.min(0))]; tris += len(F)
    return scene, bounds, tris

def fmt(v): return ', '.join(('%.3f' % x).rstrip('0').rstrip('.') for x in v)

if __name__ == '__main__':
    only = set(sys.argv[1:]); os.makedirs('assets/models', exist_ok=True); looks, bounds, report = [], [], []
    for item in json.load(open('build/sculpts.json')):
        if only and item['id'] not in only: continue
        kind = item['kind']; N = {'animal': 38, 'boss': 50, 'egg': 24}.get(kind) or BIG.get(item['id'], 22)
        org, h, group, tag, groups, tags = voxels(item, N, True); color, keys, palette = paint(item, org, h, group, tag, groups, tags, True)
        scene, bound, tris = mesh(item, org, h, color, tag, keys, palette, tags, kind != 'egg' and item['id'] != 'cloud')
        scene.export(f"assets/models/{item['id']}.glb", include_normals=True)
        budget = {'animal': 130, 'boss': 330, 'egg': 30}.get(kind) or (40 if item['id'] == 'cloud' else 150 if item['id'] in BIG else 26)
        if item['id'] in AURA and kind == 'animal': budget = 180
        for budget, n in [(b, n) for b in (budget, budget * 1.4, budget * 2, budget * 4) for n in range(N, 7, -1)]:
            o2, h2, g2, t2, gs2, ts2 = voxels(item, n, False); c2, k2, p2 = paint(item, o2, h2, g2, t2, gs2, ts2, False); found = boxes(c2, t2, budget)
            if found: break
        allp = dict(palette); allp.update({k: v for k, v in p2.items() if k not in allp})
        rows = {}
        for t, c, *b in found: rows.setdefault(f"{ts2[t] or 'M'}_{k2[c]}", []).append(' '.join(map(str, b)))
        joints = ', '.join('%s = { %s }' % (k, fmt(v)) for k, v in item['joints'].items() if k != '_')
        looks.append('\t%s = {\n\t\torigin = { %s }, unit = %.4f, joints = { %s },\n\t\tlooks = { %s },\n\t\tboxes = { %s },\n\t},' % (item['id'], fmt(o2), h2, joints,
            ', '.join('%s = { %d, %d, %d, %d }' % (k, *rgb, glow) for k, (rgb, glow) in allp.items()), ', '.join('%s = "%s"' % (k, ' '.join(v)) for k, v in rows.items())))
        bounds.append('\t%s = { %s },' % (item['id'], ', '.join('%s = { %s }' % (k, fmt(v)) for k, v in bound.items())))
        print(item['id'], item['name'], f'{tris} triangles, {len(bound)} pieces; {len(found)} boxes at {n} voxels', flush=True)
    # Models already in the game stay as they are. Rows with the same id are replaced.
    for path, rows in (('src/shared/Voxels.luau', looks), ('src/shared/ModelBounds.luau', bounds)):
        text = open(path).read()
        for row in rows:
            name = row.split(' =')[0].strip(); old = re.search(r'^\t%s = \{.*?^\t\},\n' % name if 'Voxels' in path else r'^\t%s = \{.*?\},\n' % name, text, re.S | re.M)
            text = text.replace(old.group(0), row + '\n') if old else text.rstrip()[:-1] + row + '\n}\n'
        open(path, 'w').write(text)
