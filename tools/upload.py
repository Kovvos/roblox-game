"""Uploads new models (assets/models/*.glb) and pictures (assets/art/*.png) to Roblox and writes their ids into the game.

Needs ROBLOX_API_KEY with the Assets API (read and write). Anything already in assets/models.json or
assets/pictures.json is skipped, unless the file changed since. Without a key the game still runs, with box models and emoji icons.
"""
import glob, hashlib, json, os, time, urllib.error, urllib.request, uuid

KEY, API = os.environ.get('ROBLOX_API_KEY', ''), 'https://apis.roblox.com'

def call(method, url, body=None, kind=None):
    r = urllib.request.Request(url, data=body, method=method, headers={'x-api-key': KEY, **({'Content-Type': kind} if kind else {})})
    try:
        with urllib.request.urlopen(r, timeout=60) as f: return f.status, json.load(f)
    except urllib.error.HTTPError as e: return e.code, e.read().decode(errors='replace')[:300]

def upload(name, path, asset, mime, user):
    edge = uuid.uuid4().hex
    info = json.dumps({'assetType': asset, 'displayName': f'Box an Animal {name}'[:50], 'description': 'Game asset', 'creationContext': {'creator': {'userId': user}}})
    body = (f'--{edge}\r\nContent-Disposition: form-data; name="request"\r\n\r\n{info}\r\n--{edge}\r\nContent-Disposition: form-data; name="fileContent"; filename="{os.path.basename(path)}"\r\n'
            f'Content-Type: {mime}\r\n\r\n').encode() + open(path, 'rb').read() + f'\r\n--{edge}--\r\n'.encode()
    status, reply = call('POST', f'{API}/assets/v1/assets', body, f'multipart/form-data; boundary={edge}')
    if status != 200: return status, reply
    for _ in range(40):
        time.sleep(1.5); status, done = call('GET', f"{API}/assets/v1/{reply['path']}")
        if status == 200 and done.get('done'): return (200, int(done['response']['assetId'])) if 'response' in done else (500, str(done.get('error')))
    return 504, 'timed out'

def read(path): return json.load(open(path)) if os.path.exists(path) else {}
models, pictures, marks = read('assets/models.json'), read('assets/pictures.json'), read('assets/model_hashes.json')
mark_of = lambda p: hashlib.sha256(open(p, 'rb').read()).hexdigest()[:16]
# New models, and any that were resculpted since their last upload.
jobs = [('model', n, p) for p in sorted(glob.glob('assets/models/*.glb')) for n in [os.path.basename(p)[:-4]] if n not in models or marks.get(n, mark_of(p)) != mark_of(p)]
for p in sorted(glob.glob('assets/art/*.png')):
    name, mark = os.path.basename(p)[:-4], hashlib.sha256(open(p, 'rb').read()).hexdigest()[:16]
    if pictures.get(name, {}).get('hash') != mark: jobs.append(('picture', name, p))
sounds = read('assets/audio.json')
for p in sorted(glob.glob('assets/audio/*.ogg')):
    name = os.path.basename(p)[:-4]
    if sounds.get(name, {}).get('hash') != mark_of(p): jobs.append(('audio', name, p))
print(f'{len(jobs)} files to upload')
if jobs and KEY:
    status, me = call('POST', f'{API}/api-keys/v1/introspect', json.dumps({'apiKey': KEY}).encode(), 'application/json')
    user = str(me.get('authorizedUserId', '')) if isinstance(me, dict) else ''
    if not user: print(f'::warning::Could not read the API key owner ({status}). Nothing was uploaded.'); jobs = []
    kind = 'Image'
    for what, name, path in jobs:
        sort = {'model': ('Model', 'model/gltf-binary'), 'audio': ('Audio', 'audio/ogg')}.get(what)
        if sort: status, result = upload(name, path, *sort, user)
        else:
            status, result = upload(name, path, kind, 'image/png', user)
            if status == 400 and kind == 'Image': kind = 'Decal'; status, result = upload(name, path, kind, 'image/png', user)
        for wait in (20, 40, 60): # Roblox limits uploads per minute
            if status not in (429, 500, 502, 503): break
            time.sleep(wait); status, result = upload(name, path, *(sort or (kind, 'image/png')), user)
        if status == 200:
            print('uploaded', name, result, flush=True)
            if what == 'model': models[name] = result; marks[name] = mark_of(path)
            elif what == 'audio': sounds[name] = {'hash': mark_of(path), 'asset': result}
            else: pictures[name] = {'hash': hashlib.sha256(open(path, 'rb').read()).hexdigest()[:16], 'asset': result, 'kind': kind}
        else:
            print(f'::warning::{name}: {status} {result}', flush=True)
            if status in (401, 403): print('::warning::The API key needs the Assets API with read and write.'); break
