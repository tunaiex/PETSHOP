extends SkeletonModifier3D
## Keeps the shopper's hands on the cart while the original walk animation drives the legs.

var cart: Node3D
var use_right_hand := true
const HANDLE_Z := -0.555
const HANDLE_Y := 0.934


func _process_modification() -> void:
	if not is_instance_valid(cart) or not cart.visible:
		return
	var rig := get_skeleton()
	_reach(rig, "L", -0.205)
	if use_right_hand:
		_reach(rig, "R", 0.205)


func _reach(rig: Skeleton3D, side: String, across: float) -> void:
	var upper := rig.find_bone("Bip01 %s UpperArm" % side)
	var fore := rig.find_bone("Bip01 %s Forearm" % side)
	var hand := rig.find_bone("Bip01 %s Hand" % side)
	if mini(upper, mini(fore, hand)) < 0:
		return
	var shoulder := rig.get_bone_global_pose(upper).origin
	var elbow := rig.get_bone_global_pose(fore).origin
	var wrist := rig.get_bone_global_pose(hand).origin
	var grip := rig.to_local(cart.to_global(Vector3(across, HANDLE_Y + 0.025, HANDLE_Z - 0.043)))
	var upper_len := shoulder.distance_to(elbow)
	var fore_len := elbow.distance_to(wrist)
	var to_grip := grip - shoulder
	if upper_len < 0.001 or fore_len < 0.001 or to_grip.length_squared() < 0.000001:
		return
	var reach := clampf(to_grip.length(), absf(upper_len - fore_len) + 0.001, upper_len + fore_len - 0.001)
	var forward := to_grip.normalized()
	var down := (rig.global_basis.inverse() * (Vector3.DOWN + cart.global_basis.x * signf(across) * 0.28)).normalized()
	var bend := (down - forward * down.dot(forward)).normalized()
	if bend.is_zero_approx():
		return
	var along := (upper_len * upper_len - fore_len * fore_len + reach * reach) / (2.0 * reach)
	var wanted_elbow := shoulder + forward * along + bend * sqrt(maxf(0, upper_len * upper_len - along * along))
	_aim(rig, upper, elbow - shoulder, wanted_elbow - shoulder)
	elbow = rig.get_bone_global_pose(fore).origin
	wrist = rig.get_bone_global_pose(hand).origin
	_aim(rig, fore, wrist - elbow, shoulder + forward * reach - elbow)
	var finger := rig.find_bone("Bip01 %s Finger2" % side)
	if finger >= 0:
		wrist = rig.get_bone_global_pose(hand).origin
		var current := rig.get_bone_global_pose(finger).origin - wrist
		var palm_direction := rig.global_basis.inverse() * (cart.global_basis.z - Vector3.UP * 0.35)
		_aim(rig, hand, current, palm_direction)


func _aim(rig: Skeleton3D, joint: int, from: Vector3, toward: Vector3) -> void:
	if from.length_squared() < 0.000001 or toward.length_squared() < 0.000001:
		return
	var pose := rig.get_bone_global_pose(joint)
	pose.basis = Basis(Quaternion(from.normalized(), toward.normalized())) * pose.basis
	rig.set_bone_global_pose(joint, pose)
