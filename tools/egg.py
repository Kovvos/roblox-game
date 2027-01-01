"""Builds the Snowglobe Egg as twelve separate shell pieces, so it can crack open and burst: PYTHONPATH=tools python3 tools/egg.py"""
import io, numpy as np, trimesh
from PIL import Image
from lowpoly import merge, fmt
N, HIGH = 12, 1.5
r = np.random.default_rng(11); k = np.arange(N) + .5; ph = np.arccos(1 - 2 * k / N); th = np.pi * (1 + 5 ** .5) * k
seeds = np.stack([np.cos(th) * np.sin(ph), np.cos(ph), np.sin(th) * np.sin(ph)], 1) + r.normal(0, .16, (N, 3)); seeds /= np.linalg.norm(seeds, axis=1, keepdims=True)
ball = trimesh.creation.icosphere(4, 1.0); U = ball.vertices; F = ball.faces; mid = ball.triangles_center / np.linalg.norm(ball.triangles_center, axis=1, keepdims=True)
egg = lambda u, s=1: np.stack([u[:, 0] * (1 - .20 * u[:, 1]), u[:, 1] * 1.32, u[:, 2] * (1 - .20 * u[:, 1])], 1) * s + [0, 1.32, 0]
near = (mid @ seeds.T + r.normal(0, .012, (len(F), N))).argmax(1)
wave = np.abs(((np.arctan2(mid[:, 2], mid[:, 0]) / np.pi * 5) % 1) - .5) * 2  # a zigzag ribbon round the middle
stars = (lambda q: (mid @ (q / np.linalg.norm(q, axis=1, keepdims=True)).T).max(1))(np.array([[np.cos(a) * 1, y, np.sin(a)] for a, y in zip(np.arange(9) * 2.4, np.tile([.95, -.75, .55], 3))]))
band = mid[:, 1] - (wave - .5) * .26
C = np.array([(118, 202, 255), (88, 176, 250), (250, 253, 255), (236, 52, 72), (255, 206, 66), (34, 92, 190)])
pick = np.where(np.abs(band) < .10, 3, np.where(np.abs(band) < .19, 2, np.where(stars > .982, 4, np.where(mid[:, 1] > .72 + .1 * (wave - .5), 2, np.where(mid[:, 1] > 0, 0, 1)))))
img = np.zeros((32, 32 * 6, 3), np.uint8); img[:] = np.repeat(C, 32, 0)[None]; f = io.BytesIO(); Image.fromarray(img).save(f, 'PNG'); f.seek(0); img = Image.open(f)
scene, bounds, joints, lines = trimesh.Scene(), {}, {}, []
for s in range(N):
    face = F[near == s]; col = pick[near == s]; out, inn = egg(U), egg(U, .93) + [0, .0924, 0]; T = [out[face], inn[face[:, ::-1]]]; K = [col, np.full(len(face), 5)]
    e = np.concatenate([face[:, [0, 1]], face[:, [1, 2]], face[:, [2, 0]]]); have = {tuple(x) for x in e}; rim = np.array([x for x in e if (x[1], x[0]) not in have])
    T += [np.stack([out[rim[:, 1]], out[rim[:, 0]], inn[rim[:, 0]]], 1), np.stack([out[rim[:, 1]], inn[rim[:, 0]], inn[rim[:, 1]]], 1)]; K += [np.full(len(rim), 2)] * 2
    T = np.concatenate(T); K = np.concatenate(K); tag = 'S' + chr(97 + s); V = T.reshape(-1, 3); uv = np.repeat(np.stack([(K + .5) / 6, np.full(len(K), .5)], 1), 3, 0)
    n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9); n = np.repeat(n, 3, 0); m = len(face) * 3; soft = V[:m] - [0, 1.32, 0]; n[:m] = soft / np.linalg.norm(soft, axis=1, keepdims=True)
    mesh = trimesh.Trimesh(V, np.arange(len(V)).reshape(-1, 3), vertex_normals=n, process=False); mesh.visual = trimesh.visual.TextureVisuals(uv=uv, material=trimesh.visual.material.PBRMaterial(name='palette', baseColorTexture=img, roughnessFactor=.6, metallicFactor=0))
    scene.add_geometry(mesh, node_name=tag + '_solid', geom_name=tag + '_solid'); lo, hi = V.min(0), V.max(0); bounds[tag + '_solid'] = [*(lo + hi) / 2, *hi - lo]; joints[tag] = (lo + hi) / 2
    c, z = egg(seeds[s:s + 1], .62)[0] + [0, .5, 0], .95; lines.append(f'{tag} body b {z} {z} {z} ' + ' '.join('%.2f' % x for x in [*c, 1, 0, 0, 0, 1, 0, 0, 0, 1]))
scene.export('assets/models/egg.glb', include_normals=True)
merge('src/shared/ModelBounds.luau', [('egg', '\tegg = { %s },' % ', '.join('%s = { %s }' % (k, fmt(v)) for k, v in bounds.items()))])
merge('src/shared/Shapes.luau', [('egg', '\tegg = { move = "floaty", coat = "sleek", low = { -1.1, 0, -1.1 }, high = { 1.1, 2.64, 1.1 }, joints = { %s }, looks = { body = { 118, 202, 255, 0 } }, shapes = "%s" },' % (', '.join('%s = { %s }' % (k, fmt(v)) for k, v in joints.items()), ';'.join(lines)))])
print('egg', sum(len(g.faces) for g in scene.geometry.values()))
