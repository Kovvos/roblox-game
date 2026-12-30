"""Uploads assets/models/*.glb to Roblox and records the ids. Skips models that haven't changed.

Needs ROBLOX_API_KEY with the Assets API (read and write). Without it, the game uses its box models.
"""
import hashlib, json, os, sys, time, urllib.error, urllib.request, uuid

KEY, LEDGER = os.environ.get('ROBLOX_API_KEY', ''), 'assets/uploaded.json'
API = 'https://apis.roblox.com'

def call(method, url, body=None, kind=None):
    r = urllib.request.Request(url, data=body, method=method, headers={'x-api-key': KEY, **({'Content-Type': kind} if kind else {})})
    try:
        with urllib.request.urlopen(r, timeout=60) as f: return f.status, json.load(f)
    except urllib.error.HTTPError as e: return e.code, e.read().decode(errors='replace')[:300]

def upload(name, data, user):
    edge = uuid.uuid4().hex
    info = json.dumps({'assetType': 'Model', 'displayName': f'Dig for an Egg {name}'[:50], 'description': 'Game model', 'creationContext': {'creator': {'userId': user}}})
    body = (f'--{edge}\r\nContent-Disposition: form-data; name="request"\r\n\r\n{info}\r\n--{edge}\r\nContent-Disposition: form-data; name="fileContent"; filename="{name}.glb"\r\n'
            f'Content-Type: model/gltf-binary\r\n\r\n').encode() + data + f'\r\n--{edge}--\r\n'.encode()
    status, reply = call('POST', f'{API}/assets/v1/assets', body, f'multipart/form-data; boundary={edge}')
    if status != 200: return status, reply
    for _ in range(40):
        time.sleep(1.5); status, done = call('GET', f"{API}/assets/v1/{reply['path']}")
        if status == 200 and done.get('done'):
            return (200, int(done['response']['assetId'])) if 'response' in done else (500, str(done.get('error')))
    return 504, 'timed out'

def main():
    ledger = json.load(open(LEDGER)) if os.path.exists(LEDGER) else {}
    recipe = open('tools/voxelize.py', 'rb').read(); failed = 0
    items = {i['id']: hashlib.sha256(json.dumps(i, sort_keys=True).encode() + recipe).hexdigest()[:16] for i in json.load(open('build/sculpts.json'))}
    todo = [i for i, h in items.items() if ledger.get(i, {}).get('hash') != h]
    print(f'{len(items) - len(todo)} models already uploaded, {len(todo)} to go')
    if todo and KEY:
        status, me = call('POST', f'{API}/api-keys/v1/introspect', json.dumps({'apiKey': KEY}).encode(), 'application/json')
        user = str(me.get('authorizedUserId', '')) if isinstance(me, dict) else ''
        if not user: print(f'::warning::Could not read the API key owner ({status}). Models were not uploaded.'); todo = []
        for name in todo:
            status, result = upload(name, open(f'assets/models/{name}.glb', 'rb').read(), user)
            if status == 200: ledger[name] = {'hash': items[name], 'asset': result}; print('uploaded', name, result, flush=True); continue
            print(f'{name}: {status} {result}', flush=True)
            if status in (401, 403): print('::warning::The API key needs the Assets API with read and write. Until then the game uses its simpler box models.'); break
            if status == 429: print('::warning::Roblox asked us to slow down. The rest will upload on the next run.'); break
            failed += 1
            if failed >= 5: print('::warning::Several uploads failed. See the lines above.'); break
    os.makedirs('assets', exist_ok=True); json.dump(ledger, open(LEDGER, 'w'), indent=1, sort_keys=True)
    ids = {k: v['asset'] for k, v in ledger.items() if items.get(k) == v['hash']}
    with open('src/shared/ModelIds.luau', 'w') as f:
        f.write('-- Uploaded mesh assets, written by tools/upload_models.py. Empty means "build from boxes".\nreturn {\n' + ''.join(f'\t{k} = {v},\n' for k, v in sorted(ids.items())) + '}\n')

main()
