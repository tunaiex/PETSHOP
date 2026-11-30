# Ürün raflarını dükkânın sıcak havasına uydurur (parke, ceviz küpeşte, krem duvar):
#  - beyaz boyalı gövde -> açık ceviz ahşap, petrol mavisi şerit -> koyu ceviz,
#    domates kırmızısı süpürgelik -> koyu ahşap, delikli pano -> krem
#  - ahşap yüzlere kutu izdüşümüyle UV (sadece dokusuz yüzler değişir, diğer UV'ler korunur)
#  - metal raf tablaları fırçalanmış çelik olarak kalır, hafif sıcak ton
# Çalıştırma: python3 -I tools/blender/raf_sicak.py <ceviz.jpg> <girdi.glb> <çıktı.glb> [...]
import bpy, bmesh, sys
args = sys.argv[sys.argv.index("--") + 1:]
WOOD = args[0]
pairs = list(zip(args[1::2], args[2::2]))
UV_M = 0.6      # doku 0,6 m'yi kaplar

def wood_mat(name, image, rough):
    """Önceden tonlanmış ahşap dokusu (glTF'e doğrudan çıkar)"""
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    t = m.node_tree.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(image)
    m.node_tree.links.new(t.outputs["Color"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = rough
    return m

for src, out in pairs:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=src)
    import os
    d = os.path.dirname(WOOD)
    light = wood_mat("Acik ceviz", os.path.join(d, "raf_ceviz_acik.jpg"), 0.5)
    dark = wood_mat("Koyu ceviz", os.path.join(d, "raf_ceviz_koyu.jpg"), 0.45)
    plinth = wood_mat("Supurgelik", os.path.join(d, "raf_supurgelik.jpg"), 0.55)
    cream = bpy.data.materials.new("Krem"); cream.use_nodes = True
    cb = cream.node_tree.nodes["Principled BSDF"]; cb.inputs["Base Color"].default_value = (0.9, 0.84, 0.72, 1); cb.inputs["Roughness"].default_value = 0.7
    for o in bpy.context.scene.objects:
        if o.type != 'MESH':
            continue
        me = o.data
        repl = {}
        for i, m in enumerate(me.materials):
            if m is None:
                continue
            n = m.name.lower()
            if "off-white" in n or "powder" in n:
                repl[i] = light
            elif "petrol" in n or "trim" in n or "header" in n or "rails" in n:
                repl[i] = dark
            elif "kick" in n or "red" in n:
                repl[i] = plinth
            elif "yellow" in n or "promotion" in n:
                repl[i] = cream
            elif "pegboard" in n:
                repl[i] = cream
            elif "steel" in n or "dark recess" in n:
                repl[i] = dark
        for i, nm in repl.items():
            me.materials[i] = nm
        if not me.uv_layers:
            me.uv_layers.new(name="UVMap")
        bm = bmesh.new(); bm.from_mesh(me)
        uv = bm.loops.layers.uv.active
        wood_idx = {i for i, m in repl.items() if m in (light, dark, plinth)}
        mw = o.matrix_world
        for f in bm.faces:
            if f.material_index not in wood_idx:
                continue
            nrm = f.normal
            ax = max(range(3), key=lambda k: abs(nrm[k]))
            for lp in f.loops:
                c = mw @ lp.vert.co
                if ax == 0:
                    u, v = c.y, c.z
                elif ax == 1:
                    u, v = c.x, c.z
                else:
                    u, v = c.x, c.y
                lp[uv].uv = (u / UV_M, v / UV_M)
        bm.to_mesh(me); bm.free()
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', use_selection=True, export_yup=True)
    print("OK", out)
