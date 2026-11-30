class_name PetRig
extends SkeletonModifier3D
## Hayvan iskeletine animasyonun ÜSTÜNE eklenen canlılık:
##  - kuyruk sallama (köpekte heyecanla hızlanır, kedide yavaş kıvrılma)
##  - baş takibi: oyuncu yakındaysa başını ona çevirir
## Animasyon oynatıcısından sonra çalışır, o yüzden kayıtlı animasyonları bozmaz.
## Doküman: https://docs.godotengine.org/en/stable/classes/class_skeletonmodifier3d.html

var tail: PackedInt32Array = []
var head: int = -1
var neck: int = -1
var is_cat := false
var excite: float = 0.0          ## 0..1, PenPet ayarlar (oyun, oyuncu yakınlığı, mama)
var look_target: Node3D          ## bakılacak düğüm (oyuncu)
var body: Node3D                 ## hayvanın kök düğümü (ileri yönü -Z)
var _t: float = 0.0
var _yaw: float = 0.0
var _phase: float = 0.0


static func attach(model: Node3D, cat: bool, root: Node3D) -> PetRig:
	var sks := model.find_children("*", "Skeleton3D", true, false)
	if sks.is_empty():
		return null
	var sk: Skeleton3D = sks[0]
	var rig := PetRig.new()
	rig.is_cat = cat
	rig.body = root
	for i in sk.get_bone_count():
		var n := sk.get_bone_name(i).to_lower()
		if ("tail" in n and not "pony" in n) or n.begins_with("kuyruk"):
			rig.tail.append(i)
		elif rig.head < 0 and (n == "head" or n == "kafa" or n.begins_with("head_") or n.ends_with("-head_05") or "head_jnt" in n):
			rig.head = i
		elif rig.neck < 0 and (("neck" in n and not "fat" in n) or n == "boyun"):
			rig.neck = i
	if rig.tail.is_empty() and rig.head < 0:
		rig.free()
		return null
	sk.add_child(rig)
	rig._phase = randf() * TAU
	return rig


func _up(sk: Skeleton3D) -> Vector3:
	return (sk.global_transform.basis.inverse() * Vector3.UP).normalized()


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	var dt := get_process_delta_time()
	var up := _up(sk)
	# Kuyruk: köpek heyecanlanınca hızlı ve geniş sallar; kedi yavaşça kıvırır
	if not tail.is_empty():
		var freq: float = (1.6 + excite * 1.4) if is_cat else (5.0 + excite * 9.0)
		var amp: float = (0.16 if is_cat else 0.1 + excite * 0.22)
		_t += dt * freq
		for k in tail.size():
			var b: int = tail[k]
			var g: Transform3D = sk.get_bone_global_pose(b)
			var a: float = amp * sin(_t + _phase - float(k) * (0.55 if is_cat else 0.3)) / sqrt(float(tail.size()))
			g.basis = Basis(up, a) * g.basis
			sk.set_bone_global_pose(b, g)
	# Baş: oyuncu 2,5 m içindeyse ve önündeyse ona doğru döner (en fazla 55°)
	var want := 0.0
	if is_instance_valid(look_target) and is_instance_valid(body):
		var to: Vector3 = look_target.global_position - body.global_position
		to.y = 0.0
		if to.length() < 2.5 and to.length() > 0.05:
			var fwd: Vector3 = -body.global_transform.basis.z
			fwd.y = 0.0
			var ang: float = fwd.normalized().signed_angle_to(to.normalized(), Vector3.UP)
			if abs(ang) < deg_to_rad(120):
				want = clamp(ang, -deg_to_rad(55), deg_to_rad(55))
	_yaw = lerp(_yaw, want, clamp(dt * 4.0, 0.0, 1.0))
	if abs(_yaw) > 0.002:
		# Dönüşün yarısı boyunda, yarısı başta: daha doğal
		var axis := up
		for pair in [[neck, 0.5], [head, 0.5]]:
			var b: int = pair[0]
			if b < 0:
				continue
			var g: Transform3D = sk.get_bone_global_pose(b)
			g.basis = Basis(axis, _yaw * float(pair[1]) * (1.0 if neck >= 0 else 2.0)) * g.basis
			sk.set_bone_global_pose(b, g)
