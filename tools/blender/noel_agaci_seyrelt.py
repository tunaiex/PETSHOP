import bpy, bmesh, sys, random, numpy as np
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=sys.argv[-3])
keep=float(sys.argv[-2]); out=sys.argv[-1]
o=[o for o in bpy.context.scene.objects if o.type=='MESH'][0]
bpy.context.view_layer.objects.active=o; o.select_set(True)
bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
me=o.data
# Ada (loose part) etiketleri: union-find, numpy ile
nv=len(me.vertices)
parent=np.arange(nv)
def find(a):
    while parent[a]!=a:
        parent[a]=parent[parent[a]]; a=parent[a]
    return a
ev=np.zeros(len(me.edges)*2,dtype=np.int64); me.edges.foreach_get("vertices",ev); ev=ev.reshape(-1,2)
# vektörel union-find: tekrarlı min yayılımı
lab=np.arange(nv)
for it in range(200):
    a=lab[ev[:,0]]; b=lab[ev[:,1]]; m=np.minimum(a,b)
    new=lab.copy(); np.minimum.at(new,ev[:,0],m); np.minimum.at(new,ev[:,1],m)
    new=new[new]
    if np.array_equal(new,lab): break
    lab=new
print("iter",it)
fl=np.zeros(len(me.polygons),dtype=np.int64)
# her yüzün ilk köşesi
ls=np.zeros(len(me.polygons),dtype=np.int64); me.polygons.foreach_get("loop_start",ls)
lv=np.zeros(len(me.loops),dtype=np.int64); me.loops.foreach_get("vertex_index",lv)
fl=lab[lv[ls]]
ids,counts=np.unique(fl,return_counts=True)
print("islands",len(ids),"max",counts.max(),"median",np.median(counts))
rng=np.random.default_rng(3)
big=set(ids[counts>200].tolist())
keepset=set(ids[(counts<=200)&(rng.random(len(ids))<keep)].tolist())|big
mask=np.array([l not in keepset for l in fl])
bm=bmesh.new(); bm.from_mesh(me); bm.faces.ensure_lookup_table()
dele=[bm.faces[i] for i in np.nonzero(mask)[0]]
bmesh.ops.delete(bm,geom=dele,context='FACES')
bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS')
# Kalan küçük adaları (iğne kümeleri) büyüt: seyrelen yoğunluğu telafi et
grow=float(sys.argv[-5]) if len(sys.argv)>6 else 1.0
if grow>1.0:
    bm.verts.ensure_lookup_table()
    isl={}
    for f in bm.faces:
        r=lab[f.verts[0].index] if False else None
    # yüzlerden adaları yeniden bul (bm üzerinde)
    import collections
    seen=set()
    for f in bm.faces:
        if f.index in seen: continue
        stack=[f]; comp=[]
        while stack:
            g=stack.pop()
            if g.index in seen: continue
            seen.add(g.index); comp.append(g)
            for e in g.edges:
                for h in e.link_faces:
                    if h.index not in seen: stack.append(h)
        if len(comp)<=200:
            vs=set(v for g in comp for v in g.verts)
            c=sum((v.co for v in vs), vs.__iter__().__next__().co*0)/len(vs)
            for v in vs: v.co=c+(v.co-c)*grow
bm.to_mesh(me); bm.free()
print("TRIS after thin",sum(len(p.vertices)-2 for p in me.polygons))
d=o.modifiers.new("d","DECIMATE"); d.ratio=float(sys.argv[-4]) if len(sys.argv)>5 else 0.5
bpy.ops.object.modifier_apply(modifier="d")
print("TRIS final",sum(len(p.vertices)-2 for p in me.polygons))
# İç dolgu: koyu yeşil, gürültülü koni katmanları (iğneler arası boşluklar kara delik gibi görünmesin)
from mathutils import Vector, noise
bb=[o.matrix_world@Vector(c) for c in o.bound_box]
lo=Vector([min(v[i] for v in bb) for i in range(3)]); hi=Vector([max(v[i] for v in bb) for i in range(3)])
H=hi.z-lo.z; R=max(hi.x-lo.x, hi.y-lo.y)*0.5
cx=(lo.x+hi.x)/2; cy=(lo.y+hi.y)/2
inner=bpy.data.materials.new("IcDolgu"); inner.use_nodes=True
ib=inner.node_tree.nodes["Principled BSDF"]; ib.inputs["Base Color"].default_value=(0.008,0.03,0.012,1); ib.inputs["Roughness"].default_value=0.9
bm=bmesh.new()
for z0,z1,r in [(0.14,0.55,0.4),(0.38,0.78,0.3),(0.6,0.94,0.17)]:
    res=bmesh.ops.create_cone(bm,cap_ends=False,segments=16,radius1=R*r,radius2=0.02,depth=H*(z1-z0))
    for v in res["verts"]:
        v.co.z+=lo.z+H*(z0+z1)/2
        v.co.x+=cx; v.co.y+=cy
        n=noise.noise(v.co*2.0)
        v.co.x+= (v.co.x-cx)*0.15*n; v.co.y+=(v.co.y-cy)*0.15*n
m2=bpy.data.meshes.new("dolgu"); bm.to_mesh(m2); bm.free(); m2.materials.append(inner)
o2=bpy.data.objects.new("dolgu",m2); bpy.context.scene.collection.objects.link(o2)
print("BB", tuple(lo), tuple(hi))
bpy.ops.wm.save_as_mainfile(filepath=out)
