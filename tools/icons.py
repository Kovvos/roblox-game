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
def sv(w,h,b): return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">{b}</svg>',w,h)
OO='stroke="#0e0c16" stroke-width="9" stroke-linejoin="round" stroke-linecap="round"'
def sh(d,fill,o=OO): return f'<path d="{d}" fill="{fill}" {o}/>'
def spikes(n,cx,cy,r,R,w,a0,a1,fill): # pointed things round an arc
    out=''
    for k in range(n):
        a=math.radians(a0+(a1-a0)*k/max(1,n-1)); q=R if k%2==0 else R*.84
        out+=sh(f'M{cx+r*math.cos(a-w):.0f} {cy+r*math.sin(a-w):.0f} L{cx+q*math.cos(a):.0f} {cy+q*math.sin(a):.0f} L{cx+r*math.cos(a+w):.0f} {cy+r*math.sin(a+w):.0f} Z',fill)
    return out
def flame(x,y,h,w,c): return f'M{x-w} {y} C{x-w*1.3} {y-h*.45} {x-w*.1} {y-h*.5} {x-w*.25} {y-h} C{x+w*.9} {y-h*.72} {x+w*1.35} {y-h*.35} {x+w} {y} Z'
def fire(items): return ''.join(sh(flame(x,y,h,w,0),c) for x,y,h,w,c in items)
def bolt(x,y,s,a,c='#ffe92e'): return f'<g transform="translate({x} {y}) rotate({a}) scale({s})">'+sh('M6 -46 L-22 6 L-4 4 L-12 46 L22 -10 L3 -8 L18 -46 Z',c)+'</g>'
def wing(s,a,b): return f'<g transform="translate({128-s*52} 104) scale({-s} 1)">'+''.join(sh(f'M0 {k*13} C{34-k*3} {-46+k*16} {74-k*9} {-50+k*17} {96-k*13} {-58+k*25} C{88-k*12} {-20+k*19} {52-k*7} {14+k*12} 0 {20+k*13} Z',a if k%2==0 else b) for k in range(3))+'</g>'
def leaf(x,y,a,s=1): return f'<g transform="translate({x} {y}) rotate({a}) scale({s})">'+sh('M0 0 C10 -14 4 -18 18 -26 C16 -36 26 -36 28 -48 C40 -40 40 -30 52 -30 C46 -18 54 -14 48 -4 C36 -2 34 8 20 4 C14 10 6 6 0 0 Z','#1f9a45')+'<path d="M6 -3 L40 -34" stroke="#8dffa0" stroke-width="5" stroke-linecap="round"/></g>'
def ball(x,y,r,a,b,k): return f'<defs><radialGradient id="{k}" cx=".35" cy=".3" r=".8"><stop offset="0" stop-color="{a}"/><stop offset="1" stop-color="{b}"/></radialGradient></defs><circle cx="{x}" cy="{y}" r="{r}" fill="url(#{k})" {OO}/>'
def arc(c,w,half): # one half of a ring round the whole glove
    d='M24 150 A112 34 -18 0 1 236 82' if half=='back' else 'M24 150 A112 34 -18 0 0 236 82'
    return f'<path d="{d}" fill="none" stroke="#0e0c16" stroke-width="{w+11}" stroke-linecap="round"/><path d="{d}" fill="none" stroke="{c}" stroke-width="{w}" stroke-linecap="round"/>'
