class_name ArmIK
extends SkeletonModifier3D
## İki kemikli kol IK'si (omuz-dirsek-el). Animasyon oynadıktan sonra çalışır ve kolu, eli
## verilen hedefe (dünya koordinatı) götürecek şekilde büker. Dirsek "pole" yönüne doğru kırılır.
## Hedef Vector3.INF ise o kol animasyondaki gibi kalır.
## Kullanılan Godot sayfası:
##   https://docs.godotengine.org/en/stable/classes/class_skeletonmodifier3d.html

var left_target := Vector3.INF
var right_target := Vector3.INF
var left_pole := Vector3.INF      ## dirseğin bakacağı nokta (dünya); INF: dışa-arkaya-aşağı
var right_pole := Vector3.INF
var hand_up := Vector3.INF        ## elin üst yüzünün bakacağı yön (dünya); INF: dokunma

const SIDES := {
	"L": ["Bip01 L UpperArm", "Bip01 L Forearm", "Bip01 L Hand"],
	"R": ["Bip01 R UpperArm", "Bip01 R Forearm", "Bip01 R Hand"],
}


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	if left_target != Vector3.INF:
		_solve(sk, SIDES.L, left_target, left_pole, -1.0)
	if right_target != Vector3.INF:
		_solve(sk, SIDES.R, right_target, right_pole, 1.0)


func _solve(sk: Skeleton3D, names: Array, target_world: Vector3, pole_world: Vector3, side: float) -> void:
	var u := sk.find_bone(names[0])
	var f := sk.find_bone(names[1])
	var h := sk.find_bone(names[2])
	if u < 0 or f < 0 or h < 0:
		return
	var inv := sk.global_transform.affine_inverse()
	var T: Vector3 = inv * target_world
	var pu := sk.get_bone_parent(u)
	var parent_g: Transform3D = sk.get_bone_global_pose(pu) if pu >= 0 else Transform3D.IDENTITY
	var ug: Transform3D = parent_g * sk.get_bone_pose(u)
	var fg: Transform3D = ug * sk.get_bone_pose(f)
	var hg: Transform3D = fg * sk.get_bone_pose(h)
	var S := ug.origin
	var l1 := S.distance_to(fg.origin)
	var l2 := fg.origin.distance_to(hg.origin)
	var to_t := T - S
	var d := clampf(to_t.length(), absf(l1 - l2) + 0.001, l1 + l2 - 0.002)
	var n := to_t.normalized()
	# dirsek yönü: verilen nokta ya da gövdeden dışa, arkaya ve aşağı
	var P: Vector3
	if pole_world != Vector3.INF:
		P = inv * pole_world
	else:
		var root_b: Basis = (inv * get_parent().get_parent().global_transform).basis if get_parent() and get_parent().get_parent() is Node3D else Basis.IDENTITY
		P = S + (root_b.x * side * 0.6 - root_b.z * 0.4 + Vector3.DOWN * 0.5)
	var bend := (P - S) - n * (P - S).dot(n)
	if bend.length() < 0.0001:
		bend = Vector3.DOWN
	bend = bend.normalized()
	var a := acos(clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0))
	var E := S + n * cos(a) * l1 + bend * sin(a) * l1
	var Tc := S + n * d
	# omuz (üst kol): kemik yönünü dirseğe çevir
	var cur_u := (fg.origin - S).normalized()
	var ug2 := Transform3D(Basis(_arc(cur_u, (E - S).normalized())) * ug.basis, S)
	# ön kol
	var fg2: Transform3D = ug2 * sk.get_bone_pose(f)
	var hg_tmp: Transform3D = fg2 * sk.get_bone_pose(h)
	var cur_f := (hg_tmp.origin - fg2.origin).normalized()
	fg2 = Transform3D(Basis(_arc(cur_f, (Tc - fg2.origin).normalized())) * fg2.basis, fg2.origin)
	# yerel pozlara yaz
	sk.set_bone_pose_rotation(u, (parent_g.basis.inverse() * ug2.basis).get_rotation_quaternion())
	sk.set_bone_pose_rotation(f, (ug2.basis.inverse() * fg2.basis).get_rotation_quaternion())


static func _arc(a: Vector3, b: Vector3) -> Quaternion:
	var c := a.cross(b)
	var dt := a.dot(b)
	if c.length() < 1e-6:
		return Quaternion.IDENTITY if dt > 0.0 else Quaternion(Vector3.UP, PI)
	return Quaternion(c.normalized(), acos(clampf(dt, -1.0, 1.0)))
