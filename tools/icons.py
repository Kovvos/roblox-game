"""Draws every icon and texture in the game. Needs Chrome: python3 tools/icons.py"""
import math, os, subprocess, sys, json
O='stroke="#0e0c16" stroke-width="13" stroke-linejoin="round" stroke-linecap="round"'
def g(i,a,b,x2=0,y2=1): return f'<linearGradient id="{i}" x1="0" y1="0" x2="{x2}" y2="{y2}"><stop offset="0" stop-color="{a}"/><stop offset="1" stop-color="{b}"/></linearGradient>'
def star(cx,cy,R,r,n=5,rot=-90): return ' '.join(f'{cx+(R if i%2==0 else r)*math.cos(math.radians(rot+i*180/n)):.1f},{cy+(R if i%2==0 else r)*math.sin(math.radians(rot+i*180/n)):.1f}' for i in range(2*n))
def shine(d,o=.55,w=10): return f'<path d="{d}" fill="none" stroke="#fff" stroke-opacity="{o}" stroke-width="{w}" stroke-linecap="round"/>'
def glove(main='#ff3b3b',dark='#b30f22',trim='#fff',trim2='#cfd8ea',t=''):
    u=main[1:]+dark[1:]
    return f'''<g {t}><defs>{g('gm'+u,main,dark)}{g('gt'+u,trim,trim2)}</defs>
<path d="M88 172 L176 158 L186 214 Q140 236 98 222 Z" fill="url(#gm{u})" {O}/><path d="M84 160 L178 145 L182 176 L90 190 Z" fill="url(#gt{u})" {O}/>
<path d="M72 150 C40 120 44 52 98 34 C150 14 206 32 212 84 C216 124 196 150 170 152 L84 164 Z" fill="url(#gm{u})" {O}/>
<path d="M70 146 C40 142 34 104 58 94 C80 86 92 104 118 100 C142 96 146 124 124 130 C108 134 104 148 84 152 Z" fill="url(#gm{u})" {O}/>
<path d="M150 104 C168 108 186 100 194 88" fill="none" {O} stroke-width="9"/>{shine("M92 58 C108 44 130 40 148 44")}</g>'''
def note(y,t=''): return f'<g transform="translate(0 {y}) {t}"><path d="M20 108 L150 60 L238 106 L108 160 Z" fill="url(#c1)" {O}/><path d="M20 108 L20 134 L108 188 L108 160 Z" fill="#1d9a34" {O}/><path d="M108 160 L238 106 L238 132 L108 188 Z" fill="#167a2a" {O}/><path d="M82 85 L112 74 L200 122 L170 136 Z" fill="#fff6d0" {O} stroke-width="8"/><path d="M170 136 L200 122 L200 148 L170 162 Z" fill="#e6d69a" {O} stroke-width="8"/></g>'
def clover():
    leaf='M128 122 C88 118 66 86 82 60 C96 40 122 46 128 66 C134 46 160 40 174 60 C190 86 168 118 128 122 Z'
    return f'<defs>{g("l1","#a4ff5a","#1fae1c")}</defs><path d="M132 130 C140 176 160 204 186 226" fill="none" stroke="#0e0c16" stroke-width="34" stroke-linecap="round"/><path d="M132 130 C140 176 160 204 186 226" fill="none" stroke="#3ccf2a" stroke-width="13" stroke-linecap="round"/>'+''.join(f'<g transform="rotate({a} 128 124)"><path d="{leaf}" fill="url(#l1)" {O}/><path d="M128 112 L128 78" stroke="#128a14" stroke-width="7" stroke-linecap="round"/>{shine("M94 72 C98 62 106 58 112 60",.7,8)}</g>' for a in(20,110,200,290))
