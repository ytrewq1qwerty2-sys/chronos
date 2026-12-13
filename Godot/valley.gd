extends Node3D

# The distant layers stream once. Keep their meshes resident for instant chapter seeks.
const LAYERS := ["res://valley/Valley.glb", "res://valley/Canal.glb",
	"res://valley/Yakhroma.glb", "res://valley/Roofs.glb", "res://valley/Today.glb"]
var relief: Array = JSON.parse_string(FileAccess.get_file_as_string("res://valley/relief.json"))
var canal: Array = JSON.parse_string(FileAccess.get_file_as_string("res://valley/landmarks.json")).canal
var pending := LAYERS.duplicate()
var hall: Node3D
var stone: Node3D
var pedestal: StaticBody3D
var world

func setup(scene: Node3D) -> void:
	world = scene
	for path in pending:
		ResourceLoader.load_threaded_request(path)
	stone = _place(load("res://valley/Stone.glb"), true)
	stone.position = Vector3(20.8, world.height(20.8, -19), -19)
	for item in [["ПЕРЕМИЛОВСКАЯ\nВЫСОТА", 1.77, .0031], ["1941", 1.23, .005], ["ПАМЯТИ ЗАЩИТНИКОВ МОСКВЫ", .87, .00165]]:
		var label := Label3D.new()
		label.font_size = 56
		label.text = item[0]
		label.pixel_size = item[2]
		label.position = Vector3(0, item[1], .405)
		label.modulate = Color("ead3a1")
		label.outline_size = 0
		stone.add_child(label)
	world.box(stone, Vector3(0,.5,0), Vector3(3.47,3.8,2.44))
	pedestal = stone.get_child(-1)
	pedestal.collision_mask = 0
	set_modern(false)

func set_modern(value: bool) -> void:
	if value == stone.visible:
		return
	if value:
		# A visitor returning to the present might be standing in the footprint.
		var local: Vector3 = stone.to_local(world.observer.global_position)
		if absf(local.x) < 2.12 and absf(local.z) < 1.63:
			var p := stone.position + Vector3(0,0,2.4)
			p.y = world.height(p.x,p.z) + .05
			world.observer.position = p
			world.observer.reset_physics_interpolation()
	stone.visible = value
	if hall: hall.visible = value
	pedestal.collision_layer = int(value)

func _place(scene: PackedScene, near: bool) -> Node3D:
	var model := scene.instantiate()
	# The survey uses north/east while local Godot axes point east/south.
	if not near: model.rotation.y = PI/2
	var material := StandardMaterial3D.new()
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.vertex_color_use_as_albedo = true
	material.roughness = .83
	for part in model.find_children("*","MeshInstance3D",true,false):
		part.material_override = material
		if not near:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(model)
	return model

func _process(_delta: float) -> void:
	if pending.is_empty():
		set_process(false)
		return
	var path: String = pending.front()
	match ResourceLoader.load_threaded_get_status(path):
		ResourceLoader.THREAD_LOAD_LOADED:
			var node := _place(ResourceLoader.load_threaded_get(path), false)
			if path.ends_with("/Today.glb"):
				hall = node
				hall.visible = stone.visible
			if path.ends_with("/Roofs.glb"):
				_treeline()
			pending.pop_front()
		ResourceLoader.THREAD_LOAD_INVALID_RESOURCE, ResourceLoader.THREAD_LOAD_FAILED:
			push_error("Missing valley layer " + path)
			pending.pop_front()


func _altitude(x: float, z: float) -> float:
	var a := clampf((x+2592)/32,0,127.9999)
	var b := clampf((z+2688)/32,0,103.9999)
	var i := floori(a) + 129*floori(b)
	return lerpf(lerpf(relief[i], relief[i+1], fmod(a,1)),
		lerpf(relief[i+129],relief[i+130],fmod(a,1)),fmod(b,1))


func _near_water(x: float, z: float) -> bool:
	for i in range(1,canal.size()):
		var a: Array = canal[i-1]
		var b: Array = canal[i]
		if a[0] <= x and x <= b[0]:
			return absf(z-lerpf(a[1],b[1],inverse_lerp(a[0],b[0],x)))<74
	return false

# Billboard textures are orthographic renders of the village trees.
func _treeline() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1937
	for species in ["WinterSpruce", "WinterBirch"]:
		var material := StandardMaterial3D.new()
		material.albedo_texture = load("res://valley/"+species+".png")
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		material.albedo_color = Color("98a5ac")
		material.alpha_scissor_threshold = .34
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		material.billboard_keep_scale = true
		var mesh := QuadMesh.new()
		mesh.size = Vector2(.75,1)
		mesh.material = material
		var transforms: Array[Transform3D] = []
		var groves: Array[Vector2] = []
		for i in 140:
			groves.append(Vector2(rng.randf_range(-2090,1000),rng.randf_range(-2320,-1300)))
		for i in 2950:
			var grove := groves[i%groves.size()]
			var x := rng.randfn(grove.x,47)
			var z := rng.randfn(grove.y,38)
			if i < 860:
				x = rng.randf_range(-1530,940)
				z = rng.randf_range(-1010,-350)
			if i >= 860 and i < 1110:
				x = rng.randf_range(-860,760)
				z = rng.randf_range(-310,106)
			if maxf(absf(x),absf(z))<332 or _near_water(x,z): continue
			var y := _altitude(x,z)
			if y < -55.5: continue
			var height := rng.randf_range(8,21)
			transforms.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*height),Vector3(x,y+height*.418,z)))
		var batch := MultiMeshInstance3D.new()
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = mesh
		multi.instance_count = transforms.size()
		for i in transforms.size():
			multi.set_instance_transform(i,transforms[i])
		batch.multimesh = multi
		batch.rotation.y = PI/2
		add_child(batch)
