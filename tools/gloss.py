"""The glossy icons: python3 tools/gloss.py [names]   (writes assets/art/NAME.png, needs Chrome)
Every shape is a black outline, a gold rim, a round shaded fill, a dark lower edge, a shine and sparkles."""
import math, os, subprocess, sys
INK = '#120c18'; OUT = os.path.abspath('assets/art'); N = [0]
GOLD = ('#fff3a0', '#ffc81e', '#e08a00')
def uid(): N[0] += 1; return f'u{N[0]}'
def lin(stops, x1=0, y1=0, x2=0, y2=1):
    i = uid(); return f'url(#{i})', f'<linearGradient id="{i}" x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}">' + ''.join(f'<stop offset="{k/(len(stops)-1):.3f}" stop-color="{c}"/>' for k, c in enumerate(stops)) + '</linearGradient>'
def rad(a, b, c, cx=.36, cy=.26, r=.85):
    i = uid(); return f'url(#{i})', f'<radialGradient id="{i}" cx="{cx}" cy="{cy}" r="{r}"><stop offset="0" stop-color="{a}"/><stop offset=".45" stop-color="{b}"/><stop offset="1" stop-color="{c}"/></radialGradient>'
def body(d, fill, rim=None, ink=20, gold=10, shade=.34, shine=.5, tag='path'):
    """fill: ready svg (paint, defs). Lays the outline, the gold, then the fill with light from above."""
    if ink <= 12: shade, shine = min(shade, .1), min(shine, .25)
    paint, defs = fill; c = uid(); geo = f'd="{d}"'
    s = f'<defs>{defs}<clipPath id="{c}"><path {geo}/></clipPath></defs><path {geo} fill="{INK}" stroke="{INK}" stroke-width="{ink}" stroke-linejoin="round" stroke-linecap="round"/>'
    if rim: p, e = lin(rim); s += f'<defs>{e}</defs><path {geo} fill="{p}" stroke="{p}" stroke-width="{gold}" stroke-linejoin="round"/>'
    s += f'<path {geo} fill="{paint}"/><g clip-path="url(#{c})"><path {geo} fill="none" stroke="#000" stroke-opacity="{shade}" stroke-width="15" transform="translate(-3 -7)" style="mix-blend-mode:multiply" filter="url(#soft)"/><path {geo} fill="none" stroke="#fff" stroke-opacity="{shine}" stroke-width="7" transform="translate(3 5)" filter="url(#soft2)"/></g>'
    return s
def gloss(x, y, rx, ry, a=0, o=.9):
    p, d = lin(['#ffffff', '#ffffff00']); return f'<defs>{d}</defs><ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="{p}" opacity="{o}" transform="rotate({a} {x} {y})"/>'
def twinkle(x, y, r, c='#fff'):
    k = r * .16; return f'<path d="M{x} {y-r} Q{x+k} {y-k} {x+r} {y} Q{x+k} {y+k} {x} {y+r} Q{x-k} {y+k} {x-r} {y} Q{x-k} {y-k} {x} {y-r} Z" fill="{c}" style="filter:drop-shadow(0 0 3px {c})"/>'
def put(s, x=0, y=0, k=1, a=0, flip=False): return f'<g transform="translate({x} {y}) rotate({a}) scale({-k if flip else k} {k}) translate(-128 -128)">{s}</g>'
def star(cx, cy, R, r, n=5, rot=-90): return 'M' + ' L'.join(f'{cx+(R if i%2==0 else r)*math.cos(math.radians(rot+i*180/n)):.1f} {cy+(R if i%2==0 else r)*math.sin(math.radians(rot+i*180/n)):.1f}' for i in range(2*n)) + ' Z'
RAIN = ['#ff2d3c', '#ff8a10', '#ffe81c', '#35e04a', '#20b8ff', '#7a3cff', '#ff3ccf']
RED, DEEP = ('#ff9a86', '#f4202c', '#98041a'), None
def glove(main=RED, cuff=('#ffffff', '#e8edf8', '#a8b2cc'), rim=None, paint=None, trim='#f4202c', lines='#7c0416'):
    """Our boxing glove, standing up."""
    fist = 'M78 158 C44 128 42 66 88 38 C132 12 196 22 212 72 C224 112 206 146 184 160 Z'
    thumb = 'M78 152 C50 150 36 122 48 102 C60 84 84 92 104 104 C126 112 142 112 146 128 C148 146 126 150 112 152 Z'
    band = 'M76 156 L184 150 L190 190 L84 198 Z'; tail = 'M86 196 L188 188 L198 226 Q142 248 92 234 Z'
    f = paint or rad(*main); t = paint or rad(*main, cx=.3, cy=.2)
    s = body(tail, f, rim) + body(fist, f, rim) + body(band, rad(*cuff, cx=.3, cy=.1), rim)
    s += f'<path d="M82 170 L186 163 L187 173 L83 180 Z" fill="{trim}"/>'
    s += f'<path d="M150 100 C170 106 190 98 200 84 M128 60 C120 76 122 92 134 102" fill="none" stroke="{lines}" stroke-opacity=".75" stroke-width="5" stroke-linecap="round"/>'
    return s + body(thumb, t, rim, ink=16) + gloss(122, 52, 36, 13, -20, .85) + gloss(188, 66, 8, 15, -24, .6) + gloss(72, 112, 14, 7, 20, .75)
