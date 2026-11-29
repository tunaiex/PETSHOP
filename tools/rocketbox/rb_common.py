import bpy, os, math
from mathutils import Vector, Matrix, Quaternion
RA='/home/claude/microsoft/microsoft-rocketbox/Assets/Avatars/'
def load_avatar(rel):
    nm=rel.split('/')[-1]; d=RA+rel
    before=set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=f'{d}/Export/{nm}.fbx')
    new=[o for o in bpy.data.objects if o not in before]
    arm=[o for o in new if o.type=='ARMATURE'][0]
    meshes=[o for o in new if o.type=='MESH']
    for o in new:
        if o.type not in ('ARMATURE','MESH'): bpy.data.objects.remove(o)
    arm.animation_data_clear()
    for b in arm.data.bones:
        if b.name.startswith('Bip02'): b.name='Bip01'+b.name[5:]
    for img in bpy.data.images:
        fn=os.path.basename(img.filepath); p=f'{d}/Textures/{fn}'
        if os.path.exists(p) and img.filepath!=p: img.filepath=p; img.reload()
        if 'normal' in fn: img.colorspace_settings.name='Non-Color'
    for m in meshes:
        wm=m.matrix_world.copy(); m.parent=None; m.matrix_world=wm
    bpy.ops.object.select_all(action='DESELECT')
    for o in [arm]+meshes: o.select_set(True)
    bpy.context.view_layer.objects.active=arm
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    for m in meshes:
        m.parent=arm
        for md in m.modifiers:
            if md.type=='ARMATURE': md.object=arm
    for pb in arm.pose.bones: pb.rotation_mode='QUATERNION'
    return arm, meshes

def M(l): return Matrix(l)
def interp(keys,t):  # keys [(frame,val)], t seconds
    f=t*30
    if f<=keys[0][0]: return keys[0][1]
    for (f0,v0),(f1,v1) in zip(keys,keys[1:]):
        if f<=f1:
            u=(f-f0)/(f1-f0) if f1>f0 else 0
            if len(v0)==4: return tuple(Quaternion(v0).slerp(Quaternion(v1),u))
            return tuple(a+(b-a)*u for a,b in zip(v0,v1))
    return keys[-1][1]

def pose_godot_like(arm, pdata, anim, t):
    """Godot'nun yapacağı gibi: mutlak yerel dönüş (P) avatara uygulanır; kök konumu boy oranıyla ölçeklenir."""
    Prest=pdata['P_rest']
    for b in arm.data.bones:
        if b.name not in anim['rot']: continue
        pb=arm.pose.bones[b.name]
        RAl=(b.parent.matrix_local.inverted()@b.matrix_local) if b.parent else b.matrix_local.copy()
        RPl=M(Prest[b.name][1])
        q=Quaternion(interp(anim['rot'][b.name],t))
        Lp=RPl@ (q.to_matrix().to_4x4())
        rot=RAl.to_quaternion().inverted()@Lp.to_quaternion()
        pb.rotation_quaternion=rot
        if b.parent is None:
            loc=Vector(interp(anim['loc'],t))
            LpT=RPl.to_translation()+RPl.to_3x3()@loc
            tP=RPl.to_translation(); tA=RAl.to_translation()
            ratio=tA.z/tP.z
            pos=tA+(LpT-tP)*ratio
            pb.location=RAl.to_3x3().inverted()@(pos-tA)
        else:
            pb.location=(0,0,0)
