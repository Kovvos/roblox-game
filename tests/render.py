"""Preview renders with Blender: python3 tests/render.py world.json out.png px,py,pz lx,ly,lz [fov] [night]
A scene file carries its own camera: python3 tests/render.py scene.json out.png scene scene [70] [night]"""
import bpy, os, sys, json, numpy as np, math, mathutils
src,out,eye,look=sys.argv[1:5]; fov=float(sys.argv[5]) if len(sys.argv)>5 else 70; night='night' in sys.argv
bpy.ops.wm.read_factory_settings(use_empty=True); S=bpy.context.scene
d=json.load(open(src)); C=np.array([[1,0,0],[0,0,-1],[0,1,0.]])
lin=lambda c:tuple(((x+.055)/1.055)**2.4 if x>.04045 else x/12.92 for x in c)
cube=np.array([[x,y,z] for x in(-.5,.5) for y in(-.5,.5) for z in(-.5,.5)]); cf=[(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)]
import trimesh
sp=trimesh.creation.icosphere(2,.5); cy=trimesh.creation.cylinder(.5,1,sections=24); cyv=cy.vertices[:,[2,0,1]]
geo={'box':(cube,cf),'ball':(sp.vertices,sp.faces.tolist()),'disc':(cyv,cy.faces.tolist())}
B={}
for p in d['parts']:
    key=('n' if p['n'] else 'v' if p.get('v') else 's',round(p['t'],1)); V,F,K=B.setdefault(key,([],[],[]))
    g,f=geo[p['k']]; m=np.array(p['m']); w=(np.array(g)*p['s'])@m[3:].reshape(3,3).T+m[:3]; o=sum(len(x) for x in V); V.append(w@C.T); F+= [tuple(i+o for i in q) for q in f]; K+=[lin(p['c'])]*len(f)
