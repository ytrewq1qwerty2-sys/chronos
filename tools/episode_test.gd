extends SceneTree
var world
var doc
var ui
var ok=true

func _initialize():
	call_deferred("_test")

func snap(id):
	for i in 6:await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment("CHRONOS_CAPTURE")+"/"+id+".png")

func check(condition,title):
	print(title," ",condition)
	if not condition:ok=false

func _test():
	world=load("res://main.tscn").instantiate()
	root.add_child(world)
	await process_frame
	doc=world.doc
	ui=world.ui
	await snap("cover")
	ui._school()
	check(doc.school and doc.cinema and doc.chapter==0,"school")
	ui._action("film")
	await snap("street")
	for tab in ["Меню","Главы","Карта","Архив","Класс","Источники"]:
		ui._open(tab)
		await snap(tab)
	ui._open("Карта")
	for layer in 3:
		ui._era(layer)
		await snap("map%d"%layer)
		check(ui.panel=="Карта" and ui.era==layer and doc.blocked,"layer %d"%layer)
	ui._view(7)
	await snap("today")
	check(doc.chapter==7 and doc.valley.stone.visible and not doc.blocked,"map to present")
	ui._view(2)
	check(doc.chapter==2 and doc.cinema and not doc.valley.stone.visible,"map to past")
	doc.cinema=true
	for i in 8:
		doc.jump(i,9 if i==1 else 4)
		await snap("shot%d"%i)
		check(doc.chapter==i and doc.voice.playing and doc.seconds>=3.9,"chapter %d"%i)
	ui._pause()
	var t=doc.seconds
	for j in 12:await process_frame
	check(doc.seconds==t and doc.voice.stream_paused,"paused")
	ui._pause()
	ui._action("walk")
	check(doc.exploring and world.observer.camera.current,"explore")
	ui._action("walk")
	check(doc.camera.current and not doc.exploring,"cinema")
	doc.jump(3,doc.chapters[3].starts[8])
	await snap("dusk")
	ui._select(2)
	ui._seek(10)
	check(doc.chapter==2 and doc.seconds>=10 and doc.people.visible and not doc.valley.stone.visible,"seek")
	for i in 3:
		ui._travel(i)
		await snap("travel%d"%i)
		check(world.observer.camera.current,"travel")
	check(doc.valley.pending.is_empty() and doc.valley.stone.visible and not doc.people.visible,"loaded")
	for i in 3:
		ui._select_profile(i)
		check(world.quality==i,"quality")
	ui._select(0)
	doc.jump(0,doc.soundtracks[0].get_length()-.2)
	for j in 50:await physics_frame
	check(doc.chapter==1,"auto advance")
	ui._restart()
	check(doc.chapter==0 and doc.cinema,"restart")
	ui._travel(1)
	await snap("point")
	ui._inspect()
	await snap("record")
	check(ui.panel=="Источники" and ui.record==9,"location")
	ui._open("")
	ui._action("epoch")
	await snap("epoch")
	check(doc.chapter==7 and doc.valley.stone.visible,"modern")
	ui._action("epoch")
	check(doc.chapter==2 and not doc.valley.stone.visible,"past")
	world._menu()
	world.queue_free()
	for i in 3:await process_frame
	quit(0 if ok else 1)
