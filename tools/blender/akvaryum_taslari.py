# Kullanıcının Akvaryum.blend tasarımındaki aşınmış dere taşlarını oyuna hazırlar:
# yüksek poligonlu taş -> ~900 üçgen, akıllı UV, prosedürel malzemesinden renk dokusu ve
# yüksek poligondan normal haritası pişirilir (Cycles). Orijin taban ortası, GLB çıkar.
# Çalıştırma: python3 -I tools/blender/akvaryum_taslari.py <Akvaryum.blend> <çıktı_klasörü>
import bpy, sys, os
SRC, OUT = sys.argv[-2], sys.argv[-1]
ROCKS = [("Aşınmış dere taşı", "aegean_tasi_1"), ("Aşınmış dere taşı.003", "aegean_tasi_2"),
         ("Aşınmış dere taşı.006", "aegean_tasi_3"), ("Aşınmış dere taşı.004", "aegean_tasi_4")]
RES = 512
os.makedirs(OUT, exist_ok=True)

for src_name, out_name in ROCKS:
    bpy.ops.wm.open_mainfile(filepath=SRC)
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    sc.cycles.device = 'CPU'
    sc.cycles.samples = 8
    hi = bpy.data.objects[src_name]
    # diğer her şeyi sil
    for o in list(sc.objects):
        if o != hi:
            bpy.data.objects.remove(o, do_unlink=True)
    bpy.context.view_layer.objects.active = hi
    hi.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    lo = hi.copy(); lo.data = hi.data.copy(); lo.name = out_name
    sc.collection.objects.link(lo)
    d = lo.modifiers.new("d", "DECIMATE"); d.ratio = min(1.0, 900 / max(1, len(lo.data.polygons) * 2))
    bpy.ops.object.select_all(action='DESELECT')
    lo.select_set(True); bpy.context.view_layer.objects.active = lo
    bpy.ops.object.modifier_apply(modifier="d")
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.02)
    bpy.ops.object.mode_set(mode='OBJECT')
    # Pişirme hedefi: yeni malzeme, renk görüntüsü
    src_mat = hi.data.materials[0]
    col_img = bpy.data.images.new(out_name + "_color", RES, RES)
    nrm_img = bpy.data.images.new(out_name + "_normal", RES, RES)
    nrm_img.colorspace_settings.name = 'Non-Color'
    m = src_mat.copy(); lo.data.materials.clear(); lo.data.materials.append(m)
    nt = m.node_tree
    tex = nt.nodes.new("ShaderNodeTexImage"); tex.image = col_img; nt.nodes.active = tex
    # 1) Renk: Principled'ın Base Color girdisini emisyona bağla, EMIT pişir
    bsdf = [n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'][0]
    out = [n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL'][0]
    emit = nt.nodes.new("ShaderNodeEmission")
    if bsdf.inputs["Base Color"].is_linked:
        nt.links.new(bsdf.inputs["Base Color"].links[0].from_socket, emit.inputs["Color"])
    else:
        emit.inputs["Color"].default_value = bsdf.inputs["Base Color"].default_value
    keep = out.inputs["Surface"].links[0].from_socket
    nt.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    bpy.ops.object.bake(type='EMIT', margin=4)
    col_img.filepath_raw = os.path.join(OUT, out_name + "_color.png"); col_img.file_format = 'PNG'; col_img.save()
    nt.links.new(keep, out.inputs["Surface"])
    # 2) Normal: yüksek poligondan düşüğe
    tex.image = nrm_img; nt.nodes.active = tex
    bpy.ops.object.select_all(action='DESELECT')
    hi.select_set(True); lo.select_set(True); bpy.context.view_layer.objects.active = lo
    sc.render.bake.use_selected_to_active = True
    sc.render.bake.cage_extrusion = 0.06
    bpy.ops.object.bake(type='NORMAL', margin=4)
    nrm_img.filepath_raw = os.path.join(OUT, out_name + "_normal.png"); nrm_img.file_format = 'PNG'; nrm_img.save()
    # Oyun malzemesi: sadece dokular
    gm = bpy.data.materials.new(out_name); gm.use_nodes = True
    g = gm.node_tree; gb = g.nodes["Principled BSDF"]
    tc = g.nodes.new("ShaderNodeTexImage"); tc.image = bpy.data.images.load(os.path.join(OUT, out_name + "_color.png"))
    tn = g.nodes.new("ShaderNodeTexImage"); tn.image = bpy.data.images.load(os.path.join(OUT, out_name + "_normal.png"))
    tn.image.colorspace_settings.name = 'Non-Color'
    nm = g.nodes.new("ShaderNodeNormalMap")
    g.links.new(tc.outputs["Color"], gb.inputs["Base Color"])
    g.links.new(tn.outputs["Color"], nm.inputs["Color"]); g.links.new(nm.outputs["Normal"], gb.inputs["Normal"])
    gb.inputs["Roughness"].default_value = 0.88
    lo.data.materials.clear(); lo.data.materials.append(gm)
    # Orijin: taban ortası
    bpy.data.objects.remove(hi, do_unlink=True)
    import mathutils
    bb = [lo.matrix_world @ mathutils.Vector(c) for c in lo.bound_box]
    cx = sum(v.x for v in bb) / 8; cy = sum(v.y for v in bb) / 8; mz = min(v.z for v in bb)
    for v in lo.data.vertices:
        v.co -= mathutils.Vector((cx, cy, mz)) - lo.location
    lo.location = (0, 0, 0)
    bpy.ops.object.select_all(action='DESELECT'); lo.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, out_name + ".glb"), export_format='GLB', use_selection=True, export_yup=True, export_apply=True)
    print("OK", out_name, len(lo.data.polygons))
