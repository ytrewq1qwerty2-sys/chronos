extends SceneTree
var body = preload("res://observer.gd").new()

func touch(i:int, pos:Vector2, pressed:bool):
	var event = InputEventScreenTouch.new()
	event.index = i
	event.position = pos
	event.pressed = pressed
	root.push_input(event,true)

func drag(i:int, pos:Vector2, change:Vector2):
	var event = InputEventScreenDrag.new()
	event.index = i
	event.position = pos
	event.relative = change
	root.push_input(event,true)

func _initialize():
	run.call_deferred()

func run():
	var ground = StaticBody3D.new()
	var shape = CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	root.add_child(ground)
	root.add_child(body)
	body.position.y = .3
	for i in 30:
		await physics_frame
	print("floor ",body.position," cam ",body.camera.global_position," viewport ",root.get_visible_rect())
	var size = root.get_visible_rect().size
	var p = size * Vector2(.16,.76)
	var q = size * Vector2(.85,.6)
	touch(2,p,true)
	touch(5,q,true)
	drag(2,p-Vector2(0,92),Vector2(0,-92))
	drag(5,q+Vector2(55,39),Vector2(55,39))
	for i in 24:
		await physics_frame
	print("touch move ",body.position," yaw ",body.rotation.y," pitch ",body.camera.rotation.x," stick ",body._stick.visible)
	var ok = body.position.z < -.5 and abs(body.position.y)<.005 and body.rotation.y < -.1 and body.camera.rotation.x < -.06 and body._stick.visible
	touch(5,q,false)
	ok = ok and body._stick.visible and body._look_touch == -1
	touch(2,p,false)
	for i in 27: await physics_frame
	ok = ok and body.velocity.length()<.05 and not body._stick.visible
	print("Released ",body.velocity," OK ",ok)
	var key = InputEventKey.new()
	key.physical_keycode = KEY_W
	key.pressed = true
	root.push_input(key,true)
	var z_before = body.position.z
	for i in 20: await physics_frame
	key.pressed = false
	root.push_input(key,true)
	ok = ok and body.position.z < z_before-.3
	var panel = Panel.new()
	panel.size = size
	root.add_child(panel)
	await process_frame
	touch(1,p,true)
	touch(4,q,true)
	ok = ok and body._look_touch == -1 and body._move_touch == -1
	print("WASD and overlay ",body.position," OK ",ok)
	quit(0 if ok else 1)