def gift(a,b,r1,r2): return f'''<defs>{g('b1',a,b)}{g('r1',r1,r2)}</defs><path d="M42 118 H214 V226 H42 Z" fill="url(#b1)" {O}/><path d="M106 118 H150 V226 H106 Z" fill="url(#r1)" {O} stroke-width="9"/>
<path d="M128 78 C70 78 54 22 88 20 C112 20 126 50 128 78 C130 50 144 20 168 20 C202 22 186 78 128 78 Z" fill="url(#r1)" {O}/><path d="M28 76 H228 V120 H28 Z" fill="url(#b1)" {O}/><path d="M104 76 H152 V120 H104 Z" fill="url(#r1)" {O} stroke-width="9"/>{shine("M44 92 H88")}'''
def snowcap(y): return f'<path d="M40 {y} C44 {y-26} 70 {y-30} 84 {y-18} C98 {y-34} 128 {y-36} 142 {y-20} C160 {y-34} 190 {y-30} 196 {y-14} C218 {y-18} 226 {y+4} 214 {y+12} C200 {y+22} 190 {y+8} 176 {y+16} C160 {y+28} 146 {y+10} 130 {y+16} C112 {y+26} 100 {y+10} 84 {y+18} C64 {y+26} 36 {y+22} 40 {y} Z" fill="#fff" {O} stroke-width="10"/>'
I={
'glove':glove(),
'power':glove('#ffb12e','#e0590c','#fff3c0','#ffd36b')+f'<polygon points="{star(198,58,54,28,8)}" fill="#ffe94d" stroke="#0e0c16" stroke-width="10" stroke-linejoin="round"/><polygon points="{star(198,58,22,11,8)}" fill="#fff"/>',
'triple':'<g transform="translate(-4 74) scale(.62)">'+glove('#ffca3a','#e8740c')+'</g><g transform="translate(96 74) scale(.62)">'+glove('#4cc3ff','#0f63d0')+'</g><g transform="translate(40 -6) scale(.7)">'+glove()+'</g>',
'lucky':f'<defs>{g("s1","#fff27a","#ff9d14")}</defs><polygon points="{star(128,134,122,58)}" fill="url(#s1)" {O}/><g transform="translate(58 66) scale(.55)">'+glove('#b45cff','#5a14c8')+'</g>',
'cash':f'<defs>{g("c1","#8cff6a","#2bc43c",1,1)}</defs>'+note(48)+note(12)+note(-24),
'luck':clover(),
'shop':f'<defs>{g("k1","#ff5a5a","#c4102c")}{g("k2","#8dff4a","#25b012")}</defs><path d="M84 92 C84 20 172 20 172 92" fill="none" stroke="#0e0c16" stroke-width="32"/><path d="M84 92 C84 20 172 20 172 92" fill="none" stroke="#ffe9b0" stroke-width="11"/><path d="M44 88 H212 L226 232 H30 Z" fill="url(#k1)" {O}/><path d="M36 172 H220 L226 232 H30 Z" fill="url(#k2)" {O} stroke-width="10"/><polygon points="{star(128,168,42,19)}" fill="#ffe14d" {O} stroke-width="9"/>'+snowcap(92),
'index':f'<defs>{g("i1","#ffb13d","#f0690a")}</defs><path d="M52 34 C52 24 60 20 70 20 H204 V226 H70 C56 226 48 218 52 204 Z" fill="url(#i1)" {O}/><path d="M56 206 C56 192 66 188 78 188 H204 V226 H74 C62 226 56 218 56 206 Z" fill="#fff4d8" {O} stroke-width="10"/><path d="M78 24 V186" stroke="#b84a04" stroke-width="9"/><g fill="#fff" {O} stroke-width="8"><ellipse cx="142" cy="132" rx="30" ry="25"/><circle cx="108" cy="98" r="13"/><circle cx="131" cy="80" r="14"/><circle cx="157" cy="81" r="14"/><circle cx="178" cy="100" r="13"/></g>',
'paw':f'<defs>{g("p1","#ffffff","#ffd0e4")}</defs><g fill="url(#p1)" {O}><path d="M128 118 C172 118 208 166 196 200 C186 228 154 214 128 214 C102 214 70 228 60 200 C48 166 84 118 128 118 Z"/><ellipse cx="50" cy="112" rx="25" ry="32" transform="rotate(-24 50 112)"/><ellipse cx="100" cy="64" rx="26" ry="36" transform="rotate(-6 100 64)"/><ellipse cx="156" cy="64" rx="26" ry="36" transform="rotate(6 156 64)"/><ellipse cx="206" cy="112" rx="25" ry="32" transform="rotate(24 206 112)"/></g>',
'gift':gift('#ff5fae','#c01a86','#ffe95c','#ffa70f'),
'pack':gift('#5ad1ff','#1467d8','#ffffff','#c4dcff')+snowcap(80),
'crystal':f'<defs>{g("d1","#e6b0ff","#8a2bf0")}</defs><path d="M128 14 L176 66 L160 204 L128 232 L96 204 L80 66 Z" fill="url(#d1)" {O}/><path d="M72 96 L94 124 L98 206 L62 214 L34 150 Z" fill="#a34bff" {O}/><path d="M184 96 L162 124 L158 206 L194 214 L222 150 Z" fill="#7a22e0" {O}/><path d="M128 20 V226 M82 68 L128 92 L174 68" fill="none" stroke="#fff" stroke-opacity=".5" stroke-width="7"/>',
'crate':f'<defs><radialGradient id="q" cx=".4" cy=".3" r=".8"><stop offset="0" stop-color="#eafcff"/><stop offset=".6" stop-color="#7fd4ff"/><stop offset="1" stop-color="#2f86e8"/></radialGradient>{g("q2","#ff5a5a","#b30f22")}</defs><circle cx="128" cy="108" r="94" fill="url(#q)" {O}/><path d="M50 150 C76 128 96 146 124 140 C156 132 180 150 206 148 C196 184 166 202 128 202 C90 202 58 180 50 150 Z" fill="#fff"/><path d="M128 44 L160 92 H146 L172 132 H138 V150 H118 V132 H84 L110 92 H96 Z" fill="#22b14c" {O} stroke-width="8"/><polygon points="{star(128,44,17,8)}" fill="#ffe14d"/><g fill="#fff"><circle cx="70" cy="92" r="7"/><circle cx="186" cy="80" r="7"/><circle cx="92" cy="56" r="5"/><circle cx="188" cy="122" r="6"/><circle cx="62" cy="124" r="5"/></g><path d="M52 192 H204 L220 238 H36 Z" fill="url(#q2)" {O}/><path d="M46 214 H212" stroke="#ffd84d" stroke-width="10"/>{shine("M56 82 C64 54 84 38 104 32",.85,12)}',
'auto':f'<defs>{g("a1","#7dffb0","#0fae5a")}</defs><g fill="none" stroke-linecap="round"><path d="M56 118 C60 66 112 40 160 62" stroke="#0e0c16" stroke-width="48"/><path d="M200 138 C196 190 144 216 96 194" stroke="#0e0c16" stroke-width="48"/></g><path d="M146 20 L216 72 L140 112 Z" fill="url(#a1)" {O}/><path d="M110 236 L40 184 L116 144 Z" fill="url(#a1)" {O}/><g fill="none" stroke="#3fe08a" stroke-width="24" stroke-linecap="round"><path d="M56 118 C60 66 112 40 156 62"/><path d="M200 138 C196 190 144 216 100 194"/></g>',
'crown':f'<defs>{g("w1","#fff07a","#ff9a0d")}</defs><path d="M34 196 L20 78 L78 122 L128 36 L178 122 L236 78 L222 196 Z" fill="url(#w1)" {O}/><path d="M34 190 H222 V226 H34 Z" fill="#ff9a0d" {O}/><g {O} stroke-width="9"><circle cx="128" cy="160" r="19" fill="#ff3b5c"/><circle cx="74" cy="168" r="13" fill="#45c8ff"/><circle cx="182" cy="168" r="13" fill="#45c8ff"/><circle cx="128" cy="34" r="14" fill="#fff"/></g>',
'rebirth':f'<defs>{g("t1","#fff07a","#ff960a")}</defs><path d="M66 60 C10 50 14 136 82 138 M190 60 C246 50 242 136 174 138" fill="none" stroke="#0e0c16" stroke-width="38"/><path d="M66 60 C10 50 14 136 82 138 M190 60 C246 50 242 136 174 138" fill="none" stroke="#ffb31e" stroke-width="14"/><path d="M58 28 H198 C200 118 176 160 128 164 C80 160 56 118 58 28 Z" fill="url(#t1)" {O}/><path d="M112 160 H144 V196 H112 Z" fill="#ff960a" {O}/><path d="M72 194 H184 V230 H72 Z" fill="#5b2bd0" {O}/><g transform="translate(86 44) scale(.34)">{glove()}</g>',
'settings':f'<defs>{g("e1","#ffffff","#aab6cc")}</defs><polygon points="'+' '.join(f'{128+r*math.cos(math.radians(a)):.0f},{128+r*math.sin(math.radians(a)):.0f}' for k in range(8) for a,r in((k*45-15,108),(k*45+15,108),(k*45+20,82),(k*45+25,82)))+f'" fill="url(#e1)" {O}/><circle cx="128" cy="128" r="36" fill="#4a4a5e" {O}/>',
'potion':f'<defs>{g("o1","#ff9bff","#8a1ff0")}</defs><path d="M102 40 H154 V96 C206 116 222 168 196 206 C176 236 80 236 60 206 C34 168 50 116 102 96 Z" fill="#e2efff" {O}/><path d="M58 146 C90 130 160 164 200 142 C212 168 208 190 192 206 C174 228 82 228 64 206 C48 188 48 166 58 146 Z" fill="url(#o1)"/><g fill="#fff" fill-opacity=".8"><circle cx="104" cy="184" r="12"/><circle cx="146" cy="196" r="8"/><circle cx="152" cy="170" r="6"/></g><path d="M92 18 H164 V48 H92 Z" fill="#b5713a" {O}/>{shine("M76 128 C82 116 92 110 102 106",.9,11)}',
'lock':f'<path d="M76 116 V84 C76 20 180 20 180 84 V116" fill="none" stroke="#0e0c16" stroke-width="44"/><path d="M76 116 V84 C76 20 180 20 180 84 V116" fill="none" stroke="#dfe7f5" stroke-width="19"/><defs>{g("lk","#ffe45c","#ff9d0a")}</defs><path d="M46 108 H210 V228 H46 Z" fill="url(#lk)" {O}/><path d="M128 146 V190" stroke="#0e0c16" stroke-width="22" stroke-linecap="round"/>',
}
BOW=f'''<svg xmlns="http://www.w3.org/2000/svg" width="384" height="256" viewBox="0 0 384 256"><defs>{g('v1','#ff5b5b','#b5081e')}{g('v2','#2fd05c','#0c7a35')}</defs>
{''.join(f'<path d="M192 130 C{192+s*70} 60 {192+s*150} 60 {192+s*184} {112+k*40} C{192+s*140} {128+k*46} {192+s*80} {150+k*30} 192 130 Z" fill="url(#v2)" {O} stroke-width="11"/>' for s in(-1,1) for k in(0,1))}
<path d="M176 128 L112 236 L160 222 L184 246 L200 140 Z M208 128 L272 236 L224 222 L200 246 L184 140 Z" fill="url(#v1)" {O}/><path d="M192 112 C120 20 44 30 48 100 C52 166 130 160 192 124 C254 160 332 166 336 100 C340 30 264 20 192 112 Z" fill="url(#v1)" {O}/><path d="M86 74 C104 66 130 84 150 100 M298 74 C280 66 254 84 234 100" fill="none" stroke="#7d0416" stroke-width="10" stroke-linecap="round"/><path d="M160 84 H224 V150 H160 Z" fill="#ff4a4a" {O} stroke-width="12"/><circle cx="192" cy="117" r="16" fill="#ffd84d" {O} stroke-width="8"/></svg>'''
def cell(x,y,s): return f'<g transform="translate({x} {y}) scale({s})"><path d="M10 10 H118 V118 H10 Z" fill="none" stroke="#000" stroke-opacity=".22" stroke-width="5"/><path d="M40 38 H88 V90" fill="none" stroke="#fff" stroke-opacity=".5" stroke-width="7"/><path d="M40 38 V90 H88" fill="none" stroke="#000" stroke-opacity=".42" stroke-width="8"/></g>'
STUD='<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256">'+''.join(cell(x,y,1) for x in(0,128) for y in(0,128))+'</svg>'
UI='<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128"><path d="M44 40 H84 V88" fill="none" stroke="#fff" stroke-width="8"/><path d="M44 40 V88 H84" fill="none" stroke="#000" stroke-width="8"/></svg>'
S={k:(f'<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 256 256">{v}</svg>',256,256) for k,v in I.items()}
FIST='M72 150 C40 120 44 52 98 34 C150 14 206 32 212 84 C216 124 196 150 170 152 L84 164 Z M88 172 L176 158 L186 214 Q140 236 98 222 Z'
def line(d,c,w=9,o=1): return f'<path d="{d}" fill="none" stroke="{c}" stroke-width="{w}" stroke-opacity="{o}" stroke-linecap="round" stroke-linejoin="round"/>'
def poly(p,c): return f'<polygon points="{p}" fill="{c}"/>'
def hexa(x,y,r): return ' '.join(f'{x+r*math.cos(math.radians(60*i+30)):.0f},{y+r*math.sin(math.radians(60*i+30)):.0f}' for i in range(6))
def spark(x,y,r,c='#fff'): return poly(star(x,y,r,r*.22,4),c)
PAT=[('#ff4545','#b20f20','#ffffff','#cfd8ea',''),
('#ffffff','#bcd4f2','#6cc4ff','#2f86e0',''.join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="#8fc8ff" fill-opacity=".55"/>' for x,y,r in((120,66,13),(170,60,9),(188,98,12),(150,190,10),(112,196,8),(96,72,7)))),
('#ffc93a','#f08a0c','#5a3216','#3a1d0c',''.join(f'<polygon points="{hexa(x,y,21)}" fill="#ffe27a" fill-opacity=".45" stroke="#a85408" stroke-width="6"/>' for x,y in((112,62),(150,62),(188,62),(131,95),(169,95),(120,196),(158,190)))),
('#ff8fc0','#f0357e','#ffffff','#ffd0e4',''.join(line(f'M{x} 20 L{x-60} 240','#ffffff',15,.8) for x in(110,160,210,260))),
('#8fe6ff','#2b8fe8','#f2fdff','#a8e4ff',poly('96,42 124,92 108,30','#fff')+poly('140,30 150,108 172,34','#d6f7ff')+poly('186,46 184,104 208,70','#fff')+poly('110,176 126,222 140,170','#d6f7ff')),
('#2ec45c','#0a7032','#ff4a55','#b30f22',''.join(poly(star(x,y,30,17,4,a),'#0c5a2a') for x,y,a in((130,70,0),(178,72,30)))+''.join(f'<circle cx="{x}" cy="{y}" r="10" fill="#ff3b4c"/>' for x,y in((150,78),(158,62),(166,80),(136,196)))),
('#ffe45e','#f29a08','#fffbe0','#ffd45a',poly(star(152,72,38,16),'#fff6b8')+spark(196,52,20)+spark(110,54,14)+spark(150,196,18)),
('#5a3434','#24100f','#ff9a2a','#ff4a10',line('M84 60 L118 78 L132 50 L160 84 L206 60','#ff7a18',11)+line('M118 78 L112 110','#ffb32e',7)+line('M160 84 L168 118 L200 122','#ff7a18',9)+line('M104 184 L132 202 L172 180','#ffb32e',9)),
('#4d4da8','#1b1b48','#fff04a','#ffb80a',poly('150,28 112,92 142,90 124,136 188,72 154,76 178,28','#ffee3a')+line('M196 90 L184 106 L200 112','#fff7a0',6)+poly('136,170 118,200 134,198 126,222 160,188 142,190 154,168','#ffee3a')),
('#1f4f8c','#0c1c4a','#54ffb8','#18c08a',line('M66 96 C100 40 140 130 216 62','#4dffb4',17,.85)+line('M64 120 C104 70 150 150 214 92','#5ad0ff',13,.8)+line('M80 60 C116 30 160 90 206 44','#b46cff',12,.8)+line('M92 200 C120 172 150 222 184 182','#4dffb4',13,.8)),
('#7a35ee','#2a0c86','#ff86f4','#b42cd8','<circle cx="150" cy="76" r="24" fill="#ff8ae8" fill-opacity=".75"/><ellipse cx="150" cy="76" rx="50" ry="13" fill="none" stroke="#ffd0fa" stroke-width="7" transform="rotate(-20 150 76)"/>'+spark(100,58,17)+spark(196,46,15)+spark(196,112,13)+spark(134,194,19)+spark(168,206,11)),
('#ffffff','#e2e6f6','#ffd83a','#ff9a0a',''.join(line(f'M{70+i*4} {92-i*13} C{110} {30+i*2} {170} {120-i*13} {214} {84-i*13}',c,11,.95) for i,c in enumerate(('#ff4a4a','#ffb62e','#5ee04a','#3aa8ff','#b45cff')))+f'<path d="M116 186 L112 164 L128 176 L140 158 L152 174 L168 160 L166 184 Z" fill="#ffc21a" stroke="#0e0c16" stroke-width="6"/>')]
for i,(a,b,c,d,art) in enumerate(PAT):
    base=glove(a,b,c,d); cut=base.index('<path d="M70 146') # the pattern goes under the thumb
    S[f'glove{i+1}']=(f'<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="22 14 214 226"><defs><clipPath id="k"><path d="{FIST}"/></clipPath></defs>'+base[:cut]+f'<g clip-path="url(#k)">{art}</g><path d="M72 150 C40 120 44 52 98 34 C150 14 206 32 212 84 C216 124 196 150 170 152" fill="none" {O}/><path d="M84 160 L178 145 L182 176 L90 190 Z" fill="url(#gt{(a+b).replace("#","")})" {O}/>'+base[cut:]+(spark(206,40,26)+spark(60,186,17) if i>=4 else '')+'</svg>',512,512)
def tile(back,hi,lo,w): return f'<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512"><rect width="512" height="512" fill="{back}"/>'+''.join(f'<g transform="translate({x} {y})"><path d="M0 0 H256 V256 H0 Z" fill="none" stroke="{lo}" stroke-opacity=".28" stroke-width="5"/><path d="M78 178 V78 H178" fill="none" stroke="{hi}" stroke-width="{w}"/><path d="M178 78 V178 H78" fill="none" stroke="{lo}" stroke-width="{w}"/></g>' for x in(0,256) for y in(0,256))+'</svg>'
S['studmap']=(tile('#efefef','#ffffff','#a6a6a6',12),512,512)
S.update(bow=(BOW,384,256),studui=(UI,128,128))
if __name__=='__main__':
    import tempfile
    d=tempfile.mkdtemp()
    for k,(svg,w,h) in S.items():
        if k=='crate': continue # the egg picture is rendered by petart.py
        open(f'{d}/{k}.html','w').write(f'<body style="margin:0;background:transparent">{svg}')
        subprocess.run(['google-chrome','--headless','--no-sandbox','--disable-gpu','--hide-scrollbars','--default-background-color=00000000',f'--window-size={w},{h}',f'--screenshot={os.path.abspath("assets/art")}/{k}.png',f'file://{d}/{k}.html'],capture_output=True)
    # Normal map for the stud material: raised squares with bevelled edges.
    import numpy as np; from PIL import Image, ImageFilter
    h=Image.new('L',(512,512),90)
    for x in(0,256):
        for y in(0,256): h.paste(210,(x+78,y+78,x+178,y+178))
    h=np.asarray(h.filter(ImageFilter.GaussianBlur(5)),float)/255; gx=(np.roll(h,-1,1)-np.roll(h,1,1))*7; gy=(np.roll(h,-1,0)-np.roll(h,1,0))*7; n=np.stack([-gx,gy,np.ones_like(h)],-1); n/=np.linalg.norm(n,axis=-1,keepdims=True)
    Image.fromarray(((n*.5+.5)*255).astype(np.uint8)).save('assets/art/studnormal.png')
    print(len(os.listdir('assets/art')),'pictures')
