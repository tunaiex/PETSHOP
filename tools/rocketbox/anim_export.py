import bpy, sys, pickle, bmesh
from mathutils import Quaternion
G=sys.argv[1]
bpy.ops.wm.open_mainfile(filepath=f'/home/claude/work/rb/P_{G}.blend')
for o in list(bpy.data.objects):
    if o.type!='ARMATURE': bpy.data.objects.remove(o)
P=[o for o in bpy.data.objects if o.type=='ARMATURE'][0]; P.name='Bip01'
d=pickle.load(open(f'/home/claude/work/rb/anim_{G}.pkl','rb'))
# skin için küçük üçgen
me=bpy.data.meshes.new('bos'); bm=bmesh.new()
v=[bm.verts.new(p) for p in ((0,0,0),(0.001,0,0),(0,0.001,0))]; bm.faces.new(v); bm.to_mesh(me); bm.free()
ob=bpy.data.objects.new('bos',me); bpy.context.scene.collection.objects.link(ob); ob.parent=P
vg=ob.vertex_groups.new(name='Bip01 Pelvis'); vg.add([0,1,2],1.0,'REPLACE')
md=ob.modifiers.new('a','ARMATURE'); md.object=P
P.animation_data_create()
for act in list(bpy.data.actions): bpy.data.actions.remove(act)
for a in d['anims']:
    act=bpy.data.actions.new(a['name']); act.use_fake_user=True
    P.animation_data.action=act
    for b,keys in a['rot'].items():
        pb=P.pose.bones[b]; pb.rotation_mode='QUATERNION'
        prev=None
        for f,q in keys:
            q=Quaternion(q)
            if prev is not None and prev.dot(q)<0: q=-q
            prev=q
            pb.rotation_quaternion=q; pb.keyframe_insert('rotation_quaternion',frame=f+1)
    root=P.pose.bones[a['root']]
    for f,l in a['loc']:
        root.location=l; root.keyframe_insert('location',frame=f+1)
    # doğrusal ara değer
    for lay in act.layers:
        for st in lay.strips:
            for cb in st.channelbags:
                for fc in cb.fcurves:
                    for k in fc.keyframe_points: k.interpolation='LINEAR'
    tr=P.animation_data.nla_tracks.new(); tr.name=a['name']; tr.strips.new(a['name'],1,act); tr.mute=True
P.animation_data.action=None
for pb in P.pose.bones: pb.rotation_quaternion=(1,0,0,0); pb.location=(0,0,0)
bpy.ops.export_scene.gltf(filepath=f'/home/claude/work/rb/godot/rb_anim_{G}.glb',export_format='GLB',export_animations=True,export_animation_mode='ACTIONS',export_force_sampling=False,export_skins=True,export_morph=False,export_materials='NONE',export_reset_pose_bones=True)
import os; print('ANIM',G,os.path.getsize(f'/home/claude/work/rb/godot/rb_anim_{G}.glb')//1024,'KB')