CANE=lambda x,y,a:f'<g transform="translate({x} {y}) rotate({a})"><path d="M0 70 V-40 C0 -78 44 -78 44 -42" fill="none" stroke="#0e0c16" stroke-width="27" stroke-linecap="round"/><path d="M0 70 V-40 C0 -78 44 -78 44 -42" fill="none" stroke="#fff" stroke-width="16" stroke-linecap="round"/><path d="M0 70 V-40 C0 -78 44 -78 44 -42" fill="none" stroke="#ff2f55" stroke-width="16" stroke-dasharray="12 13"/></g>'
BACK={4:CANE(70,150,-32)+CANE(182,140,26),5:spikes(6,136,92,70,128,.25,-160,2,'#c8f6ff'),6:leaf(70,70,-120,1.1)+leaf(190,60,10,1.1)+leaf(186,110,50,.9),
7:spikes(9,134,96,70,124,.2,-185,15,'#ffd21f'),8:fire([(62,120,100,26,'#ff2d00'),(206,122,104,26,'#ff2d00'),(96,76,92,28,'#ff5a00'),(174,74,98,28,'#ff5a00'),(134,70,104,26,'#ff9a10'),(112,66,58,15,'#ffe04a'),(160,66,60,15,'#ffe04a')]),
9:bolt(52,84,1.05,-52)+bolt(214,60,1.1,42)+bolt(134,6,.86,2)+bolt(214,150,.72,104),
10:''.join(f'<path d="M{20+k*6} {170-k*26} C{70} {60-k*22} {170} {110-k*26} {238-k*5} {28-k*8+k*k*3}" fill="none" stroke="#0e0c16" stroke-width="31" stroke-linecap="round"/><path d="M{20+k*6} {170-k*26} C{70} {60-k*22} {170} {110-k*26} {238-k*5} {28-k*8+k*k*3}" fill="none" stroke="{c}" stroke-width="20" stroke-linecap="round"/>' for k,c in enumerate(('#b46cff','#46b8ff','#3dffb0'))),
11:arc('#ff9af6',13,'back')+ball(44,44,19,'#9ff4ff','#1a7be0','b1'),12:wing(1,'#fff','#ffe59a')+wing(-1,'#fff','#ffe59a')}
CROWN='M84 40 L76 -6 L104 16 L130 -16 L156 14 L184 -10 L180 36 Q132 22 84 40 Z'
FRONT={2:sh('M62 74 C64 46 82 32 102 28 C148 12 200 30 212 74 C206 88 194 72 186 84 C178 98 166 72 154 82 C142 94 134 70 122 80 C110 92 102 76 92 84 C80 94 64 92 62 74 Z','#ffffff')+'<path d="M84 60 C100 42 130 34 156 38" fill="none" stroke="#c3e4ff" stroke-width="9" stroke-linecap="round"/>',
3:sh('M68 62 C90 26 176 14 208 62 C214 78 204 100 198 84 C194 72 184 76 182 92 C180 112 166 110 166 90 C164 76 152 74 148 84 C144 96 134 94 132 82 C128 68 112 72 108 84 C102 98 92 94 92 80 C88 70 66 80 68 62 Z','#ffb000')+'<path d="M92 52 C116 36 150 32 176 44" fill="none" stroke="#fff0a0" stroke-width="10" stroke-linecap="round"/>',
5:sh('M118 70 L134 26 L150 66 L142 88 L126 90 Z','#eafcff')+sh('M152 76 L176 40 L182 80 L166 96 Z','#aef0ff')+sh('M92 80 L96 50 L116 78 L108 94 Z','#aef0ff'),
6:''.join(ball(x,y,15,'#ff9a9a','#d8102c',f'h{k}') for k,(x,y) in enumerate(((142,60),(164,46),(168,72)))),7:sh('M'+' L'.join(star(150,70,38,17).split())+' Z','#fff3b0'),
11:arc('#ff9af6',13,'front')+ball(150,66,24,'#ffd0ff','#a21fe0','b2')+ball(226,122,13,'#fff6a8','#ff9a10','b3'),12:sh(CROWN,'#ffc81f')+''.join(ball(x,y,8,'#fff','#ff3d6e',f'j{k}') for k,(x,y) in enumerate(((104,20),(131,10),(160,18))))+'<path d="M94 30 Q132 14 172 27" fill="none" stroke="#fff6bf" stroke-width="6" stroke-linecap="round"/>'}
for i,(a,b,c,d,art) in enumerate(PAT):
    n=i+1; base=glove(a,b,c,d); cut=base.index('<path d="M70 146') # the pattern goes under the thumb
    shade='<path d="M60 130 C100 168 180 160 214 96 L220 170 L60 176 Z" fill="#12022e" fill-opacity=".26"/><path d="M196 44 C212 70 208 112 184 138" fill="none" stroke="#fff" stroke-opacity=".34" stroke-width="9" stroke-linecap="round"/><ellipse cx="96" cy="70" rx="13" ry="23" transform="rotate(38 96 70)" fill="#fff" fill-opacity=".62"/><circle cx="120" cy="45" r="6.5" fill="#fff" fill-opacity=".7"/>'
    thumb='<path d="M52 112 C56 102 66 98 74 101" fill="none" stroke="#fff" stroke-opacity=".7" stroke-width="8" stroke-linecap="round"/><path d="M78 150 C98 140 102 128 124 124" fill="none" stroke="#12022e" stroke-opacity=".28" stroke-width="10" stroke-linecap="round"/>'
    cuff='<path d="M92 170 L176 156" stroke="#fff" stroke-opacity=".6" stroke-width="6" stroke-linecap="round"/><path d="M98 212 Q140 226 182 206 L180 192 Q140 210 95 198 Z" fill="#12022e" fill-opacity=".25"/>'
    stars=spark(222,30,22)+spark(44,182,15)+spark(214,186,12) if n>=4 else ''
    S[f'glove{n}']=(f'<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="-6 -34 272 272"><defs><clipPath id="k"><path d="{FIST}"/></clipPath></defs><g transform="rotate({8 if n<12 else 0} 130 120) translate(130 108) scale({.84 if n==12 else .9 if n in(5,9,10) else 1}) translate(-130 -108)">{BACK.get(n,"")}'+base[:cut]+f'<g clip-path="url(#k)">{art}{shade}</g><path d="M72 150 C40 120 44 52 98 34 C150 14 206 32 212 84 C216 124 196 150 170 152" fill="none" {O}/><path d="M84 160 L178 145 L182 176 L90 190 Z" fill="url(#gt{(a+b).replace("#","")})" {O}/>'+FRONT.get(n,'')+base[cut:]+thumb+cuff+'</g>'+stars+'</svg>',512,512)
