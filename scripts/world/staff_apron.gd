extends Node3D

var skeleton: Skeleton3D
var joint := -1


func setup(model: Node3D) -> void:
	var rigs := model.find_children("*","Skeleton3D",true,false)
	if not rigs.is_empty():
		skeleton = rigs[0]
		for i in skeleton.get_bone_count():
			if skeleton.get_bone_name(i).to_lower().ends_with("spine2"):
				joint = i
				break
	var fabric := MeshKit.mat(Color("202b39"),.97)
	fabric.cull_mode = BaseMaterial3D.CULL_DISABLED
	var edging := MeshKit.mat(Color("405065"),.91)
	var rows := [Vector3(1.38,.105,-.122),Vector3(1.28,.119,-.155),Vector3(1.17,.153,-.155),Vector3(1.05,.187,-.139),Vector3(.86,.192,-.150),Vector3(.72,.183,-.155)]
	_panel(rows,fabric)
	_panel([Vector3(.99,.118,-.154),Vector3(.87,.115,-.173),Vector3(.84,.11,-.161)],edging)
	for side in [-1.0,1.0]:
		_strap(Vector3(side*.084,1.38,-.134),Vector3(side*.067,1.50,-.068),edging)
		_strap(Vector3(side*.067,1.50,-.068),Vector3(side*.059,1.49,.07),edging)
		_strap(Vector3(side*.163,1.14,-.100),Vector3(side*.168,1.14,.053),edging)
		_strap(Vector3(side*.168,1.14,.053),Vector3(0,1.14,.101),edging)
	var badge := MeshKit.cylinder(self,.064,.005,Vector3(0,1.263,-.167),MeshKit.mat(Color("21647b"),.85),32)
	badge.rotation.x = PI/2
	var emblem := Label3D.new()
	emblem.text = "● ● ●\nMY LITTLE\nPETSHOP"
	emblem.pixel_size = .00051
	emblem.font_size = 20
	emblem.line_spacing = -4
	emblem.outline_size = 2
	emblem.modulate = Color("f9ce81")
	emblem.position = Vector3(0,1.258,-.172)
	emblem.rotation.y = PI
	add_child(emblem)


func _panel(rows: Array, material: Material) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in rows.size()-1:
		for column in 8:
			var a := _point(rows[row],column)
			var b := _point(rows[row],column+1)
			var c := _point(rows[row+1],column)
			var d := _point(rows[row+1],column+1)
			for point in [a,b,c,b,d,c]:
				surface.add_vertex(point)
	surface.generate_normals()
	var mesh := MeshInstance3D.new()
	mesh.mesh = surface.commit()
	mesh.material_override = material
	add_child(mesh)


func _point(row: Vector3, i: int) -> Vector3:
	var span := i*.25-1
	return Vector3(row.y*span,row.x,row.z+.071*span*span+.003*sin(span*17+row.x*15))


func _strap(a: Vector3, b: Vector3, material: Material) -> void:
	var strap := MeshKit.box(self,Vector3(.026,a.distance_to(b),.006),(a+b)*.5,material)
	var axis := (b-a).normalized()
	strap.basis = Basis(Quaternion(Vector3.UP,axis))


func _process(_delta: float) -> void:
	if not is_instance_valid(skeleton) or joint < 0:
		return
	var rig_local := (get_parent() as Node3D).global_transform.affine_inverse()*skeleton.global_transform
	transform = rig_local*skeleton.get_bone_global_pose(joint)*skeleton.get_bone_global_rest(joint).affine_inverse()*rig_local.affine_inverse()
