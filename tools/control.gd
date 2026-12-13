extends SceneTree
func _initialize():
	call_deferred("_test")
func _test():
	var world=load("res://main.tscn").instantiate()
	root.add_child(world)
	await process_frame
	world._play()
	world._profile(1)
	world.ui.visible=false
	world.observer.process_mode=Node.PROCESS_MODE_DISABLED
	if world.get("doc")!=null:
		world.doc.paused=true
		world.doc.refresh()
		world.doc.people.sync(0,0.)
		world.observer.process_mode=Node.PROCESS_MODE_DISABLED
	for i in 3:
		var pos=[Vector2(1.35,8),Vector2(3,2),Vector2(-2,10)][i]
		world.observer.position=Vector3(pos.x,world.height(pos.x,pos.y)+.04,pos.y)
		world.observer.rotation.y=[.24,.04,.62][i]
		world.observer.camera.rotation.x=.04
		world.observer.reset_physics_interpolation()
		for j in 8:await process_frame
		await RenderingServer.frame_post_draw
		get_viewport_image(i)
	world._menu()
	world.queue_free()
	for j in 4:await process_frame
	quit()
func get_viewport_image(i):
	root.get_texture().get_image().save_png(OS.get_environment("CHRONOS_CAPTURE")+"/control%d.png"%i)