def mat(n,neon,t,studs=False):
    M=bpy.data.materials.new(n); M.use_nodes=True; T=M.node_tree; b=T.nodes['Principled BSDF']; a=T.nodes.new('ShaderNodeVertexColor'); a.layer_name='C'
    T.links.new(a.outputs[0],b.inputs['Base Color']); b.inputs['Roughness'].default_value=.6; b.inputs['Alpha'].default_value=1-t
    if studs: # the stud material, projected from every side like Roblox does
        g=T.nodes.new('ShaderNodeNewGeometry'); v=T.nodes.new('ShaderNodeVectorMath'); v.operation='SCALE'; v.inputs[3].default_value=1/4; im=T.nodes.new('ShaderNodeTexImage'); im.image=bpy.data.images.load(os.path.abspath('assets/art/studmap.png')); im.projection='BOX'; mx=T.nodes.new('ShaderNodeVectorMath'); mx.operation='MULTIPLY'
        T.links.new(g.outputs['Position'],v.inputs[0]); T.links.new(v.outputs[0],im.inputs[0]); T.links.new(a.outputs[0],mx.inputs[0]); T.links.new(im.outputs[0],mx.inputs[1]); T.links.new(mx.outputs[0],b.inputs['Base Color'])
        bp=T.nodes.new('ShaderNodeBump'); bp.inputs['Strength'].default_value=.25; T.links.new(im.outputs[0],bp.inputs['Height']); T.links.new(bp.outputs[0],b.inputs['Normal'])
    if neon: T.links.new(a.outputs[0],b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value=2.2
    return M
for (n,t),(V,F,K) in B.items():
    me=bpy.data.meshes.new('m'); me.from_pydata(np.concatenate(V).tolist(),[],F); ca=me.color_attributes.new('C','FLOAT_COLOR','CORNER')
    cols=np.concatenate([np.tile([*k,1.],(len(f),1)) for f,k in zip(F,K)]); ca.data.foreach_set('color',cols.ravel()); me.materials.append(mat('x',n=='n',t,n=='v')); S.collection.objects.link(bpy.data.objects.new('m',me))
for p in d.get('pictures',[]): # glowing pictures that lie on the floor
    if not os.path.exists(p['i']): continue
    m=np.array(p['m']); w=(np.array([[-.5,0,-.5],[.5,0,-.5],[.5,0,.5],[-.5,0,.5]])*[p['s'][0],0,p['s'][1]])@m[3:].reshape(3,3).T+m[:3]; me=bpy.data.meshes.new('pic'); me.from_pydata((w@C.T).tolist(),[],[(0,1,2,3)]); uv=me.uv_layers.new(); uv.data.foreach_set('uv',[0,1,1,1,1,0,0,0])
    M=bpy.data.materials.new('pic'); M.use_nodes=True; T=M.node_tree; im=T.nodes.new('ShaderNodeTexImage'); im.image=bpy.data.images.load(os.path.abspath(p['i'])); e=T.nodes.new('ShaderNodeEmission'); e.inputs[0].default_value=(*lin(p['c']),1); e.inputs[1].default_value=1.3; tr=T.nodes.new('ShaderNodeBsdfTransparent'); mx=T.nodes.new('ShaderNodeMixShader'); k=T.nodes.new('ShaderNodeMath'); k.operation='MULTIPLY'; k.inputs[1].default_value=1-p['t']
    T.links.new(im.outputs[1],k.inputs[0]); T.links.new(k.outputs[0],mx.inputs[0]); T.links.new(tr.outputs[0],mx.inputs[1]); T.links.new(e.outputs[0],mx.inputs[2]); T.links.new(mx.outputs[0],T.nodes['Material Output'].inputs[0]); me.materials.append(M); S.collection.objects.link(bpy.data.objects.new('pic',me))
cache={}
for m in d['models']:
    if m['id'] not in cache:
        before=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=next(p for p in (f"{r}/{m['id']}.glb" for r in ('assets/models',os.environ.get('MODELS','../kovvos/roblox-game/assets/models'))) if os.path.exists(p))); obs=[o for o in bpy.data.objects if o not in before]
        cache[m['id']]=[(o.data,o.matrix_world.copy()) for o in obs if o.type=='MESH']
        for o in obs: bpy.data.objects.remove(o)
        for me,_ in cache[m['id']]:
            for M in me.materials:
                b=M.node_tree.nodes.get('Principled BSDF')
                if '_ink' in M.name: # Roblox hides back faces, which is what makes the outline work
                    T=M.node_tree; g=T.nodes.new('ShaderNodeNewGeometry'); t=T.nodes.new('ShaderNodeBsdfTransparent'); e=T.nodes.new('ShaderNodeEmission'); e.inputs[0].default_value=(.004,.003,.008,1); mx=T.nodes.new('ShaderNodeMixShader')
                    lp=T.nodes.new('ShaderNodeLightPath'); mth=T.nodes.new('ShaderNodeMath'); mth.operation='SUBTRACT'; mth.inputs[0].default_value=1; T.links.new(lp.outputs['Is Camera Ray'],mth.inputs[1]); mxx=T.nodes.new('ShaderNodeMath'); mxx.operation='MAXIMUM'; T.links.new(g.outputs['Backfacing'],mxx.inputs[0]); T.links.new(mth.outputs[0],mxx.inputs[1])
                    T.links.new(mxx.outputs[0],mx.inputs[0]); T.links.new(e.outputs[0],mx.inputs[1]); T.links.new(t.outputs[0],mx.inputs[2]); T.links.new(mx.outputs[0],T.nodes['Material Output'].inputs[0]); continue
                if b and M.name.split('.')[0]!='palette': b.inputs['Emission Color'].default_value=b.inputs['Base Color'].default_value; b.inputs['Emission Strength'].default_value=.55
    a=np.array(m['m']); R=C@a[3:].reshape(3,3)@C.T; W=mathutils.Matrix.Translation(C@a[:3])@mathutils.Matrix(R.tolist()).to_4x4()@mathutils.Matrix.Scale(m['s'],4)
    pose={k:mathutils.Matrix.Translation(C@np.array(q[:3]))@mathutils.Matrix((C@np.array(q[3:]).reshape(3,3)@C.T).tolist()).to_4x4()@mathutils.Matrix.Scale(m['s'],4) for k,q in (m.get('tags') or {}).items()}
    for me,mw in cache[m['id']]:
        nm=me.name.split('.')[0]; ro=nm.split('_')[-1]
        if m.get('mu') and ro not in('face','ink'):
            co,gl,na=m['mu']; key=(me.name,na); 
            if key not in cache:
                me2=me.copy(); M=bpy.data.materials.new('mu'); M.use_nodes=True; b=M.node_tree.nodes['Principled BSDF']; c=co if ro=='solid' else [x+(y-x)*.42 for x,y in zip(co,gl)] if ro=='accent' else [x*.7+y*.3 for x,y in zip([(((v)**(1/2.4))*1.055-.055) if v>.0031308 else v*12.92 for v in me.materials[0].node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value[:3]],gl)]
                if na=='Rainbow' and ro in('solid','accent'): import colorsys; c=colorsys.hsv_to_rgb(({'M':0,'H':.12,'FL':.55,'FR':.62,'BL':.72,'BR':.8,'T':.35,'WL':.45,'WR':.45}.get(nm.split('_')[0],0)+(.14 if ro=='accent' else 0))%1,.75,1)
                b.inputs['Base Color'].default_value=(*lin(c),1); b.inputs['Roughness'].default_value=.8
                if ro in('solid','accent'):
                    import re as _re; ct=_re.search(r'\t%s = \{ move = "\w+", coat = "(\w+)"'%m['id'],open('src/shared/Shapes.luau').read()); ct=ct.group(1) if ct else 'fur'; T=M.node_tree; tc=T.nodes.new('ShaderNodeTexCoord'); sc=T.nodes.new('ShaderNodeVectorMath'); sc.operation='SCALE'; sc.inputs[3].default_value=m['s']/5; im=T.nodes.new('ShaderNodeTexImage'); im.image=bpy.data.images.load(os.path.abspath(f'assets/art/coat_{ct}.png')); im.projection='BOX'; mx=T.nodes.new('ShaderNodeVectorMath'); mx.operation='MULTIPLY'; mx.inputs[0].default_value=lin(c)
                    T.links.new(tc.outputs['Object'],sc.inputs[0]); T.links.new(sc.outputs[0],im.inputs[0]); T.links.new(im.outputs[0],mx.inputs[1]); T.links.new(mx.outputs[0],b.inputs['Base Color'])
                if ro not in('solid','accent'): b.inputs['Emission Color'].default_value=(*lin(c),1); b.inputs['Emission Strength'].default_value=.6
                me2.materials.clear(); me2.materials.append(M); cache[key]=me2
            me=cache[key]
        o=bpy.data.objects.new('p',me); o.matrix_world=pose.get(nm.split('_')[0],W)@mw; S.collection.objects.link(o)
