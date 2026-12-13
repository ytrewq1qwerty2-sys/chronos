extends Node

var world
var school:=false
var volume:=.85
var evidence:Array=JSON.parse_string(FileAccess.get_file_as_string("res://evidence.json"))
var firewood:=AudioStreamPlayer3D.new()
var chapters: Array = JSON.parse_string(FileAccess.get_file_as_string("res://story.json"))
var chapter := 0
var seconds := 0.0
var ambient_time := 0.0
var voice := AudioStreamPlayer.new()
var wind := AudioStreamPlayer.new()
var camera := Camera3D.new()
var people = preload("res://people.gd").new()
var valley = preload("res://valley.gd").new()
var paused := false
var exploring := false
var cinema := false
var muted := false
var subtitles := true
var ended := false
var blocked := false
var save := ConfigFile.new()
var checkpoint_time:=0.0
var snow: CPUParticles3D
var smoke: Array[CPUParticles3D] = []
var breath: CPUParticles3D
var haze: Array[CPUParticles3D]=[]
var cloud := GradientTexture2D.new()
var soundtracks: Array[AudioStream] = []

func setup(parent):
	world=parent
	for node in [voice,wind,camera,people,valley]:
		add_child(node)
	people.setup(world)
	people.sled.add_child(firewood)
	firewood.stream=preload("res://art/runners.wav")
	firewood.stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
	firewood.stream.loop_end=firewood.stream.get_length()*firewood.stream.mix_rate
	firewood.max_distance=13
	firewood.unit_size=2
	valley.setup(world)
	camera.far=4000
	camera.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	for i in chapters.size():
		soundtracks.append(load("res://voice/%d.ogg"%i))
	wind.stream=preload("res://art/wind.wav")
	wind.stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
	wind.stream.loop_end=wind.stream.get_length()*wind.stream.mix_rate
	wind.volume_db=-17
	voice.playback_type=AudioServer.PLAYBACK_TYPE_STREAM
	voice.finished.connect(_advance)
	if DisplayServer.get_name()!="headless" and not OS.get_cmdline_user_args().has("--qa"):
		save.load("user://peremilovo.cfg")
	chapter=clampi(save.get_value("story","chapter",0),0,chapters.size()-1)
	seconds=clampf(save.get_value("story","seconds",0.0),0,soundtracks[chapter].get_length()-.1)
	volume=save.get_value("story","volume",.85)
	muted=save.get_value("story","muted",false)
	subtitles=save.get_value("story","subtitles",true)
	cinema=save.get_value("story","cinema",false)
	_weather()
	people.sync(0,0.0)

func store():
	if school or not world.playing or DisplayServer.get_name()=="headless" or OS.get_cmdline_user_args().has("--capture") or OS.get_cmdline_user_args().has("--qa"):return
	for key in ["chapter","seconds","muted","subtitles","cinema","volume"]:
		save.set_value("story",key,get(key))
	save.set_value("story","profile",world.quality)
	save.set_value("story","fps",world.target)
	save.set_value("story","position",world.observer.position)
	save.set_value("story","yaw",world.observer.rotation.y)
	var error=save.save("user://peremilovo.cfg")
	if error!=OK:push_warning("CHRONOS save failed %d"%error)

func begin():
	if school:
		cinema=true
		muted=false
		subtitles=true
		volume=.85
		chapter=0
		seconds=0
	elif save.has_section_key("story","position"):
		var saved:Vector3=save.get_value("story","position")
		saved.y=world.height(saved.x,saved.z)+.16
		world.observer.position=saved
		world.observer.rotation.y=save.get_value("story","yaw")
		world.observer.reset_physics_interpolation()
	firewood.play()
	wind.play()
	jump(chapter,seconds)

func leave():
	store()
	if school:
		school=false
		cinema=save.get_value("story","cinema",false)
		seconds=save.get_value("story","seconds",0.0)
		chapter=save.get_value("story","chapter",0)
		muted=save.get_value("story","muted",false)
		volume=save.get_value("story","volume",.85)
		subtitles=save.get_value("story","subtitles",true)
	firewood.stop()
	voice.stop()
	wind.stop()
	world.observer.camera.make_current()
	world.observer.position=Vector3(1.35,world.height(1.35,8)+.06,8)
	world.observer.rotation.y=.24
	world.observer.camera.rotation.x=.04
	world.observer.reset_physics_interpolation()
	blocked=false

