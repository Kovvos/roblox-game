"""Builds the Snowglobe Egg out of studded bricks, as twelve separate shell pieces, so it can crack open and burst: PYTHONPATH=tools python3 tools/egg.py"""
import io, numpy as np, trimesh
from PIL import Image
from lowpoly import merge, fmt
from studs import stud
N = 12
r = np.random.default_rng(11); k = np.arange(N) + .5; ph = np.arccos(1 - 2 * k / N); th = np.pi * (1 + 5 ** .5) * k
seeds = np.stack([np.cos(th) * np.sin(ph), np.cos(ph), np.sin(th) * np.sin(ph)], 1) + r.normal(0, .16, (N, 3)); seeds /= np.linalg.norm(seeds, axis=1, keepdims=True)
H, ROWS, PX = 2.64, 17, 32; h = H / ROWS
C = np.array([(118, 202, 255), (80, 166, 250), (250, 253, 255), (240, 44, 66), (255, 206, 50), (34, 92, 190)], float)
s_ = stud(PX)[..., None]; img = np.concatenate([np.where(s_ > 0, c + (255 - c) * s_ * .5, c * (1 + s_)) for c in C], 1); f = io.BytesIO(); Image.fromarray(np.clip(img, 0, 255).astype(np.uint8)).save(f, 'PNG'); f.seek(0); img = Image.open(f)
def inside(x, y, z, s=1): # y from 0 to 1 up the egg
    w = .98 * s * np.sqrt(max(0, 1 - ((y - .42) / (.58 if y > .42 else .42) / (1 if s == 1 else .93)) ** 2)); return x * x + z * z <= w * w
cells = {}
for a in np.ndindex(15, ROWS, 15):
    x, y, z = (a[0] - 7) * h, (a[1] + .5) / ROWS, (a[2] - 7) * h
    if not inside(x, y, z) or inside(x, y, z, .74): continue
    u = np.array([x, (y - .46) * H * .8, z]); u /= np.linalg.norm(u); turn = int(round(np.arctan2(z, x) / np.pi * 8)) % 4; row = a[1] - (0 if turn in (0, 2) else 1 if turn == 1 else -1)
    cells[a] = (int((u @ seeds.T).argmax()), 3 if row == 7 else 2 if row in (6, 8) else 4 if (a[0] * 7 + a[2] * 3 + a[1] * 5) % 23 == 0 else 2 if a[1] >= ROWS - 3 else 0 if a[1] > 8 else 1)
scene, bounds, joints, lines = trimesh.Scene(), {}, {}, []
for s in range(N):
    T, U, M = [], [], []
    for a, (piece, col) in cells.items():
        if piece != s: continue
        lo = np.array([(a[0] - 7.5) * h, a[1] * h, (a[2] - 7.5) * h])
        for ax in range(3):
            p, q = [(2, 1), (0, 2), (0, 1)][ax]
            for g in (1, -1):
                b = list(a); b[ax] += g
                if cells.get(tuple(b), (None,))[0] == s: continue
                P = np.repeat(lo[None], 4, 0); P[:, ax] += h * (g > 0); P[[1, 2], p] += h; P[[2, 3], q] += h; n = np.zeros(3); n[ax] = g; uv = np.array([(0, 0), (1, 0), (1, 1), (0, 1)]) * .98 + .01; uv[:, 0] = (uv[:, 0] + (col if tuple(b) not in cells and a[1] >= 0 else 5)) / 6
                for tri in ((0, 1, 2), (0, 2, 3)):
                    if np.dot(np.cross(P[1] - P[0], P[2] - P[0]), n) < 0: tri = tri[::-1]
                    T.append(P[list(tri)]); U.append(uv[list(tri)]); M.append([n] * 3)
    V = np.array(T).reshape(-1, 3); tag = 'S' + chr(97 + s)
    mesh = trimesh.Trimesh(V, np.arange(len(V)).reshape(-1, 3), vertex_normals=np.array(M).reshape(-1, 3), process=False); mesh.visual = trimesh.visual.TextureVisuals(uv=np.array(U).reshape(-1, 2), material=trimesh.visual.material.PBRMaterial(name='palette', baseColorTexture=img, roughnessFactor=.6, metallicFactor=0))
    scene.add_geometry(mesh, node_name=tag + '_solid', geom_name=tag + '_solid'); lo, hi = V.min(0), V.max(0); bounds[tag + '_solid'] = [*(lo + hi) / 2, *hi - lo]; joints[tag] = (lo + hi) / 2
    c, z = (lo + hi) / 2 * [.7, 1, .7], .95; lines.append(f'{tag} body b {z} {z} {z} ' + ' '.join('%.2f' % x for x in [*c, 1, 0, 0, 0, 1, 0, 0, 0, 1]))
scene.export('assets/models/egg.glb', include_normals=True)
merge('src/shared/ModelBounds.luau', [('egg', '\tegg = { %s },' % ', '.join('%s = { %s }' % (k, fmt(v)) for k, v in bounds.items()))])
merge('src/shared/Shapes.luau', [('egg', '\tegg = { move = "floaty", coat = "sleek", low = { -1.1, 0, -1.1 }, high = { 1.1, 2.64, 1.1 }, joints = { %s }, looks = { body = { 118, 202, 255, 0 } }, shapes = "%s" },' % (', '.join('%s = { %s }' % (k, fmt(v)) for k, v in joints.items()), ';'.join(lines)))])
print('egg', sum(len(g.faces) for g in scene.geometry.values()))
