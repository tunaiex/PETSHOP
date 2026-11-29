extends SceneTree
## Rocketbox animasyonlarının karakterlere doğru oturduğunu kontrol eder.
##   godot --headless --path . -s res://tests/rocketbox_check.gd
## El ve pelvis konumlarını beklenen bölgelerle karşılaştırır (model uzayı: +Z ileri, +X sol).

var failures := 0


func check(cond: bool, name: String) -> void:
	if cond:
		print("  ✓ ", name)
	else:
		failures += 1
		printerr("  ✗ ", name)


var _done := false


func _process(_delta: float) -> bool:
	if _done:
		return false
	_done = true
	_run()
	return false


func _run() -> void:
	var rng := RandomNumberGenerator.new()
	var files: Array = []
	for f in DirAccess.get_files_at("res://assets/models/characters/"):
		if f.ends_with(".glb") and not f.begins_with("rb_anim"):
			files.append(f)
	check(files.size() >= 30, "%d karakter bulundu" % files.size())
	for f in files:
		var model: Node3D = (load("res://assets/models/characters/" + f) as PackedScene).instantiate()
		root.add_child(model)
		var ap := RocketboxAnim.setup(model, rng)
		check(ap != null and ap.has_animation("walk_sepet") and ap.has_animation("al_yuksek"), f + ": animasyonlar kuruldu")
		var sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
		var child: bool = str(f).begins_with("cocuk")
		var cases := [["idle_sepet", 1.0], ["al_yuksek", 0.6], ["al_orta", 0.6], ["al_alcak", 0.6], ["bak_alt_sepet", 2.0], ["sepet_birak", 0.8], ["walk_poset", 0.3]]
		for c in cases:
			ap.play(c[0])
			ap.seek(c[1], true)
			var lh := _pos(model, sk, "Bip01 L Finger2")
			var rh := _pos(model, sk, "Bip01 R Finger2")
			var pel := _pos(model, sk, "Bip01 Pelvis")
			var h: float = 1.0 if not child else 0.7
			match c[0]:
				"idle_sepet":
					check(lh.x > 0.1 and lh.y > 0.6 * h and lh.y < 1.0 * h and absf(lh.z) < 0.25, "%s idle_sepet sol el yanda %s" % [f, lh])
				"al_yuksek":
					if not child:
						check(rh.y > 1.4 and rh.z > 0.3, "%s al_yuksek sağ el yukarıda-önde %s" % [f, rh])
				"al_orta":
					if not child:
						check(rh.y > 0.9 and rh.y < 1.25 and rh.z > 0.3, "%s al_orta sağ el önde %s" % [f, rh])
				"al_alcak":
					check(pel.y < 0.5 * h and rh.z > 0.25, "%s al_alcak çömelmiş, el önde %s / %s" % [f, pel, rh])
				"bak_alt_sepet":
					check(pel.y < 0.5 * h and pel.y > 0.1, "%s bak_alt pelvis %s" % [f, pel])
				"sepet_birak":
					if not child:
						check(lh.y > 0.85 and lh.z > 0.35, "%s sepet_birak sol el tezgâhta %s" % [f, lh])
				"walk_poset":
					check(rh.x < -0.1 and rh.y < 1.0 * h, "%s walk_poset sağ elde poşet %s" % [f, rh])
		model.free()
	print("SONUÇ: %d hata" % failures)
	quit(1 if failures > 0 else 0)


func _pos(model: Node3D, sk: Skeleton3D, bone: String) -> Vector3:
	var b := sk.find_bone(bone)
	if b < 0:
		return Vector3.INF
	return model.global_transform.affine_inverse() * sk.global_transform * sk.get_bone_global_pose(b).origin