func jump(index:int, at:=0.0):
	chapter=index
	seconds=clampf(at,0,soundtracks[index].get_length()-.05)
	checkpoint_time=0
	ambient_time=seconds
	ended=false
	paused=false
	exploring=false
	blocked=false
	voice.stream=soundtracks[index]
	voice.stream_paused=false
	voice.play(seconds)
	valley.set_modern(index>=6)
	people.sync(index,seconds)
	people.visible=index<6
	for puff in smoke:puff.visible=index<6
	base_fog=[.004,.005,.00027,.006,.00029,.00032,.003,.00021][index]
	world.env.fog_density=base_fog
	for plume in haze:plume.visible=index in [2,4]
	world.env.ambient_light_energy=.64
	world.env.background_energy_multiplier=.72
	world.sun.light_energy=[1.77,1.3,1.72,1.25,1.64,1.12,1.55,1.83][index]
	world.sun.light_color=Color("ffe1b9") if index in [0,2,4,6] else Color("e1eaff")
	snow.emitting=index in [1,3,4,5,7]
	snow.restart()
	if index not in [1,3,4,5,7]:snow.emitting=false
	refresh()
	store()

func _advance():
	if chapter+1<chapters.size():
		jump(chapter+1)
	else:
		ended=true
		paused=true
		seconds=0
		refresh()
		store()

func refresh():
	var frozen=blocked or (paused and not exploring)
	voice.stream_paused=frozen or exploring
	apply_volume()
	firewood.stream_paused=frozen or chapter>=6
	for emitter in smoke+haze+[snow,breath]:
		emitter.speed_scale=0 if frozen else 1
	var automatic=cinema and not exploring
	if automatic:
		_shot()
		camera.make_current()
	else:
		world.observer.camera.make_current()
	if automatic or blocked:
		world.observer._reset_controls()
		world.observer.process_mode=Node.PROCESS_MODE_DISABLED
	else:
		world.observer.process_mode=Node.PROCESS_MODE_INHERIT
	world.ui._layout.call_deferred()

func apply_volume():
	var gain=-80. if muted else linear_to_db(maxf(.0001,volume))
	voice.volume_db=gain
	wind.volume_db=gain-17
	firewood.volume_db=gain-7

var base_fog:=.004

func _process(delta):
	if not world or not world.playing:return
	if not blocked and (not paused or exploring):
		if exploring:
			ambient_time+=delta
		else:
			if voice.playing:
				seconds=voice.get_playback_position()
			ambient_time=seconds
		people.sync(chapter,ambient_time)
		if chapter==3:
			var dusk:float=smoothstep(chapters[3].starts[7]-3,chapters[3].starts[7]+2,ambient_time)
			world.sun.light_energy=lerpf(1.25,.25,dusk)
			world.env.ambient_light_energy=lerpf(.64,.24,dusk)
			world.env.background_energy_multiplier=lerpf(.72,.25,dusk)
		world.mats.WinterFoliage.set_shader_parameter("wind_time",ambient_time)
		people.visible=chapter<6
		if cinema and not exploring:_shot()
		checkpoint_time+=delta
		if checkpoint_time>=4:
			checkpoint_time=0
			store()
	world.env.fog_density=base_fog if cinema and not exploring else lerpf(.004,.00052,smoothstep(35,100,-world.observer.position.x))
	var eye=get_viewport().get_camera_3d()
	if eye:
		snow.global_position=eye.global_position+Vector3.UP*4
		breath.global_position=eye.global_position-eye.global_basis.z*.38-Vector3.UP*.15
		breath.visible=not cinema or exploring
		breath.emitting=fmod(ambient_time,4.3)<.65
	var item=chapters[chapter]
	var line=maxi(0,item.starts.bsearch(seconds,false)-1)
	world.ui.caption(item.lines[line] if subtitles and not exploring and not ended else "",seconds/voice.stream.get_length())