json.dump(marks, open('assets/model_hashes.json', 'w'), indent=1, sort_keys=True); json.dump(models, open('assets/models.json', 'w'), indent=1, sort_keys=True); json.dump(pictures, open('assets/pictures.json', 'w'), indent=1, sort_keys=True)
with open('src/shared/ModelIds.luau', 'w') as f:
    f.write('-- Uploaded models by id. Filled in from assets/models.json by tools/upload.py.\nreturn {\n' + ''.join(f'\t{k} = {v},\n' for k, v in sorted(models.items())) + '}\n')
json.dump(sounds, open('assets/audio.json', 'w'), indent=1, sort_keys=True)
with open('src/shared/AudioIds.luau', 'w') as f:
    f.write('-- Uploaded audio by name, written by tools/upload.py.\nreturn {' + ''.join(f' {k} = {v["asset"]},' for k, v in sorted(sounds.items())) + ' } :: { [string]: number }\n')
link = lambda p: f"rbxassetid://{p['asset']}" if p['kind'] == 'Image' else f"rbxthumb://type=Asset&id={p['asset']}&w=420&h=420"
with open('src/shared/Art.luau', 'w') as f:
    f.write('-- Uploaded pictures by name, written by tools/upload.py. Anything missing falls back to an emoji or a plain colour.\nreturn {\n' + ''.join(f'\t{k} = "{link(v)}",\n' for k, v in sorted(pictures.items())) + '}\n')

# Materials live in the project file, because Roblox won't let scripts change them while the game runs.
if 'studmap' in pictures and 'studnormal' in pictures:
    project = json.load(open('default.project.json')); shelf = project['tree']['MaterialService']; look = shelf['Studs']['$properties']
    look['ColorMap'], look['NormalMap'] = link(pictures['studmap']), link(pictures['studnormal'])
    for coat in ('fur', 'scale', 'feather', 'stone', 'sleek'):
        if all(k in pictures for k in (f'coat_{coat}', f'coat_{coat}_n', 'coat_rough')): shelf[coat.title()]['$properties'].update(ColorMap=link(pictures[f'coat_{coat}']), NormalMap=link(pictures[f'coat_{coat}_n']), RoughnessMap=link(pictures['coat_rough']))
    json.dump(project, open('default.project.json', 'w'), indent=2)

# New accounts' pictures and every sound are private, even to their owner's own game, and naming them in a script isn't enough.
# Keeping one of each inside the place file ties them to the game when it is published.
project = json.load(open('default.project.json')); tree = project['tree']
shelf = {k: {'$className': 'ImageLabel', '$properties': {'Image': f"rbxassetid://{v['asset']}"}} for k, v in sorted(pictures.items())}
shelf |= {k: {'$className': 'Sound', '$properties': {'SoundId': f"rbxassetid://{v['asset']}"}} for k, v in sorted(sounds.items())}
tree['ReplicatedStorage']['Media'] = {'$className': 'Folder', **shelf}
if 'sky_day1' in pictures and 'sky_day_up' in pictures:
    sky = tree['Lighting']['Sky']['$properties']; sky['CelestialBodiesShown'] = False
    for side, name in {'Bk': '1', 'Lf': '2', 'Ft': '3', 'Rt': '4', 'Up': '_up', 'Dn': '_dn'}.items(): sky['Skybox' + side] = link(pictures['sky_day' + name])
json.dump(project, open('default.project.json', 'w'), indent=2)

# And ask Roblox outright. This needs the asset-permissions write scope on the key.
UNIVERSE = os.environ.get('UNIVERSE_ID', '')
if KEY and UNIVERSE:
    ids = [v['asset'] for v in pictures.values()] + [v['asset'] for v in sounds.values()] + list(models.values()); fine, problems = 0, []
    import time
    # Roblox sometimes answers 500 here, so each batch gets several tries, then goes one by one.
    def ask(some, tries=5):
        body = {'subjectType': 'Universe', 'subjectId': UNIVERSE, 'action': 'Use', 'requests': [{'assetId': a} for a in some]}
        for n in range(tries):
            status, reply = call('PATCH', f'{API}/asset-permissions-api/v1/assets/permissions', json.dumps(body).encode(), 'application/json')
            if status == 200 and isinstance(reply, dict): return len(reply.get('successAssetIds') or []), reply.get('errors') or []
            if status not in (429, 500, 502, 503, 504): break
            time.sleep(2 ** n)
        return None, {'status': status, 'reply': reply}
    for i in range(0, len(ids), 50):
        some = ids[i:i + 50]; ok, bad = ask(some)
        if ok is None and bad['status'] in (401, 403): problems.append(bad); break
        if ok is None:
            for a in some:
                one, why = ask([a], 2)
                if one: fine += one
                else: problems.append({'asset': a, 'why': why})
        else: fine += ok; problems += bad
    print(f'permission for the game: {fine} of {len(ids)} granted')
    if problems: print(f'::warning::Asset permission: {json.dumps(problems)[:600]}')