P=lambda s:mathutils.Vector(C@np.array([float(x) for x in s.split(',')]))
cam=bpy.data.cameras.new('c'); cam.sensor_fit='VERTICAL'; cam.angle=math.radians(fov); cam.clip_end=5000; o=bpy.data.objects.new('c',cam); 
if eye!='scene': o.location=P(eye); o.rotation_euler=(P(look)-P(eye)).to_track_quat('-Z','Y').to_euler()
S.collection.objects.link(o); S.camera=o
if eye=='scene':
    m=np.array(d['cam']); R=C@m[3:].reshape(3,3); o.matrix_world=mathutils.Matrix.Translation(C@m[:3])@mathutils.Matrix(R.tolist()).to_4x4(); cam.angle=math.radians(d['fov'])
sun=bpy.data.lights.new('s','SUN'); sun.use_shadow=False; sun.energy=1.0 if night else 2.5; sun.angle=.02; o=bpy.data.objects.new('s',sun); o.rotation_euler=(.7,.35,.4); S.collection.objects.link(o)
S.world=bpy.data.worlds.new('w'); S.world.use_nodes=True; bg=S.world.node_tree.nodes['Background']; bg.inputs[0].default_value=(.03,.02,.16,1) if night else (.03,.13,.85,1); bg.inputs[1].default_value=1.0
# The camera sees the sky, but the light on things is even and nearly white, as the game's ambient is.
T=S.world.node_tree; lp=T.nodes.new('ShaderNodeLightPath'); a=T.nodes.new('ShaderNodeBackground'); a.inputs[0].default_value=(.42,.38,.72,1) if night else (.62,.61,.68,1); a.inputs[1].default_value=.8; mx=T.nodes.new('ShaderNodeMixShader'); T.links.new(lp.outputs['Is Camera Ray'],mx.inputs[0]); T.links.new(a.outputs[0],mx.inputs[1]); T.links.new(bg.outputs[0],mx.inputs[2]); T.links.new(mx.outputs[0],T.nodes['World Output'].inputs[0])
S.render.engine='CYCLES'; S.cycles.samples=12; S.cycles.use_denoising=True; S.cycles.max_bounces=3; S.cycles.transparent_max_bounces=24; S.view_settings.view_transform='Standard'; S.render.resolution_x=1180; S.render.resolution_y=760; S.render.filepath=out; bpy.ops.render.render(write_still=True)

if eye=='scene' and d.get('labels'): # floating words, drawn flat over the picture (nothing hides them)
    from PIL import Image,ImageDraw,ImageFont
    im=Image.open(out).convert('RGB'); m=np.array(d['cam']); R=m[3:].reshape(3,3); f=380/math.tan(math.radians(d['fov'])/2); g=ImageDraw.Draw(im); font=next(p for p in ['/usr/share/fonts/truetype/google-fonts/ofl/montserrat/Montserrat[wght].ttf']+sorted(__import__('glob').glob('/usr/share/fonts/**/*.ttf',recursive=True)) if os.path.exists(p))
    heavy=lambda F: F.set_variation_by_axes([900]) if '[wght]' in font else None
    for l in sorted(d['labels'],key=lambda l:-np.linalg.norm(np.array(l['p'])-m[:3])):
        q=(np.array(l['p'])-m[:3])@R
        if q[2]>-4 or (l['flat'] and l['r'][0]<0): continue
        k=f/-q[2]; h=l['h']*k*.8; x,y=590+(q[0]+l['x'])*k,380-(q[1]+l['y'])*k
        if h<5 or not -200<x<1380: continue
        F=ImageFont.truetype(font,int(h)); heavy(F); w=F.getlength(l['t'])
        if w>l['w']*k: F=ImageFont.truetype(font,max(4,int(h*l['w']*k/w))); heavy(F)
        g.text((x,y),l['t'],font=F,fill=tuple(l['c']),anchor='mm',stroke_width=max(1,int(F.size*.09)),stroke_fill=(12,10,20))
    im.save(out)
