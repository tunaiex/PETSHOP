extends SceneTree
## Geliştirici testi: kargo kamyoneti gelir, şoför iner, koliyi dükkânın koli alanına taşır,
## geri biner. Şoförün konumlarını ve koli sayısını yazar.
##   godot --headless --path . -s res://tools/sofor_testi.gd

var _main: Node
var _game: Node
var _t := 0.0
var _van
var _started := false
var _last := ""


func _initialize() -> void:
	_game = root.get_node("Game")
	_game.new_game()
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _process(delta: float) -> bool:
	_t += delta
	if _t < 1.0:
		return false
	if not _started:
		_started = true
		for n in _main.find_children("*", "Node3D", true, false):
			if n.get_script() and str(n.get_script().resource_path).ends_with("delivery_van.gd"):
				_van = n
		print("van ", _van != null, " seated ", _van._seated != null, " walker ", _van._walker != null)
		if _van._seated:
			var sk: Skeleton3D = _van._seated.find_children("*", "Skeleton3D", true, false)[0]
			var hip := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Bip01 Pelvis")).origin
			var knee := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Bip01 L Calf")).origin
			var foot := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Bip01 L Foot")).origin
			var head := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Bip01 Head")).origin
			var van_t: Transform3D = _van._van.global_transform
			print("model uzayi: kalca ", (van_t.affine_inverse() * hip).snapped(Vector3.ONE * 0.01), " diz ", (van_t.affine_inverse() * knee).snapped(Vector3.ONE * 0.01), " ayak ", (van_t.affine_inverse() * foot).snapped(Vector3.ONE * 0.01), " bas ", (van_t.affine_inverse() * head).snapped(Vector3.ONE * 0.01))
		_van._on_due([{"kind": "urun", "id": ProductDB.ids()[0], "qty": 6}])
		print("koli once ", _game.boxes.size() if "boxes" in _game else -1)
	var w: Node3D = _van._walker
	var st := "van x=%.1f sofor %s %s" % [_van._van.position.x, "gorunur" if w.visible else "gizli", str(w.position.snapped(Vector3.ONE * 0.5))]
	if st != _last and int(_t * 2.0) % 2 == 0:
		_last = st
		if w.visible:
			print("%.1f " % _t, st)
	if _t > 60.0 or (_t > 5 and not _van._busy):
		print("bitti t=%.1f busy=%s koli=%s" % [_t, _van._busy, str(_game.boxes.size() if "boxes" in _game else -1)])
		quit()
	return false