def rainpaint(): return lin(RAIN, 0, 0, 1, 1)
GLOVE_GOLD = dict(main=('#fffbd0', '#ffcb1e', '#b86a00'), cuff=('#a8683c', '#7a3a16', '#48200a'), trim='#ffcb1e', lines='#8a4c00')
LEAF = 'M128 128 C112 112 72 92 72 54 C72 24 110 14 128 42 C146 14 184 24 184 54 C184 92 144 112 128 128 Z'
def clover(cols, rim, stem):
    s = body('M132 132 C142 172 164 196 196 222 L180 240 C146 212 126 178 122 136 Z', lin(stem), rim, gold=6)
    parts = []
    for k, c in enumerate(cols):
        a = -45 + k * 90; parts.append(f'<g transform="rotate({a} 128 128)">{body(LEAF, lin(c, 0, 0, 1, 0), rim, gold=12, shade=.3, shine=.35)}<path d="M128 124 C127 96 128 78 128 58" stroke="#000" stroke-opacity=".35" stroke-width="5" stroke-linecap="round" fill="none"/></g>')
    s += ''.join(parts)
    for k in range(4): # the shine always comes from the upper left
        for lobe in (-27, 27):
            r = math.radians(-45 + k * 90); x, y = lobe, -84; X = 128 + x * math.cos(r) - y * math.sin(r); Y = 128 + x * math.sin(r) + y * math.cos(r); s += gloss(X - 7, Y - 9, 13, 8, -35, .85)
    return s
GREEN = [('#8cff3c', '#18b428')] * 4
def arrows(a, b, c):
    s = ''
    for turn in (0, 180):
        d = 'M30 118 C36 50 110 10 176 42 L190 20 L238 96 L148 106 L162 74 C120 52 74 74 66 124 C62 140 28 138 30 118 Z'
        s += f'<g transform="rotate({turn} 128 128)">{body(d, lin([a, b, c]), None, ink=18)}' + ('' if turn else '') + '</g>'
    return s + '<path d="M50 98 C62 62 98 44 128 46" fill="none" stroke="#fff" stroke-opacity=".8" stroke-width="9" stroke-linecap="round"/><path d="M206 158 C194 190 166 208 138 210" fill="none" stroke="#fff" stroke-opacity=".45" stroke-width="8" stroke-linecap="round"/>'
def burst(c, o=.5, n=14): return f'<g opacity="{o}">' + ''.join(f'<path d="M128 128 L{128+104*math.cos(t-.1):.1f} {128+104*math.sin(t-.1):.1f} L{128+104*math.cos(t+.1):.1f} {128+104*math.sin(t+.1):.1f} Z" fill="{c}"/>' for t in [i/n*math.tau for i in range(n)]) + '</g>'
def bill(y, x=0, a=0):
    p = f'<g transform="translate({x} {y}) rotate({a} 128 128)">'
    p += body('M24 118 L152 62 L234 108 L106 168 Z', lin(['#b8ff8a', '#3ad84a', '#149a34'], 0, 0, 1, 1), None, ink=16)
    p += body('M24 118 L106 168 L106 190 L24 140 Z', lin(['#1f9a3a', '#0e6a28']), None, ink=12, shade=.1, shine=.2) + body('M106 168 L234 108 L234 130 L106 190 Z', lin(['#27b048', '#0e7a2e']), None, ink=12, shade=.1, shine=.2)
    p += '<path d="M46 118 L150 74 L212 108 L108 156 Z" fill="none" stroke="#0e7a2e" stroke-width="4" stroke-opacity=".6"/><ellipse cx="129" cy="115" rx="25" ry="15" fill="#d8ffb0" stroke="#0e7a2e" stroke-width="4"/>'
    return p + '<path d="M36 128 L104 169 M36 135 L104 177 M110 178 L230 121 M110 184 L230 127" stroke="#06401a" stroke-opacity=".5" stroke-width="2"/></g>'
