extends SceneTree
var e: Node3D
var sk: Skeleton3D
var f := 0
var ap: AnimationPlayer
func _initialize():
	pass
func _setup():
	e = load("res://scripts/world/employee.gd").new()
	root.add_child(e)
	var inst: Node3D = (load("res://assets/models/characters/kasiyer_kadin_onluk.glb") as PackedScene).instantiate()
	e.add_child(inst)
	var rng := RandomNumberGenerator.new()
	ap = RocketboxAnim.setup(inst, rng)
	e.set_process(false)
	e._apron_physics(inst)
	sk = inst.find_children("*", "Skeleton3D", true, false)[0]
	print("scale ", sk.global_transform.basis.get_scale(), " calf ", sk.find_bone("Bip01 L Calf"), " sim ", sk.get_node_or_null("OnlukFizik") != null)
	if ap: ap.play("walk")
func _process(d):
	f += 1
	if f == 1:
		_setup()
		return false
	e.set_process(false)
	e.position.z += 1.3 * d
	if f % 20 == 0:
		var b := sk.find_bone("Etek_M2")
		var g := sk.get_bone_global_pose(b)
		var r := sk.get_bone_global_rest(b)
		print("f", f, " tip ", g.origin.snapped(Vector3.ONE*0.001), " rest ", r.origin.snapped(Vector3.ONE*0.001), " ang ", snapped(rad_to_deg(g.basis.get_rotation_quaternion().angle_to(r.basis.get_rotation_quaternion())),0.1))
	if f > 160: quit()
	return false
