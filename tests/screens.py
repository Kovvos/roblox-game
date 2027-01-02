"""Turns build/screens.json into pictures: python3 tests/screens.py [name ...]   Uses build/bg_NAME.png behind a screen when it exists."""
import json,sys,os,hashlib,html,subprocess,numpy as np
from PIL import Image,ImageDraw
D=json.load(open(os.environ.get('SCREENS','build/screens.json'))); W,H=D['w'],D['h']; want=sys.argv[1:]; os.makedirs('build/vp',exist_ok=True)
css=lambda c,a=1:f'rgba({c[0]},{c[1]},{c[2]},{a:.3f})'
u=lambda s,o:f'calc({s*100:.3f}% + {o:.1f}px)'
FS=[((0,1,3,2),(-1,0,0)),((4,6,7,5),(1,0,0)),((0,4,5,1),(0,-1,0)),((2,3,7,6),(0,1,0)),((0,2,6,4),(0,0,-1)),((1,5,7,3),(0,0,1))]
CU=np.array([[x,y,z] for x in(-.5,.5) for y in(-.5,.5) for z in(-.5,.5)])
import trimesh
SP=trimesh.creation.icosphere(2,.5); CY=trimesh.creation.cylinder(.5,1,sections=16); CV=CY.vertices[:,[2,0,1]]
def vp(n):
    key=hashlib.md5(json.dumps([n['parts'],n['cam'],n['dark']]).encode()).hexdigest()[:12]; path=f'build/vp/{key}.png'
    if os.path.exists(path): return path
    S=360; im=Image.new('RGBA',(S,S)); d=ImageDraw.Draw(im); cam=np.array(n['cam']); R=cam[3:].reshape(3,3); fo=S/2/np.tan(np.radians(15)); L=np.array([.45,.75,-.5]); polys=[]
    for p in n['parts']:
        m=np.array(p['m']); Q=m[3:].reshape(3,3)
        if p['k']=='box': V,F=CU,[(f,Q@np.array(nn)) for f,nn in FS]
        else:
            T=(SP.vertices,SP.faces) if p['k']=='ball' else (CV,CY.faces); V=T[0]; F=None
        w=(V*p['s'])@Q.T+m[:3]
        if F is None:
            F=[]
            for f in T[1]:
                a,b,c=w[f]; nn=np.cross(b-a,c-a); l=np.linalg.norm(nn); ce=(a+b+c)/3-m[:3]; nn=nn/l if l else nn; F.append((f,nn if nn@ce>0 else -nn))
        c=(w-cam[:3])@R; z=-c[:,2]
        for f,nn in F:
            ctr=w[list(f)].mean(0)
            if nn@(cam[:3]-ctr)<=0: continue
            s=.68+.36*max(0,nn@L); col=(0,0,0) if n['dark'] else tuple(int(min(255,x*s)) for x in p['c']); polys.append((z[list(f)].mean(),[(S/2+c[i][0]*fo/z[i],S/2-c[i][1]*fo/z[i]) for i in f],col))
    for _,pt,col in sorted(polys,key=lambda t:-t[0]): d.polygon(pt,fill=(*col,255))
    im.save(path); return path
def grad(g,alpha=1):
    st=[]
    for i in range(21):
        t=i/20; ks=g['stops']; a=next(j for j in range(len(ks)-1) if t<=ks[j+1][0]+1e-6); x,y=ks[a],ks[a+1]; q=(t-x[0])/max(1e-6,y[0]-x[0]); c=[x[1][k]+(y[1][k]-x[1][k])*q for k in range(3)]; o=1
        if g.get('fade'):
            ks=g['fade']; a=next(j for j in range(len(ks)-1) if t<=ks[j+1][0]+1e-6); x,y=ks[a],ks[a+1]; q=(t-x[0])/max(1e-6,y[0]-x[0]); o=1-(x[1]+(y[1]-x[1])*q)
        st.append(f'{css(c,o*alpha)} {t*100:.0f}%')
    return f'linear-gradient({g["rot"]+90}deg,{",".join(st)})'
def tinting(path,c): # pictures take on their ImageColor3, as in the game
    if not c or c==[255,255,255] or c==[0,0,0]: return path
    out=f'build/vp/{os.path.basename(path)[:-4]}_{c[0]}_{c[1]}_{c[2]}.png'
    if not os.path.exists(out):
        a=np.asarray(Image.open(path).convert('RGBA')).astype(float); a[...,:3]*=np.array(c)/255; Image.fromarray(a.astype(np.uint8)).save(out)
    return os.path.abspath(out)