def crystal(d, c, ridge): return body(d, lin(c, 0, 0, 1, 1), None, ink=17, shade=.25, shine=.45) + f'<path d="{ridge}" fill="#fff" opacity=".38"/>'
ARM = 'M92 92 C116 108 120 128 112 148 C146 112 204 118 230 164 C244 198 222 232 180 236 H74 C32 234 18 200 28 160 L44 96 Z'
def snowegg():
    shell = 'M128 10 C184 10 222 98 222 156 C222 212 182 246 128 246 C74 246 34 212 34 156 C34 98 72 10 128 10 Z'; c = uid()
    s = body(shell, rad('#d8fbff', '#5a8cff', '#6a1cd8', .34, .22, .95), GOLD, gold=9, shade=.4)
    flake = lambda x, y, r, o=.9: f'<g transform="translate({x} {y})" stroke="#fff" stroke-opacity="{o}" stroke-width="{r*.17:.1f}" stroke-linecap="round" fill="none">' + ''.join(f'<path d="M0 0 V{-r} M0 {-r*.58:.1f} L{r*.26:.1f} {-r*.86:.1f} M0 {-r*.58:.1f} L{-r*.26:.1f} {-r*.86:.1f}" transform="rotate({a})"/>' for a in range(0, 360, 60)) + '</g>'
    zig = lambda y, h: 'M20 ' + str(y) + ' ' + ' '.join(f'L{20+(i+1)*24} {y+(h if i%2==0 else 0)}' for i in range(9)); p, d = lin(['#ff4fd0', '#ffd23a', '#4affd0', '#ff4fd0'], 0, 0, 1, 0)
    s += f'<defs>{d}<clipPath id="{c}"><path d="{shell}"/></clipPath></defs><g clip-path="url(#{c})"><path d="{zig(134, 24)}" fill="none" stroke="{INK}" stroke-width="27" stroke-linejoin="round"/><path d="{zig(134, 24)}" fill="none" stroke="{p}" stroke-width="17" stroke-linejoin="round"/><path d="{zig(129, 24)}" fill="none" stroke="#fff" stroke-opacity=".6" stroke-width="4" stroke-linejoin="round"/>' + flake(128, 206, 27) + flake(72, 196, 15, .75) + flake(184, 196, 15, .75) + flake(92, 102, 12, .7) + flake(166, 104, 15, .8) + '</g>'
    s += body('M62 72 C78 26 104 10 128 10 C152 10 178 26 194 72 C184 90 172 70 160 82 C148 98 138 76 126 88 C112 100 102 74 90 84 C78 94 70 84 62 72 Z', lin(['#ffffff', '#e8f6ff', '#a8ccff']), None, ink=12)
    return s + gloss(78, 118, 11, 34, 16, .8) + gloss(108, 34, 22, 9, -24, .9) + twinkle(190, 128, 16) + twinkle(66, 168, 11) + twinkle(150, 52, 10)