# A plain clover that the game tints gold or teal, and a soft glow.
S['clover']=(f'<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="20 20 216 216"><path d="M132 130 C140 176 160 204 186 226" fill="none" stroke="#222" stroke-width="32" stroke-linecap="round"/><path d="M132 130 C140 176 160 204 186 226" fill="none" stroke="#ddd" stroke-width="12" stroke-linecap="round"/>'+''.join(f'<g transform="rotate({a} 128 124)"><path d="M128 122 C88 118 66 86 82 60 C96 40 122 46 128 66 C134 46 160 40 174 60 C190 86 168 118 128 122 Z" fill="#f2f2f2" stroke="#222" stroke-width="13"/></g>' for a in(20,110,200,290))+'</svg>',128,128)
S['glow']=sv(256,256,'<defs><radialGradient id="r"><stop offset="0" stop-color="#fff"/><stop offset=".35" stop-color="#fff" stop-opacity=".6"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient></defs><circle cx="128" cy="128" r="128" fill="url(#r)"/>')
S['burst']=sv(512,768,''.join(f'<path d="M256 340 L{256+900*math.cos(k/12*math.pi*2-.1):.0f} {340+900*math.sin(k/12*math.pi*2-.1):.0f} L{256+900*math.cos(k/12*math.pi*2+.1):.0f} {340+900*math.sin(k/12*math.pi*2+.1):.0f} Z" fill="#fff" fill-opacity=".2"/>' for k in range(12)))
S['vignette']=sv(512,320,'<defs><radialGradient id="r" gradientTransform="translate(.5 .5) scale(1.05 1) translate(-.5 -.5)"><stop offset=".3" stop-color="#000" stop-opacity="0"/><stop offset=".62" stop-color="#000" stop-opacity=".66"/><stop offset="1" stop-color="#000" stop-opacity=".94"/></radialGradient></defs><rect width="512" height="320" fill="url(#r)"/>')
def rush():
    import random; R=random.Random(4); out=''
    for k in range(70):
        a=R.random()*math.tau; r0=R.uniform(150,230); w=R.uniform(.002,.011); c=R.choice(('#000','#555','#888'))
        out+=f'<path d="M{400+r0*1.1*math.cos(a):.0f} {250+r0*math.sin(a):.0f} L{400+700*math.cos(a-w):.0f} {250+700*math.sin(a-w):.0f} L{400+700*math.cos(a+w):.0f} {250+700*math.sin(a+w):.0f} Z" fill="{c}"/>'
    return out
