extends SceneTree

func _initialize():
	call_deferred("_test")

func _test():
	var world=load("res://main.tscn").instantiate()
	root.add_child(world)
	await process_frame
	world._play()
	var player=world.observer
	player.position=Vector3(-4,world.height(-4,4)+.04,4)
	player.rotation.y=0
	var key=InputEventKey.new()
	key.physical_keycode=KEY_W
	key.pressed=true
	root.push_input(key,true)
	for i in 100: await physics_frame
	var stopped=player.is_on_floor() and player.position.z>1.3 and player.position.z<1.6
	print("Fence test ",player.position," ",stopped)
	world._menu()
	world.queue_free()
	for i in 3:await process_frame
	quit(0 if stopped else 1)
