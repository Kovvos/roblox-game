"""Draws the game's logo: python3 tools/logo.py   (writes assets/art/logo.png)"""
import base64, glob, os, subprocess, tempfile
font = base64.b64encode(open('tools/fonts/LuckiestGuy.woff2', 'rb').read()).decode() # Luckiest Guy, Apache License 2.0
glove = base64.b64encode(open('assets/art/glove1.png', 'rb').read()).decode()
def word(s, x, y, size, top, bottom, deep, dx=0):
    a = f'x="{x}" y="{y}" font-size="{size}" text-anchor="middle" letter-spacing="{size*.01}"'
    o = ''.join(f'<text {a} transform="translate(0 {k})" fill="{deep}" stroke="#14102a" stroke-width="{size*.17}" stroke-linejoin="round">{s}</text>' for k in range(int(size * .12), -1, -3))
    o += ''.join(f'<text {a} transform="translate(0 {k})" fill="{deep}" stroke="{deep}" stroke-width="{size*.05}" stroke-linejoin="round">{s}</text>' for k in range(int(size * .10), -1, -2))
    i = abs(hash((s, x))) % 9999
    return o + f'<defs><linearGradient id="g{i}" x1="0" y1="0" x2="0" y2="1"><stop offset=".12" stop-color="{top}"/><stop offset=".8" stop-color="{bottom}"/></linearGradient><clipPath id="c{i}"><text {a}>{s}</text></clipPath></defs><text {a} fill="url(#g{i})" stroke="#fff" stroke-width="{size*.028}" stroke-linejoin="round" paint-order="stroke">{s}</text><g clip-path="url(#c{i})"><path d="M-100 {y-size*.48} C300 {y-size*.62} 800 {y-size*.34} 1300 {y-size*.52} V{y-size} H-100 Z" fill="#fff" opacity=".34"/></g>'
burst = ' '.join(f'{512+r*c:.0f},{300+r*.62*s:.0f}' for i in range(36) for r in [505 if i % 2 == 0 else 415] for c, s in [(__import__("math").cos(i/36*6.2832), __import__("math").sin(i/36*6.2832))])
paw = lambda x, y, k, r: f'<g transform="translate({x} {y}) rotate({r}) scale({k})" fill="#fff" stroke="#14102a" stroke-width="9" paint-order="stroke"><ellipse cx="0" cy="18" rx="30" ry="25"/><ellipse cx="-36" cy="-12" rx="12" ry="17" transform="rotate(-24 -36 -12)"/><ellipse cx="-13" cy="-30" rx="12" ry="18"/><ellipse cx="13" cy="-30" rx="12" ry="18"/><ellipse cx="36" cy="-12" rx="12" ry="17" transform="rotate(24 36 -12)"/></g>'
svg = f'''<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="600" viewBox="0 0 1024 600"><style>@font-face{{font-family:L;src:url(data:font/woff2;base64,{font})}}text{{font-family:L}}</style>
<polygon points="{burst}" fill="#14102a"/><g transform="translate(512 300) scale(.955) translate(-512 -300)"><polygon points="{burst}" fill="#2f7bff"/></g><g transform="translate(512 300) scale(.86) translate(-512 -300)"><polygon points="{burst}" fill="#1b4fe0"/></g>
{''.join(f'<rect x="60" y="{y}" width="904" height="13" rx="6" fill="{c}" stroke="#14102a" stroke-width="6" transform="rotate(-4 512 300)"/>' for y, c in ((236, "#ff3048"), (292, "#ffffff"), (348, "#ff3048")))}
<g transform="rotate(-4 512 300)">{word("B", 268, 262, 232, "#ffffff", "#cfe6ff", "#5d83c9")}{word("X", 590, 262, 232, "#ffffff", "#cfe6ff", "#5d83c9")}{word("AN", 772, 250, 120, "#9dff5a", "#2fd11c", "#0f7a1c")}
<image href="data:image/png;base64,{glove}" x="318" y="58" width="226" height="226" transform="rotate(-14 431 171)" style="filter:drop-shadow(0 0 0 #14102a) drop-shadow(5px 0 0 #14102a) drop-shadow(-5px 0 0 #14102a) drop-shadow(0 6px 0 #14102a) drop-shadow(0 -5px 0 #14102a)"/>
{word("ANIMAL", 512, 490, 250, "#fff06a", "#ff9d00", "#c2440a")}</g>{paw(112, 196, 1, -24)}{paw(950, 262, .72, 20)}</svg>'''
with tempfile.TemporaryDirectory() as d:
    open(f'{d}/l.html', 'w').write(f'<body style="margin:0;background:transparent">{svg}')
    subprocess.run(['google-chrome', '--headless', '--no-sandbox', '--disable-gpu', '--hide-scrollbars', '--default-background-color=00000000', '--window-size=1024,600', f'--screenshot={os.path.abspath("assets/art")}/logo.png', f'file://{d}/l.html'], capture_output=True)
