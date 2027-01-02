"""Opens the uploaded models the way Roblox does and prints what is inside them: python3 tools/inspect_models.py [names]
Needs ROBLOX_API_KEY. Only reads. Nothing in the game is changed."""
import json, os, re, sys, time, urllib.error, urllib.request
KEY = os.environ['ROBLOX_API_KEY']; U, P = os.environ['UNIVERSE_ID'], os.environ['PLACE_ID']
def call(method, url, body=None, key=True):
    req = urllib.request.Request(url, method=method, data=json.dumps(body).encode() if body is not None else None, headers={'Content-Type': 'application/json', **({'x-api-key': KEY} if key else {})})
    try:
        with urllib.request.urlopen(req, timeout=60) as r: return r.status, r.read()
    except urllib.error.HTTPError as e: return e.code, e.read()[:400]
M = json.load(open('assets/models.json')); names = sys.argv[1:] or ['tree', 'z1r1', 'z1r3', 'z3r3', 'egg']
print('ids', {n: M.get(n) for n in names})
for n in names:
    if n in M:
        s, b = call('GET', f'https://apis.roblox.com/asset-delivery-api/v1/assetId/{M[n]}'); print('delivery', n, s, b[:200])
        try:
            loc = json.loads(b)['location']; s, raw = call('GET', loc, key=False); inner = sorted(set(re.findall(rb'(?:rbxassetid://|asset/\?id=)(\d+)', raw))); print('  size', len(raw), 'inner', [i.decode() for i in inner][:12])
        except Exception as e: print('  no file', type(e).__name__)
        s, b = call('GET', f'https://apis.roblox.com/assets/v1/assets/{M[n]}'); print('  asset', s, b[:420])
code = r'''
local out = {}
local S = game:GetService("InsertService")
for name, id in {%s} do
  local ok, m = pcall(function() return S:LoadAsset(id) end)
  if not ok then table.insert(out, name .. " FAILED " .. tostring(m)) else
    local n = 0
    for _, d in m:GetDescendants() do if d:IsA("MeshPart") then n += 1 if n <= 3 then
      local sa = d:FindFirstChildOfClass("SurfaceAppearance")
      table.insert(out, string.format("%%s %%s mesh=%%s tex=%%s size=%%s meshsize=%%s t=%%s sa=%%s", name, d.Name, d.MeshId, d.TextureID, tostring(d.Size), tostring(d.MeshSize), tostring(d.Transparency), sa and sa.ColorMap or "-")) end end end
    table.insert(out, name .. " pieces " .. n)
  end
end
return out
''' % ', '.join(f'{n} = {M[n]}' for n in names if n in M)
s, b = call('POST', f'https://apis.roblox.com/cloud/v2/universes/{U}/places/{P}/luau-execution-session-tasks', {'script': code, 'timeout': '120s'}); print('run', s, b[:400])
if s == 200:
    path = json.loads(b)['path']
    for _ in range(40):
        time.sleep(3); s, b = call('GET', f'https://apis.roblox.com/cloud/v2/{path}'); r = json.loads(b)
        if r.get('state') not in ('QUEUED', 'PROCESSING', 'STATE_UNSPECIFIED'): break
    print(r.get('state'), r.get('error')); [print(' ', x) for x in (r.get('output') or {}).get('results', [[]])[0]]
