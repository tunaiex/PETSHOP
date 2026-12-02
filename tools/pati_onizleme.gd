extends SceneTree
## Tırnak oyununun ekran görüntülerini alır.
##   xvfb-run godot --path . --rendering-method gl_compatibility -s res://tools/pati_onizleme.gd -- <klasör> [köpek]
var _game: TirnakOyunu
var _f := 0
var _out := "user://pati"
var _steps: Array = []

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: _out = a[0]
	DirAccess.make_dir_recursive_absolute(_out)
	root.size = Vector2i(1280, 720)
	_game = TirnakOyunu.new()
	_game.setup(a[1] if a.size() > 1 else "altin")
	root.add_child(_game)
	_game.size = Vector2(root.size)
	_steps = [
		[20, "genel", func(): print("SZ ", _game.size, " vp ", _game._vp.size, " cam ", _game._cam.global_position, " paw ", _game._nails.size())],
		[50, "alt", func(): _game._cam_goal = {"yaw": 0.4, "pitch": -0.75, "dist": 0.22, "target": Vector3(0, 0.01, 0.0)}],
		[80, "tirnak1", func(): _game._focus(1)],
		[110, "kesik", func(): _game.cut(1, 0.6); _game._cam_goal.dist = 0.05],
		[140, "damar", func(): _game.cut(1, 0.42)],
		[230, "kanama", func(): _game._cam_goal = {"yaw": 0.9, "pitch": 0.12, "dist": 0.075, "target": _game._nail_point(1, _game._nails[1].cut)[0] + Vector3(0, -0.008, 0)}],
		[300, "kanama2", func(): pass],
	]

func _process(_d: float) -> bool:
	_f += 1
	for s in _steps:
		if _f == s[0] - 18:
			s[2].call()
		if _f == s[0]:
			root.get_texture().get_image().save_png("%s/%s.png" % [_out, s[1]])
	return _f > 305
