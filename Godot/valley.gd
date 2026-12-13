extends Node3D

# The distant layers stream once. Keep their meshes resident for instant chapter seeks.
const LAYERS := ["res://valley/Canal.glb", "res://valley/Yakhroma.glb", "res://valley/Today.glb"]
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
			if path == LAYERS[2]:
				hall = node
				hall.visible = stone.visible
			if path == LAYERS[1]:
				_treeline()
			pending.pop_front()
		ResourceLoader.THREAD_LOAD_INVALID_RESOURCE, ResourceLoader.THREAD_LOAD_FAILED:
			push_error("Missing valley layer " + path)
			pending.pop_front()


# Reuse the same detailed alpha atlases as the village. No collision outside the walkable area.
func _treeline() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1937
	for species in ["WinterSpruce", "WinterBirch"]:
		var model: Node3D = load("res://art/trees/" + species + ".glb").instantiate()
		world.decorate(model)
		var transforms: Array[Transform3D] = []
		var groves: Array[Vector2] = []
		for i in 43:
			groves.append(Vector2(rng.randf_range(-295,295),rng.randf_range(-687,-310)))
		for i in 440:
			var grove := groves[i%groves.size()]
			var x := clampf(rng.randfn(grove.x,16),-310,310)
			var z := rng.randfn(grove.y,9)
			if i < 110:
				x = rng.randf_range(-310,310)
				z = rng.randf_range(-176,-154)
			if i < 26:
				z = rng.randf_range(-129,-116)
				if absf(x)<25: continue
			if z < -320 and z > -386 and x > -155 and x < 165: continue
			var y: float = world.relief(x,z)
			if z < -320:
				var d := -320-z
				y = lerpf(y+1.4, -3+clampf((d-103)*.176,0,53)+3.5*sin(.021*x+.016*z)+1.9*cos(z*.06), minf(1,d/88))
			elif z < -272:
				y += 1.4
			var size := rng.randf_range(.43,1.03) if i<110 else rng.randf_range(.8,1.78)
			transforms.append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*size),Vector3(x,y-.51,z)))
		for part in model.find_children("*","MeshInstance3D",true,false):
			if not part.name.ends_with("LOD1"): continue
			var batch := MultiMeshInstance3D.new()
			batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var multi := MultiMesh.new()
			multi.transform_format = MultiMesh.TRANSFORM_3D
			multi.mesh = part.mesh
			multi.instance_count = transforms.size()
			for i in transforms.size():
				multi.set_instance_transform(i,transforms[i])
			batch.multimesh = multi
			add_child(batch)
		model.free()
