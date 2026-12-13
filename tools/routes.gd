extends SceneTree
var scene
var player
var passed=true

func _initialize():
	call_deferred("_test")

func route(label:String,at:Vector2,heading:float,frames:int,min_distance:float):
	player._reset_controls()
	player.position=Vector3(at.x,scene.height(at.x,at.y)+.27,at.y)
	player.rotation.y=heading
	player.reset_physics_interpolation()
	for j in 28:await physics_frame
	var start=player.position
	player._keys[KEY_W]=true
	var high=0.
	var floor_frames=0
	var times=[]
	var start_usec=Time.get_ticks_usec()
	for j in frames:
		# The desktop may release input on focus loss. Resume the simulated hold.
		if not player._keys.has(KEY_W):
			print("Resuming route after focus change")
			player._keys[KEY_W]=true
		var y=player.position.y
		await physics_frame
		times.append((Time.get_ticks_usec()-start_usec)*.001)
		start_usec=Time.get_ticks_usec()
		if player.is_on_floor():floor_frames+=1
		high=maxf(high,absf(player.position.y-y))
	if not player._keys.has(KEY_W):print("Focus lost, key released")
	var travelled=Vector2(player.position.x-start.x,player.position.z-start.z).length()
	times.sort()
	print("Step wall time (fixed physics test only) median ",times[frames/2]," p95 ",times[int(frames*.95)])
	print(label," m=",snappedf(travelled,.01)," max dy=",high," grounded ",floor_frames,"/",frames)
	if travelled<min_distance or high>.19 or floor_frames<frames*.94:passed=false

func _test():
	scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene._play()
	player=scene.observer
	root.size=Vector2i(640,320)
	for j in 35:await process_frame
	await route("Slope",Vector2(1,-43),0.,720,34)
	await route("West overlook",Vector2(-115,-90),2.13,90,4)
	await route("Fence slide",Vector2(-7,1.52),-1.28,100,4)
	var p=Vector2(3.75,2.7).rotated(-.35)+Vector2(-6,-6)
	await route("Cabin slide",p,.67,58,2.35)
	var tested=false
	for batch in scene.props.get_children():
		if not batch is MultiMeshInstance3D:continue
		if batch.get_meta("species","")!="Shrub":continue
		for i in batch.multimesh.instance_count:
			var point=batch.multimesh.get_instance_transform(i).origin
			if abs(point.x)>22 or point.z> -23:continue
			await route("Shrub",Vector2(point.x,point.z+1.5),0.,65,2.7)
			tested=true
			break
		if tested:break
	scene.doc.voice.stop()
	scene.doc.wind.stop()
	scene.queue_free()
	for j in 3:await process_frame
	print("Through shrub ",tested," passed ",passed)
	quit(0 if passed and tested else 1)
