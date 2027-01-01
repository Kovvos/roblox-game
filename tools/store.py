"""Finds or creates the game's passes and products on Roblox, then writes their ids into the build.

Existing items are matched by name and never changed, so prices you edit on Roblox stay yours.
Needs ROBLOX_API_KEY with game-pass and developer-product read and write. Without it, the Store stays hidden.
"""
import json, os, re, time, urllib.error, urllib.parse, urllib.request, uuid

KEY, UNIVERSE = os.environ.get('ROBLOX_API_KEY', ''), os.environ['UNIVERSE_ID']
API = 'https://apis.roblox.com'

def call(method, url, fields=None):
    head, body = {'x-api-key': KEY}, None
    if fields:
        edge = uuid.uuid4().hex; head['Content-Type'] = f'multipart/form-data; boundary={edge}'
        body = (''.join(f'--{edge}\r\nContent-Disposition: form-data; name="{k}"\r\n\r\n{v}\r\n' for k, v in fields.items()) + f'--{edge}--\r\n').encode()
    try:
        with urllib.request.urlopen(urllib.request.Request(url, data=body, method=method, headers=head), timeout=60) as f: text = f.read(); return f.status, json.loads(text) if text.strip() else {} # an edit answers with nothing
    except urllib.error.HTTPError as e: return e.code, e.read().decode(errors='replace')[:300]

def sync(label, section, base, listing, id_name):
    text = open('src/shared/Config.luau').read(); block = text[text.index(f'Config.{section} = {{'):]; block = block[:block.index('} ::')]
    wanted = re.findall(r'key = "(\w+)", name = "([^"]+)", price = (\d+), blurb = "([^"]+)"', block); have, token = {}, ''
    while True:
        status, page = call('GET', f'{base}/creator?pageSize=50' + (f'&pageToken={urllib.parse.quote(token)}' if token else ''))
        if status != 200: print(f'::warning::Could not read {label} ({status}: {page}). They stay hidden in the game for now.'); return {}, {}
        for item in page.get(listing) or []: have[item['name']] = item
        token = page.get('nextPageToken') or ''
        if not token: break
    ids, prices = {}, {}
    for key, name, price, blurb in wanted:
        item = have.get(name) or have.get(name.replace('Egg', 'Crate')) # the eggs used to be called crates
        if item and item['name'] != name:
            status, _ = call('PATCH', f'{base}/{item[id_name]}', {'name': name}); print(f"renamed {item['name']} to {name}" if status < 300 else f'::warning::Rename {item["name"]} to {name} on Roblox by hand ({status})')
        if not item:
            status, item = call('POST', base, {'name': name, 'description': blurb, 'isForSale': 'true', 'price': price})
            for wait in (10, 30, 60): # Roblox limits how fast items can be made
                if status not in (429, 500, 502, 503): break
                time.sleep(wait); status, item = call('POST', base, {'name': name, 'description': blurb, 'isForSale': 'true', 'price': price})
            if status != 200: print(f'::warning::Could not create {name} ({status}: {item})'); continue
            print(f'created {name} for {price} Robux')
        if item.get('isForSale') is False: print(f'{name} is off sale on Roblox, so it stays hidden'); continue
        info = item.get('priceInformation'); ids[key] = item[id_name]
        prices[key] = (info.get('defaultPriceInRobux') if isinstance(info, dict) else None) or int(price)
    return ids, prices

passes, a = sync('game passes', 'Passes', f'{API}/game-passes/v1/universes/{UNIVERSE}/game-passes', 'gamePasses', 'gamePassId') if KEY else ({}, {})
products, b = sync('products', 'Products', f'{API}/developer-products/v2/universes/{UNIVERSE}/developer-products', 'developerProducts', 'productId') if KEY else ({}, {})
table = lambda d: '{ ' + ', '.join(f'{k} = {v}' for k, v in d.items()) + ' }' if d else '{}'
open('src/shared/StoreIds.luau', 'w').write('-- Game pass and product ids. tools/store.py fills this in on every publish.\n'
    f'return {{ passes = {table(passes)}, products = {table(products)}, prices = {{ passes = {table(a)}, products = {table(b)} }} }}\n')
print(f'{len(passes)} passes and {len(products)} products in the store')