I = {
 'snowegg': snowegg, 'down': lambda: body('M98 24 H158 V122 H214 L128 232 L42 122 H98 Z', lin(['#ffffff', '#eafff0', '#b8e8c8'])),
 'rainluck': lambda: clover([('#ff2a30', '#e0101c'), ('#ff8a12', '#a8e81c'), ('#3ae04a', '#16c8e8'), ('#1448f0', '#0a20b8')], GOLD, ['#fff0a0', '#ffb81c', '#c87800']) + put(glove(rim=None, **GLOVE_GOLD), 128, 130, .47, 24) + twinkle(66, 62, 13) + twinkle(194, 84, 11) + twinkle(180, 190, 11) + twinkle(66, 182, 12),
 'luck': lambda: clover(GREEN, None, ['#8cff3c', '#18a428']) + put(glove(), 128, 130, .44, 24) + twinkle(64, 66, 11) + twinkle(196, 74, 9),
 'raingloves': lambda: ''.join(put(glove(paint=rainpaint(), cuff=('#fff', '#ffe9a0', '#e8a820'), trim='#2a2a3c', lines='#3a2050', rim=GOLD if a == 0 else None), x, y, k, a) for x, y, k, a in ((64, 138, .62, -32), (192, 138, .62, 32), (128, 120, .82, 0))) + twinkle(150, 40, 15) + twinkle(36, 74, 11) + twinkle(222, 74, 11),
 'triple': lambda: burst('#fff2a0', .6) + ''.join(put(glove(m, c, trim=t), x, y, k, a) for m, c, t, x, y, k, a in ((('#a8dcff', '#2a7cff', '#0a2a9a'), ('#fff', '#e8edf8', '#a8b2cc'), '#2a7cff', 62, 138, .62, -32), (('#fff0a0', '#ffb41c', '#b06000'), ('#fff', '#e8edf8', '#a8b2cc'), '#ffb41c', 194, 138, .62, 32), (RED, ('#fff', '#e8edf8', '#a8b2cc'), '#f4202c', 128, 118, .8, 0))) + twinkle(128, 30, 12) + twinkle(30, 60, 9),
 'autobox': lambda: burst('#d8ffb0', .5) + arrows('#b4ff6a', '#2ee02e', '#0e9a1c') + put(glove(), 128, 130, .5, 20) + twinkle(214, 44, 11),
 'cash': lambda: bill(44, 6) + bill(12, -4) + bill(-22, 4) + '<g transform="translate(4 -22)"><path d="M84 92 L112 79 L196 126 L166 140 Z" fill="#ffe27a" stroke="#120c18" stroke-width="5" stroke-linejoin="round"/><path d="M166 140 L196 126 L196 150 L166 164 Z" fill="#e0a020" stroke="#120c18" stroke-width="5" stroke-linejoin="round"/></g>' + gloss(108, 66, 26, 6, -24, .7) + twinkle(208, 46, 13) + twinkle(36, 84, 9),
 'arm': lambda: body(ARM, rad('#fff6a8', '#ffc414', '#d87400', .55, .35, .8)) + '<path d="M112 148 C124 170 152 174 170 160" fill="none" stroke="#a85400" stroke-width="7" stroke-linecap="round"/>' + gloss(184, 140, 32, 11, 16, .85) + put(glove(), 70, 66, .58, -8) + twinkle(214, 92, 12),
 'power': lambda: body(star(182, 64, 60, 30, 9), lin(['#fff8a0', '#ffc81c', '#ff7a10'])) + put(glove(('#ffd08a', '#ff7a14', '#a83400'), trim='#ff7a14', lines='#8a2c00'), 116, 138, .92, -10) + twinkle(190, 60, 15),
 'lucky': lambda: body(star(128, 134, 116, 62), lin(['#fff8a0', '#ffce1e', '#ff9410']), GOLD) + put(glove(paint=rainpaint(), lines='#3a2050'), 128, 138, .5, 0) + gloss(112, 58, 8, 22, 18, .8) + twinkle(214, 70, 12) + twinkle(46, 190, 10),
 'glove': lambda: glove(),
 'star': lambda: body(star(128, 136, 116, 60), lin(['#fffbb0', '#ffd61e', '#ff9a0c']), GOLD) + gloss(106, 92, 10, 26, 22, .9) + twinkle(188, 176, 13) + twinkle(66, 120, 8),
 'crown': lambda: body('M30 206 L14 84 L74 128 L128 34 L182 128 L242 84 L226 206 Z', lin(['#fff8a0', '#ffce1e', '#e88a00']), GOLD) + body('M28 196 H228 V232 H28 Z', lin(['#ffe45c', '#f0a010', '#b86400'])) + ''.join(body(f'M{x} {y-r} A{r} {r} 0 1 1 {x-.1} {y-r} Z', rad(*c), None, ink=10) + gloss(x - r * .3, y - r * .4, r * .4, r * .25, -30) for x, y, r, c in ((128, 162, 22, ('#ff9ab0', '#f01a44', '#8a0420')), (70, 172, 14, ('#a8f0ff', '#1ab0ff', '#0a50b0')), (186, 172, 14, ('#a8f0ff', '#1ab0ff', '#0a50b0')), (128, 36, 15, ('#fff', '#ff8adc', '#c01a8a')), (16, 84, 12, ('#fff', '#8aff9a', '#14a83a')), (240, 84, 12, ('#fff', '#8aff9a', '#14a83a')))) + twinkle(92, 110, 12) + twinkle(196, 60, 11),
 'gift': lambda: body('M40 112 H216 V230 Q128 242 40 230 Z', rad('#ff8a7a', '#f01c28', '#90041a')) + body('M104 112 H152 V235 H104 Z', lin(['#fff3a0', '#ffc81e', '#e08a00'], 0, 0, 1, 0), None, ink=12) + body('M24 74 H232 V120 H24 Z', lin(['#ff8a7a', '#f01c28', '#b00a20'])) + body('M102 74 H154 V120 H102 Z', lin(['#fff3a0', '#ffc81e', '#e08a00'], 0, 0, 1, 0), None, ink=12) + ''.join(body(f'M128 76 C{128+s*20} 20 {128+s*90} 2 {128+s*88} 42 C{128+s*86} 74 {128+s*50} 80 128 76 Z', lin(['#fff3a0', '#ffc81e', '#d88000'])) for s in (-1, 1)) + body('M110 58 H146 V86 H110 Z', lin(['#fff3a0', '#ffb81e'])) + gloss(66, 90, 26, 6) + gloss(66, 142, 10, 20, 0, .5) + twinkle(214, 60, 12) + twinkle(60, 200, 10),
 'shop': lambda: '<path d="M26 46 L60 38 L96 172 H212" fill="none" stroke="#120c18" stroke-width="40" stroke-linecap="round" stroke-linejoin="round"/><path d="M60 40 L96 172 H212" fill="none" stroke="#f01c28" stroke-width="18" stroke-linecap="round" stroke-linejoin="round"/>' + body('M70 72 L246 50 L220 148 L94 160 Z', rad('#ff8a7a', '#f01c28', '#90041a')) + body('M70 72 L112 52 L238 40 L246 50 Z', lin(['#a00a1c', '#70041a']), None, ink=10) + '<path d="M116 76 L128 148 M160 70 L166 146 M204 64 L196 144 M86 112 L232 98" stroke="#7a0416" stroke-opacity=".6" stroke-width="7" stroke-linecap="round"/>' + body('M12 52 L54 36 L60 54 L18 70 Z', lin(['#fff3a0', '#ffc81e', '#e08a00'])) + ''.join(body(f'M{x} 184 A26 26 0 1 1 {x-.1} 184 Z', rad('#fff', '#e0e6f4', '#8a94b0'), None, ink=16) + f'<circle cx="{x}" cy="210" r="10" fill="#2a2a3c"/>' for x in (108, 200)) + gloss(136, 82, 40, 8, -6, .7) + twinkle(222, 40, 13),
 'index': lambda: body('M50 30 Q52 18 66 18 H212 V212 H66 Q48 214 50 30 Z', rad('#ffd08a', '#ff8414', '#b84400')) + body('M50 208 Q52 192 68 192 H212 V234 H68 Q50 234 50 208 Z', lin(['#fffbe8', '#e8d8a8']), None, ink=16) + '<path d="M66 206 H206 M66 218 H206" stroke="#b89a5a" stroke-width="4"/><path d="M50 212 Q46 20 66 18 L74 18 V192 Q54 192 50 212 Z" fill="#b84400" opacity=".7"/>' + ''.join(body(f'M{x} {y-r} A{r*.86} {r} 0 1 1 {x-.1} {y-r} Z', lin(['#fffbb0', '#ffd61e', '#ffa812']), None, ink=10) for x, y, r in ((142, 130, 30), (104, 92, 15), (128, 70, 16), (158, 70, 16), (182, 92, 15))) + gloss(144, 32, 50, 7) + twinkle(190, 160, 12),
 'paw': lambda: ''.join(body(f'M{x} {y-r} A{r*.84} {r} 0 1 1 {x-.1} {y-r} Z', rad('#fff', '#ffb0d8', '#f03c98')) + gloss(x - r * .25, y - r * .45, r * .34, r * .24, -20) for x, y, r in ((54, 110, 27), (98, 62, 30), (160, 62, 30), (204, 110, 27))) + body('M128 104 C170 104 210 158 198 200 C186 236 152 214 128 214 C104 214 70 236 58 200 C46 158 86 104 128 104 Z', rad('#fff', '#ffb0d8', '#f03c98')) + gloss(106, 134, 24, 11, -24) + twinkle(184, 190, 11),
 'crystal': lambda: crystal('M52 232 L20 150 L48 92 L92 136 L100 232 Z', ['#e0a8ff', '#9a2cff', '#4a0ab0'], 'M48 92 L92 136 L60 160 Z') + crystal('M156 232 L166 130 L212 84 L238 148 L208 232 Z', ['#d890ff', '#8a1cf0', '#3a0898'], 'M212 84 L166 130 L204 156 Z') + crystal('M84 236 L72 92 L128 14 L184 92 L172 236 Z', ['#f4d0ff', '#b040ff', '#5a10c8'], 'M128 14 L72 92 L128 116 Z') + '<path d="M128 116 V232 M128 116 L184 92" stroke="#f0d0ff" stroke-opacity=".6" stroke-width="4"/>' + twinkle(104, 74, 14) + twinkle(206, 116, 10) + twinkle(50, 132, 9),
 'rebirth': lambda: ''.join(f'<path d="M{128+s*66} 56 C{128+s*136} 40 {128+s*124} 130 {128+s*48} 138" fill="none" stroke="{c}" stroke-width="{w}"/>' for s in (-1, 1) for c, w in ((INK, 36), ('#ffb81c', 17), ('#fff3a0', 5))) + body('M104 150 H152 L158 204 H98 Z', lin(['#ffe45c', '#c87800'])) + body('M58 28 H198 C198 110 176 160 128 166 C80 160 58 110 58 28 Z', rad('#fffbd0', '#ffc81e', '#c87000'), GOLD) + body('M70 200 H186 V238 H70 Z', lin(['#a86aff', '#5a1cd8', '#30089a'])) + put(glove(), 128, 90, .42, 10) + gloss(84, 66, 8, 30, 6, .8) + twinkle(190, 44, 14) + twinkle(66, 40, 9),
 'potion': lambda: body('M102 48 H154 V98 C214 118 230 176 204 212 C178 246 78 246 52 212 C26 176 42 118 102 98 Z', lin(['#f4faff', '#c8dcff'])) + body('M50 150 C84 130 168 170 208 146 C220 176 212 200 198 212 C174 238 82 238 58 212 C40 190 42 166 50 150 Z', lin(['#ff8af4', '#c02cff', '#5a10c8']), None, ink=4) + ''.join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="#fff" opacity=".75"/>' for x, y, r in ((104, 188, 11), (146, 202, 8), (160, 178, 6), (122, 164, 5))) + body('M94 20 H162 V54 H94 Z', lin(['#e8a86a', '#a85c24', '#6a3410'])) + gloss(78, 140, 9, 24, 24, .9) + twinkle(190, 120, 12),
 'gear': lambda: cog('#d0f0ff', '#4aa8ff', '#1450c0', '#101a3c'), 'settings': lambda: cog('#ffffff', '#b8c4de', '#66708e', '#3c4460'),
 'spin': lambda: arrows('#ffffff', '#f4f6ff', '#c4cce4'),
}
I['present'] = lambda: __import__('functools').reduce(lambda s, r: s.replace(*r), [('#ff8a7a', '#ff9ad8'), ('#f01c28', '#f0389c'), ('#90041a', '#8c0a5c'), ('#b00a20', '#b81478'), ('#fff3a0', '#ffffff'), ('#ffc81e', '#f4e8ff'), ('#e08a00', '#c8b0e8'), ('#ffb81e', '#e8d8ff'), ('#d88000', '#c0a8e0')], I['gift']())
def cog(a, b, c, hole):
    pts = []
    for k in range(8):
        for d, r in ((-14, 116), (14, 116), (19, 88), (26, 88)): t = math.radians(k * 45 + d); pts.append(f'{128+r*math.cos(t):.0f} {128+r*math.sin(t):.0f}')
    return body('M' + ' L'.join(pts) + ' Z', lin([a, b, c])) + f'<circle cx="128" cy="128" r="42" fill="{hole}" stroke="{INK}" stroke-width="11"/>' + gloss(98, 70, 26, 9, -32, .8)
if __name__ == '__main__':
    d = '/tmp/gloss'; os.makedirs(d, exist_ok=True)
    for k in sys.argv[1:] or I:
        svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="-6 -6 268 268"><defs><filter id="soft" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="5"/></filter><filter id="soft2" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="2.6"/></filter></defs>{I[k]()}</svg>'
        open(f'{d}/{k}.html', 'w').write(f'<body style="margin:0;background:transparent">{svg}')
        subprocess.run(['google-chrome', '--headless', '--no-sandbox', '--disable-gpu', '--hide-scrollbars', '--default-background-color=00000000', '--window-size=512,512', f'--screenshot={OUT}/{k}.png', f'file://{d}/{k}.html'], capture_output=True)