S['rush']=sv(800,500,rush())
S.update(bow=(BOW,384,256),studui=(UI,128,128))
# Slot-machine frames for the luck reels: a curved dark barrel behind, and a metal frame with glass over it.
def reel(hi,mid,lo,cap): return sv(224,560,f"""<defs>{g('m',hi,lo)}<linearGradient id="v" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#05050a" stop-opacity=".96"/><stop offset=".28" stop-color="#05050a" stop-opacity=".5"/><stop offset=".42" stop-color="#05050a" stop-opacity="0"/><stop offset=".58" stop-color="#05050a" stop-opacity="0"/><stop offset=".72" stop-color="#05050a" stop-opacity=".5"/><stop offset="1" stop-color="#05050a" stop-opacity=".96"/></linearGradient></defs>
<rect x="28" y="28" width="168" height="504" rx="34" fill="url(#v)"/><rect x="40" y="62" width="9" height="436" rx="4.5" fill="#fff" fill-opacity=".3"/>
<rect x="19" y="19" width="186" height="522" rx="42" fill="none" stroke="#0b0b12" stroke-width="34"/><rect x="19" y="19" width="186" height="522" rx="42" fill="none" stroke="url(#m)" stroke-width="23"/><rect x="25" y="25" width="174" height="510" rx="37" fill="none" stroke="{hi}" stroke-width="5"/><rect x="32" y="32" width="160" height="496" rx="31" fill="none" stroke="#0b0b12" stroke-width="5"/>{cap}""")
rivet=''.join(f'<circle cx="112" cy="{y}" r="8" fill="#ffb13c" stroke="#3b1c00" stroke-width="5"/>' for y in(19,541))
gem=''.join(f'<path d="M112 {y-21} L133 {y} L112 {y+21} L91 {y} Z" fill="#6ff5e4" stroke="#06302e" stroke-width="6"/><path d="M112 {y-14} L126 {y} L112 {y} L99 {y} Z" fill="#dffffb"/>' for y in(24,536))
S['reel1']=reel('#ffe2a0','#ffa63c','#b85a0a',rivet); S['reel2']=reel('#d8fffa','#43d9c8','#128a80',gem)
S['barrel']=sv(224,560,f'<defs>{g("b","#14141c","#14141c")}<linearGradient id="c" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#08080e"/><stop offset=".38" stop-color="#3a3a46"/><stop offset=".5" stop-color="#8a8a98"/><stop offset=".62" stop-color="#3a3a46"/><stop offset="1" stop-color="#08080e"/></linearGradient></defs><rect x="28" y="28" width="168" height="504" rx="34" fill="url(#c)" fill-opacity=".9"/>'+''.join(f'<path d="M30 {y} H194" stroke="#000" stroke-opacity=".3" stroke-width="3"/>' for y in(125,215,345,435)))
S['arrow']=sv(128,96,'<path d="M10 48 L62 10 V32 H116 V64 H62 V86 Z" fill="#ff3b42" stroke="#1a0508" stroke-width="10" stroke-linejoin="round"/><path d="M30 44 L54 27 V41 H106" fill="none" stroke="#ffb0ac" stroke-width="7" stroke-linejoin="round"/>')
S['beams']=sv(512,512,'<defs><radialGradient id="r"><stop offset="0" stop-color="#fff" stop-opacity=".95"/><stop offset=".45" stop-color="#fff" stop-opacity=".4"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient></defs>'+''.join(f'<path d="M256 256 L{256+250*math.cos(a-w):.0f} {256+250*math.sin(a-w):.0f} L{256+250*math.cos(a+w):.0f} {256+250*math.sin(a+w):.0f} Z" fill="url(#r)"/>' for a,w in((i/14*math.tau,.13 if i%2 else .07) for i in range(14))))
S['star4']=sv(128,128,f'<polygon points="{star(64,64,62,13,4)}" fill="#fff"/>')
S['hand']=sv(128,128,'<circle cx="64" cy="64" r="62" fill="#000" fill-opacity=".45"/><path d="M40 34 a16 16 0 1 1 26 8" fill="none" stroke="#fff" stroke-width="5" stroke-linecap="round"/><path d="M47 34 c0-9 13-9 13 0 v26 l26 7 c8 2 10 7 9 14 l-5 24 h-34 l-20-26 c-5-7 4-14 10-8 l1 1 Z" fill="#fff"/>')
S['punch']=sv(512,512,f"""<defs><radialGradient id="p" cx=".5" cy=".3" r=".8"><stop offset="0" stop-color="#ff5a55"/><stop offset=".55" stop-color="#e01f28"/><stop offset="1" stop-color="#8d0814"/></radialGradient>{g('q','#ffffff','#ffffff')}</defs><circle cx="256" cy="256" r="246" fill="#2a0408"/><circle cx="256" cy="256" r="228" fill="#a30d1a"/><circle cx="256" cy="256" r="210" fill="url(#p)" stroke="#5c0610" stroke-width="6"/><ellipse cx="256" cy="140" rx="150" ry="72" fill="#fff" fill-opacity=".2"/>""")
if __name__=='__main__':
    import tempfile
    d=tempfile.mkdtemp()
    for k,(svg,w,h) in S.items():
        if sys.argv[1:] and k not in sys.argv[1:]: continue
        if k=='crate': continue # the egg picture is rendered by petart.py
        open(f'{d}/{k}.html','w').write(f'<body style="margin:0;background:transparent">{svg}')
        subprocess.run(['google-chrome','--headless','--no-sandbox','--disable-gpu','--hide-scrollbars','--default-background-color=00000000',f'--window-size={w},{h}',f'--screenshot={os.path.abspath("assets/art")}/{k}.png',f'file://{d}/{k}.html'],capture_output=True)
    # The stud material: a soft L on two sides of every stud, and only a whisper of height.
    import numpy as np; from PIL import Image, ImageFilter; from studs import stud
    a=np.tile(stud(256,0),(2,2)); k=.93*(1+np.where(a>0,a*.35,a*.62)); Image.fromarray(np.clip(np.stack([k*255]*3,-1),0,255).astype(np.uint8)).save('assets/art/studmap.png')
    h=Image.new('L',(512,512),110)
    for x in(0,256):
        for y in(0,256): h.paste(170,(x+52,y+52,x+204,y+204))
    h=np.asarray(h.filter(ImageFilter.GaussianBlur(5)),float)/255; gx=(np.roll(h,-1,1)-np.roll(h,1,1))*3; gy=(np.roll(h,-1,0)-np.roll(h,1,0))*3; n=np.stack([-gx,gy,np.ones_like(h)],-1); n/=np.linalg.norm(n,axis=-1,keepdims=True)
    Image.fromarray(((n*.5+.5)*255).astype(np.uint8)).save('assets/art/studnormal.png')
    print(len(os.listdir('assets/art')),'pictures')