func _shot():
	var t=smoothstep(0,voice.stream.get_length(),seconds)
	if chapter==3 and seconds>=chapters[3].starts[7]:
		var dusk:float=smoothstep(chapters[3].starts[7],voice.stream.get_length(),seconds)
		camera.fov=49-5*dusk
		camera.look_at_from_position(Vector3(-3.2,world.height(-3.2,4)+1.55,4),Vector3(-5,world.height(-6,-6)+1.66,-2))
		return
	if chapter in [2,4,5,7]:
		panorama(chapter,t)
		return
	var p:Vector3={0:Vector3(0,2,5),1:Vector3(-2,3,10),3:Vector3(2,2,3),6:Vector3(19,1.9,-14)}[chapter]
	var aim:Vector3={0:Vector3(2,1,-3),1:Vector3(-6,2,-6),3:Vector3(4.4,1,-2.5),6:Vector3(20.8,1.35,-19)}[chapter]
	p.x+=t*1.25
	p.y+=world.height(p.x,p.z)
	aim.y+=world.height(aim.x,aim.z)
	camera.fov=53-t*4
	camera.look_at_from_position(p,aim)

func panorama(index:int,t:float):
	# Camera and target in local east, height and south, measured in metres.
	var views={
		2:[Vector3(28,32,358),Vector3(-1010,-58,1110),24],
		4:[Vector3(-700,35,1080),Vector3(-490,-52,525),31],
		5:[Vector3(-630,35,800),Vector3(-1010,-39,1300),25],
		7:[Vector3(28,32,358),Vector3(-1010,-58,1110),24]
	}
	var p:Vector3=views[index][0]
	var aim:Vector3=views[index][1]
	p.z-=t*18
	camera.fov=views[index][2]-t*2
	camera.look_at_from_position(p,aim)

func _weather():
	cloud.gradient=Gradient.new()
	cloud.gradient.colors=PackedColorArray([Color.WHITE,Color(1,1,1,0)])
	cloud.fill=GradientTexture2D.FILL_RADIAL
	cloud.fill_from=Vector2(.5,.5)
	cloud.fill_to=Vector2(1,.5)
	snow=_particles(450,7,.037,Color(1,1,1,.95),Vector3(.32,-1,.1),1.6)
	snow.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
	snow.emission_box_extents=Vector3(9,1,9)
	snow.preprocess=3
	breath=_particles(16,1.1,.14,Color(.93,.97,1,.11),Vector3(.5,.5,-1),.2)
	# Atmospheric illustration only. No claims about the location of fires.
	for i in 2:
		var plume=_particles(36,16,30,Color(.25,.26,.29,.26),Vector3(.58,1,.05),3.7)
		plume.position=Vector3(-980,-45,730+i*520)
		plume.preprocess=12
		plume.visible=false
		haze.append(plume)
	for c in world.CABINS:
		var puff=_particles(34,7,1.3,Color(.83,.86,.92,.19),Vector3(.45,1,.1),.92)
		puff.position=Vector3(c.x,world.terrace(c.x,c.y)-.12,c.y)+Vector3(-.86,6.42,-.915).rotated(Vector3.UP,c.z)
		puff.preprocess=4
		smoke.append(puff)

func _particles(count,life,size,tint,direction,speed):
	var e=CPUParticles3D.new()
	e.amount=count
	e.lifetime=life
	e.gravity=Vector3.ZERO
	e.direction=direction
	e.initial_velocity_min=speed*.85
	e.initial_velocity_max=speed*1.1
	e.spread=12
	e.scale_amount_curve=Curve.new()
	e.scale_amount_curve.add_point(Vector2(0,.35))
	e.scale_amount_curve.add_point(Vector2(.7,1))
	e.color_ramp=Gradient.new()
	e.color_ramp.colors=PackedColorArray([tint,Color(tint,0)])
	e.mesh=QuadMesh.new()
	e.mesh.size=Vector2.ONE*size
	var m=StandardMaterial3D.new()
	m.vertex_color_use_as_albedo=true
	m.albedo_texture=cloud
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale=true
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	e.mesh.material=m
	e.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(e)
	return e
