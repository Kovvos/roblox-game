"""Renders a clean icon of every animal and glove with Blender: python3 tools/petart.py   (writes assets/art/pet_ID.png)"""
import bpy, os, sys, json, math, glob, mathutils, numpy as np
bpy.ops.wm.read_factory_settings(use_empty=True); S=bpy.context.scene
S.render.engine='CYCLES'; S.cycles.samples=20; S.cycles.use_denoising=True; S.cycles.max_bounces=2; S.cycles.transparent_max_bounces=24; S.render.film_transparent=True; S.view_settings.view_transform='Standard'; S.render.resolution_x=S.render.resolution_y=256
S.world=bpy.data.worlds.new('w'); S.world.use_nodes=True; S.world.node_tree.nodes['Background'].inputs[0].default_value=(1,1,1,1); S.world.node_tree.nodes['Background'].inputs[1].default_value=.62
sun=bpy.data.objects.new('s',bpy.data.lights.new('s','SUN')); sun.data.energy=2.6; sun.rotation_euler=(.75,.1,-.5); S.collection.objects.link(sun)
cam=bpy.data.cameras.new('c'); cam.type='ORTHO'; C=bpy.data.objects.new('c',cam); S.collection.objects.link(C); S.camera=C
def ink(M):
    T=M.node_tree; g=T.nodes.new('ShaderNodeNewGeometry'); t=T.nodes.new('ShaderNodeBsdfTransparent'); e=T.nodes.new('ShaderNodeEmission'); e.inputs[0].default_value=(.004,.003,.008,1); m=T.nodes.new('ShaderNodeMixShader'); lp=T.nodes.new('ShaderNodeLightPath'); a=T.nodes.new('ShaderNodeMath'); a.operation='SUBTRACT'; a.inputs[0].default_value=1; b=T.nodes.new('ShaderNodeMath'); b.operation='MAXIMUM'
    T.links.new(lp.outputs['Is Camera Ray'],a.inputs[1]); T.links.new(g.outputs['Backfacing'],b.inputs[0]); T.links.new(a.outputs[0],b.inputs[1]); T.links.new(b.outputs[0],m.inputs[0]); T.links.new(e.outputs[0],m.inputs[1]); T.links.new(t.outputs[0],m.inputs[2]); T.links.new(m.outputs[0],T.nodes['Material Output'].inputs[0])
only=sys.argv[1:]
for f in sorted(glob.glob('assets/models/*.glb')):
    k=os.path.basename(f)[:-4]
    if not (k.startswith('z') or k in ('boss3','egg')) or (only and k not in only): continue
    old=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=f); new=[o for o in bpy.data.objects if o not in old]; P=[]
    for o in new:
        if o.type!='MESH': continue
        P+= [o.matrix_world@v.co for v in o.data.vertices]
        for M in o.data.materials:
            if '_ink' in M.name: ink(M)
            elif not M.name.startswith('palette'):
                b=M.node_tree.nodes['Principled BSDF']; b.inputs['Emission Color'].default_value=b.inputs['Base Color'].default_value; b.inputs['Emission Strength'].default_value=.9
    d=mathutils.Vector((.62,1,.34)).normalized() # animals look toward +Y here
    q=d.to_track_quat('Z','Y'); R=q.to_matrix().transposed(); L=np.array([R@p for p in P]); lo,hi=L.min(0),L.max(0); mid=q.to_matrix()@mathutils.Vector((lo+hi)/2); cam.ortho_scale=max(hi[0]-lo[0],hi[1]-lo[1])*1.08; C.rotation_euler=q.to_euler(); C.location=mid+d*60; cam.clip_end=200
    S.render.filepath=os.path.abspath('assets/art/crate.png' if k=='egg' else f'assets/art/pet_{k}.png'); bpy.ops.render.render(write_still=True)
    for o in new: bpy.data.objects.remove(o)
