import bpy, sys, os
sys.path.insert(0,'/home/claude/work'); from rb_common import *
from PIL import Image
OUT='/home/claude/work/rb/godot/'; os.makedirs(OUT,exist_ok=True)
lines=[l.split() for l in open('/home/claude/work/secim.txt') if l.strip()]
counts={}; manifest=[]
only=sys.argv[1:] 
for rel,g,role in lines:
    key=(role,g) if role not in('kasiyer','bakimci') else (role,)
    counts[key]=counts.get(key,0)+1
    name=f'{role}_{g}' if len(key)==1 else f'{role}_{g}_{counts[key]:02d}'
    if only and name not in only: continue
    bpy.ops.wm.read_factory_settings(use_empty=True)
    arm,meshes=load_avatar(rel)
    tmp=f'/home/claude/work/rb/tex_{name}'; os.makedirs(tmp,exist_ok=True)
    for m in meshes:
        for mat in m.data.materials:
            nt=mat.node_tree; imgs=[n.image for n in nt.nodes if n.type=='TEX_IMAGE' and n.image]
            col=[i for i in imgs if 'color' in os.path.basename(i.filepath)]
            nor=[i for i in imgs if 'normal' in os.path.basename(i.filepath)]
            for n in list(nt.nodes): nt.nodes.remove(n)
            out=nt.nodes.new('ShaderNodeOutputMaterial'); b=nt.nodes.new('ShaderNodeBsdfPrincipled')
            nt.links.new(b.outputs[0],out.inputs[0]); b.inputs['Roughness'].default_value=0.7
            if 'Specular IOR Level' in b.inputs: b.inputs['Specular IOR Level'].default_value=0.3
            opac='opacity' in mat.name
            if col:
                src=bpy.path.abspath(col[0].filepath); im=Image.open(src)
                size=1024
                fn=f"{tmp}/{name}_{mat.name.split('_')[-1]}.{'png' if opac else 'jpg'}"
                im=im.convert('RGBA' if opac else 'RGB').resize((size,size),Image.LANCZOS)
                im.save(fn,quality=88) if not opac else im.save(fn,optimize=True)
                t=nt.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(fn)
                nt.links.new(t.outputs['Color'],b.inputs['Base Color'])
                if opac:
                    nt.links.new(t.outputs['Alpha'],b.inputs['Alpha'])
                    mat.surface_render_method='DITHERED'
            if nor and not opac:
                src=bpy.path.abspath(nor[0].filepath); im=Image.open(src).convert('RGB').resize((512,512),Image.LANCZOS)
                fn=f"{tmp}/{name}_{mat.name.split('_')[-1]}_n.jpg"; im.save(fn,quality=90)
                t=nt.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(fn); t.image.colorspace_settings.name='Non-Color'
                nm=nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(t.outputs['Color'],nm.inputs['Color']); nt.links.new(nm.outputs['Normal'],b.inputs['Normal'])
    arm.name='Bip01'
    for m in meshes: m.name=name+'_mesh'
    bpy.ops.export_scene.gltf(filepath=OUT+name+'.glb',export_format='GLB',export_animations=False,export_skins=True,export_morph=False,export_image_format='AUTO',export_jpeg_quality=88)
    h=max((arm.matrix_world@b.head_local).z for b in arm.data.bones)
    manifest.append((name,g,role,rel,round(h,3)))
    print('OUT',name,os.path.getsize(OUT+name+'.glb')//1024,'KB')
import json; json.dump(manifest,open(OUT+'manifest.json','w'),indent=0)