def tinted(g,c): return dict(g,stops=[(t,[a*b/255 for a,b in zip(q,c)]) for t,q in g["stops"]])
def node(n,flow=None,cell=None):
    k={c['class']:c for c in n['kids']}; kids=[c for c in n['kids'] if 'size' in c]; s=[]
    if n['class']=='ScreenGui': return ''.join(node(c) for c in kids)
    w,h=(cell[0:2],cell[2:4]) if cell else (n['size'][:2],n['size'][2:]); 
    s+= [f'width:{"max-content" if n.get("autox") else u(*w)}',f'height:{u(*h)}']+([f'min-width:{u(*w)}'] if n.get('autox') else [])
    tr=[]
    if flow: s+=['position:relative','flex:none',f'order:{n["order"]}']
    else: s+=['position:absolute',f'left:{u(*n["pos"][:2])}',f'top:{u(*n["pos"][2:])}']; tr.append(f'translate({-n["anchor"][0]*100}%,{-n["anchor"][1]*100}%)')
    if n['rot']: tr.append(f'rotate({n["rot"]}deg)')
    if 'UIScale' in k: tr.append(f'scale({k["UIScale"]["s"]})')
    if tr: s.append('transform:'+' '.join(tr))
    if 'UIScale' in k: s.append(f'transform-origin:{n["anchor"][0]*100}% {n["anchor"][1]*100}%')
    s.append(f'z-index:{n["z"]}')
    if n['clip'] or n['class']=='ScrollingFrame': s.append('overflow:hidden')
    c=k.get('UICorner'); 
    if c: s.append(f'border-radius:{"9999px" if c["rs"] else str(c["r"])+"px"}')
    if n['bgt']<1: s.append('background:'+(grad(k['UIGradient'],1-n['bgt']) if 'UIGradient' in k else css(n['bg'],1-n['bgt'])))
    st=[x for x in n['kids'] if x['class']=='UIStroke' and not x['onText']]
    if st: s.append('box-shadow:'+','.join(f'0 0 0 {x["w"]}px {css(x["c"])}' for x in st))
    inner=''
    if n.get('text'):
        t=html.escape(n['text'].replace('\ue002','R$')).replace('\n','<br>'); ts=n['ts']; al={'Left':'flex-start','Right':'flex-end'}.get(n['align'],'center')
        if n['scaled']: ts=30
        f=f"position:absolute;inset:0;display:flex;align-items:center;justify-content:{al};text-align:{ {'flex-start':'left','flex-end':'right'}.get(al,'center')};white-space:{'normal' if n['wrap'] else 'nowrap'};font:{'italic ' if n['italic'] else ''}900 {ts}px/{1.05} {'Fredoka One' if n['round'] else 'Montserrat'};opacity:{1-n['tt']}"
        q=next((x for x in n['kids'] if x['class']=='UIStroke' and x['onText']),None)
        if q: inner+=f'<div style="{f};color:{css(q["c"])};-webkit-text-stroke:{q["w"]*2}px {css(q["c"])}"><span>{t}</span></div>'
        inner+=f'<div style="{f};color:{css(n["tc"])}"><span style="'+(f'background:{grad(tinted(k["UIGradient"],n["tc"]))};-webkit-background-clip:text;color:transparent' if 'UIGradient' in k else '')+f'">{t}</span></div>'
        if n.get('autox'): inner+=f'<div style="{f};position:static;visibility:hidden">{t}</div>'
    if n.get('image'):
        im=tinting(os.path.abspath(n['image']),n.get('tint')); inner+=f'<div style="position:absolute;inset:0;border-radius:inherit;background:url({im}) {"" if 0 else "center/"}{str(n["tile"])+"px repeat" if n.get("tile") else ("100% 100% no-repeat" if n.get("stretch") else "contain no-repeat")};opacity:{1-n["it"]};filter:{"brightness(0)" if n.get("shadow") else "none"}"></div>'
    if n['class']=='ViewportFrame': inner+=f'<div style="position:absolute;inset:0;background:url({os.path.abspath(vp(n))}) center/contain no-repeat"></div>'
    pad=k.get('UIPadding',{'p':[0,0]})['p']; L,G=k.get('UIListLayout'),k.get('UIGridLayout')
    J={'Left':'flex-start','Right':'flex-end','Top':'flex-start','Bottom':'flex-end','Center':'center'}
    if L: inner+=f'<div style="position:absolute;inset:{pad[1]}px {pad[0]}px;display:flex;flex-direction:{"row" if L["h"] else "column"};gap:{L["gap"]}px;'+(f'justify-content:{J[L["al"]]};align-items:{J[L["va"]]}' if L['h'] else f'align-items:{J[L["al"]]};justify-content:{J[L["va"]]}')+'">'+''.join(node(x,1) for x in kids)+'</div>'
    elif G: inner+=f'<div style="position:absolute;inset:{pad[1]}px {pad[0]}px;display:flex;flex-wrap:wrap;align-content:flex-start;gap:{G["gapg"][1]}px;justify-content:{"center" if G["al"]=="Center" else "flex-start"}">'+''.join(node(x,1,G['cell']) for x in kids)+'</div>'
    else: inner+=''.join(node(x) for x in kids)
    return f'<div data-n="{html.escape(n["name"])}" style="{";".join(s)}">{inner}</div>'
for s in D['shots']:
    if want and s['name'] not in want: continue
    bg=f'build/bg_{s["name"]}.png'; b=f'url({os.path.abspath(bg)}) center/cover' if os.path.exists(bg) else 'linear-gradient(#3a6fd8,#8fc6ff 55%,#1fd02c 56%,#12a51e)'
    open('build/s.html','w').write(f'<meta charset="utf8"><body style="margin:0;width:{W}px;height:{H}px;overflow:hidden;position:relative;background:{b}">'+''.join(node(t) for t in s['tree'] if t))
    subprocess.run(['google-chrome','--headless','--no-sandbox','--disable-gpu','--hide-scrollbars','--allow-file-access-from-files',f'--window-size={W},{H}',f'--screenshot={os.path.abspath("build")}/{os.environ.get("PREFIX","shot")}_{s["name"]}.png','file://'+os.path.abspath('build/s.html')],capture_output=True); print(s['name'],end=' ',flush=True)
