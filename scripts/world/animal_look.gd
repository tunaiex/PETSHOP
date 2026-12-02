class_name AnimalLook
extends RefCounted
## Bütün hayvan modellerine (kullanıcının gönderdiği dosyalara dokunmadan) yükleme anında gerçekçi yüzey:
##  - Hiçbir hayvan metal değildir: glTF'te metal değeri boş bırakılınca 1 sayılır (chihuahua, corgi
##    oyunda krom gibi görünüyordu). Hepsinde metal 0.
##  - Tüy/kuş tüyü: yüksek pürüzlülük + yumuşak kenar ışığı (rim) — tüylerin ışığı kenarda saçması.
##  - Çıplak deri (sfenks, aksolotl): orta pürüzlülük, aksolotlda ıslak cila.
##  - Pul/kabuk (mamba, yengeç, örümcek): hafif parlak cila.
##  - Gözler: ıslak, keskin yansıma (clearcoat). Diş, dil, ağız: nemli.
## Aynı kaynak malzeme bir kez kopyalanır, bütün örnekler paylaşır (bellek ve çizim çağrısı).

const SKIN := ["kedi_sfenks", "aksolotl"]
const SCALES := ["mamba"]
const SHELL := ["yengec", "orumcek"]

static var _cache: Dictionary = {}


static func kind_of(path: String) -> String:
	return path.get_file().get_basename()


static func apply(root: Node, model_path: String) -> void:
	if root == null:
		return
	var kind := kind_of(model_path)
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var src := mi.get_active_material(s)
			if not (src is BaseMaterial3D):
				continue
			var key := "%s:%d" % [kind, src.get_instance_id()]
			var m: BaseMaterial3D = _cache.get(key)
			if m == null:
				m = _tune(src as BaseMaterial3D, kind)
				_cache[key] = m
			mi.set_surface_override_material(s, m)


static func _tune(src: BaseMaterial3D, kind: String) -> BaseMaterial3D:
	var m := src.duplicate() as BaseMaterial3D
	var nm := (str(src.resource_name) + " " + str(m.resource_name)).to_lower()
	m.metallic = 0.0
	m.metallic_texture = null
	if nm.contains("cornea") or nm.contains("eye") or nm.contains("iris") or nm.contains("sclera") or nm.contains("goz"):
		m.roughness = minf(m.roughness, 0.08)
		m.clearcoat_enabled = true
		m.clearcoat = 1.0
		m.clearcoat_roughness = 0.03
		m.metallic_specular = 0.6
		return m
	if nm.contains("teeth") or nm.contains("tongue") or nm.contains("mouth") or nm.contains("dil"):
		m.roughness = 0.35
		m.metallic_specular = 0.5
		return m
	if kind in SKIN:
		m.roughness = clampf(m.roughness, 0.45, 0.6)
		m.metallic_specular = 0.45
		m.rim_enabled = true
		m.rim = 0.14
		m.rim_tint = 0.85
		if kind == "aksolotl":
			m.clearcoat_enabled = true
			m.clearcoat = 0.45
			m.clearcoat_roughness = 0.2
	elif kind in SCALES:
		m.roughness = 0.42
		m.metallic_specular = 0.55
		m.clearcoat_enabled = true
		m.clearcoat = 0.35
		m.clearcoat_roughness = 0.25
	elif kind in SHELL:
		m.roughness = clampf(m.roughness, 0.35, 0.55)
		m.metallic_specular = 0.5
		if kind == "yengec":
			m.clearcoat_enabled = true
			m.clearcoat = 0.5
			m.clearcoat_roughness = 0.15
	else:
		# tüy / kuş tüyü
		m.roughness = clampf(maxf(m.roughness, 0.78), 0.78, 1.0)
		m.metallic_specular = 0.32
		m.rim_enabled = true
		m.rim = 0.3
		m.rim_tint = 0.6
	return m
