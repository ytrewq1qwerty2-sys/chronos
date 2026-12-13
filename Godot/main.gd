extends Node3D

const CABINS = [Vector3(-6, -6, .35), Vector3(12,-18,-.34), Vector3(-19,12,1.3)]
const IZBA = preload("res://art/izba/izba.glb")
const FENCE = preload("res://art/izba/fence.glb")
const OBSERVER = preload("res://observer.gd")
var dem: Array = JSON.parse_string(FileAccess.get_file_as_string("res://art/terrain.json"))
var mats := {}
var rng := RandomNumberGenerator.new()
var observer = OBSERVER.new()
var env := Environment.new()
var sun := DirectionalLight3D.new()
var ui
var doc=preload("res://documentary.gd").new()
var playing := false
var quality := 1
var target := 30
var sample_time := 0.0
var frames := 0
var props := Node3D.new()
var graphics: Array[MultiMeshInstance3D] = []

func _ready():
	print("CHRONOS ",RenderingServer.get_current_rendering_method())
	rng.seed = 194112
	add_child(props)
	_lighting()
	_materials()
	_ground()
	for c in CABINS:
		_house(c)
	_garden()
	_vegetation()
	add_child(observer)
	observer.position = Vector3(1.35, height(1.35,8)+.06, 8)
	observer.rotation.y = .24
	observer.camera.fov = 58
	observer.camera.rotation.x = .04
	add_child(doc)
	doc.setup(self)
	_profile(doc.save.get_value("story","profile",1))
	_fps(doc.save.get_value("story","fps",30))
	if ResourceLoader.exists("res://interface.gd"):
		ui=load("res://interface.gd").new()
		ui.doc=doc
		ui._profile=quality
		ui._fps=target
		add_child(ui)
		get_window().size_changed.connect(_resize)
		ui.start.connect(_play)
		ui.home.connect(_menu)
		ui.profile_changed.connect(_profile)
		ui.fps_changed.connect(_fps)
		_menu()
	else:
		_play()
	if OS.get_cmdline_user_args().has("--capture"):
		_capture()

func _resize():
	var size=get_window().size
	var portrait=size.y>size.x if OS.has_feature("web") or not OS.has_feature("mobile") else not playing
	get_window().content_scale_size=Vector2i(540,1170) if portrait else Vector2i(1170,540)
	if not playing:
		observer.camera.rotation.y=.23 if portrait else 0
	else:
		observer.camera.rotation.y=0

func _menu():
	if playing:doc.leave()
	playing=false
	observer._reset_controls()
	observer.process_mode=Node.PROCESS_MODE_DISABLED
	_resize()
	if OS.has_feature("mobile"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_PORTRAIT)
	Engine.max_fps=20
	ui.menu()

func _play():
	playing=true
	observer.process_mode=Node.PROCESS_MODE_INHERIT
	_resize()
	if OS.has_feature("mobile"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	Engine.max_fps=target
	if ui: ui.play()
	doc.begin()

func _fps(value:int):
	target=value
	if playing: Engine.max_fps=value

func _profile(level:int):
	quality=level
	get_viewport().scaling_3d_scale=[.70,.84,1.0][quality]
	get_viewport().msaa_3d=Viewport.MSAA_DISABLED if quality==0 else (Viewport.MSAA_4X if quality==2 else Viewport.MSAA_2X)
	sun.directional_shadow_max_distance=[25,44,64][quality]
	for item in graphics:
		var low=item.has_meta("distant")
		var cut=[23,35,47][quality]
		item.visibility_range_begin=cut if low else 0
		item.visibility_range_end=[83,120,168][quality] if low else cut
	_fps(target)

func _process(delta):
	if not playing: return
	sample_time+=delta
	frames+=1
	if sample_time<3.0: return
	var fps=frames/sample_time
	var v=get_viewport()
	var cap:float=[.70,.84,1.0][quality]
	if fps<target*.88: v.scaling_3d_scale=maxf(.60,v.scaling_3d_scale-.06)
	elif fps>target*.965: v.scaling_3d_scale=minf(cap,v.scaling_3d_scale+.025)
	frames=0
	sample_time=0

func _lighting():
	var world=WorldEnvironment.new()
	var sky=Sky.new()
	var hdri=PanoramaSkyMaterial.new()
	hdri.panorama=preload("res://art/winter_sky.hdr")
	sky.sky_material=hdri
	env.sky=sky
	env.background_mode=Environment.BG_SKY
	env.background_energy_multiplier=.72
	env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy=.64
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	env.tonemap_exposure=.92
	env.fog_enabled=true
	env.fog_light_color=Color("cad8e7")
	env.fog_density=.005
	env.fog_sky_affect=.26
	env.fog_sun_scatter=.3
	world.environment=env
	add_child(world)
	sun.rotation_degrees=Vector3(-19,44,0)
	sun.light_color=Color("ffe1b9")
	sun.light_energy=1.77
	sun.shadow_enabled=true
	sun.shadow_bias=.04
	sun.shadow_normal_bias=.85
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_blur=1.35
	add_child(sun)

func material(tint:String,rough:float=.85,prefix:String="")->StandardMaterial3D:
	var m=StandardMaterial3D.new()
	m.albedo_color=Color(tint)
	m.roughness=rough
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if prefix!="":
		var path="res://art/izba/"+prefix+"_"
		m.albedo_texture=load(path+"diff_1k.jpg")
		m.normal_enabled=true
		m.normal_texture=load(path+"nor_gl_1k.jpg")
		m.roughness_texture=load(path+"rough_1k.jpg")
	return m

func _materials():
	mats.Timber=material("ddd4c6",.91,"rough_wood")
	mats.Trim=material("d6c6b0")
	mats.Trim.normal_enabled=true
	mats.Trim.normal_texture=mats.Timber.normal_texture
	mats.Endgrain=material("afa18c")
	mats.Endgrain.albedo_texture=load("res://art/izba/endgrain.jpg")
	mats.Iron=material("46413e",.42)
	mats.Iron.metallic=.63
	mats.Brick=material("7b4a39")
	mats.Glass=material("344456",.16)
	mats.Glass.metallic=.72
	mats.Snow=material("ffffff",.93,"snow_02")
	for n in ["WinterBark","WinterFoliage"]:
		var m=material("ffffff")
		m.albedo_texture=load("res://art/trees/"+n+"_BaseColor.png")
		m.normal_enabled=true
		m.normal_texture=load("res://art/trees/"+n+"_Normal.png")
		if n=="WinterFoliage":
			var moving=ShaderMaterial.new()
			moving.shader=preload("res://branches.gdshader")
			moving.set_shader_parameter("leaves",m.albedo_texture)
			moving.set_shader_parameter("relief",m.normal_texture)
			mats[n]=moving
			continue
		mats[n]=m

func relief(x:float,z:float)->float:
	# DEM columns run north, rows east. In game +X is east and -Z north.
	var a=clampf(-z/5+64,0,127.999)
	var b=clampf(x/5+64,0,127.999)
	var i=floori(a)+129*floori(b)
	return lerpf(lerpf(dem[i],dem[i+1],fmod(a,1)),lerpf(dem[i+129],dem[i+130],fmod(a,1)),fmod(b,1))-dem[8320]

func terrace(x:float,z:float)->float:
	# Local grading for three yards. Never feed it back into the measured profile.
	return relief(x,z)*lerpf(.27,1.,smoothstep(20,66,Vector2(x,z).length()))

func lane(x:float,z:float)->float:
	return absf(x-(2.15+1.6*sin(z*.133)))

func height(x:float,z:float)->float:
	var y=terrace(x,z)
	var d=lerpf(lane(x,z),4.0,smoothstep(30,58,absf(z)))
	var snow=.14*sin(x*.93+sin(z))+.075*cos(z*1.67+x)+.035*sin(x*3.1-z*2.7)
	y+=snow*(1-smoothstep(28,66,absf(z)))*smoothstep(1.35,3.8,d)+.25*smoothstep(1.2,2.7,d)
	y-=.065*exp(-pow((d-.73)*5,2))
	for c in CABINS:
		var distance=Vector2(x-c.x,z-c.y).length()
		if distance<8: y=lerpf(terrace(c.x,c.y)+.07,y,smoothstep(4.6,8,distance))
	return y

func _ground():
	var sky_map=load("res://art/sky_visibility.png").get_image()
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var axis=PackedFloat32Array()
	for i in range(-144,145):
		var a=abs(i)
		axis.append(sign(i)*(a*.26 if a<=108 else 28.08+pow((a-108)/36.0,2.25)*291.9))
	var n=axis.size()
	for j in n:
		var z=axis[j]
		for i in n:
			var x=axis[i]
			var y=height(x,z)
			var road=maxf(smoothstep(.9,2.5,lane(x,z)),smoothstep(30,58,absf(z)))
			var tint=Color("ccd1d5").lerp(Color.WHITE,road)
			for c in CABINS:
				var p=Vector2(x-c.x,z-c.y).rotated(c.z)
				var radius=maxf(absf(p.x),absf(p.y))
				if radius<8:
					var light=sky_map.get_pixel(int(64+p.x*8),int(64+p.y*8))
					tint*=light.linear_to_srgb().lerp(Color.WHITE,smoothstep(6,8,radius))
			if x< -45: tint=tint.lerp(Color("e5ebf1"),smoothstep(45,200,-x)*.5)
			st.set_color(tint)
			st.set_uv(Vector2(x,z)/3.3)
			st.add_vertex(Vector3(x,y,z))
			if i>0 and j>0:
				var k=j*n+i
				for p in [k-n-1,k-n,k,k-n-1,k,k-1]: st.add_index(p)
	st.generate_normals()
	st.generate_tangents()
	var floor_mesh=MeshInstance3D.new()
	floor_mesh.mesh=st.commit()
	var snow=mats.Snow.duplicate()
	snow.vertex_color_use_as_albedo=true
	snow.vertex_color_is_srgb=true
	snow.normal_scale=.69
	floor_mesh.material_override=snow
	add_child(floor_mesh)
	# Separate walkable surface. Filter snow ridges without baking them into steep steps.
	var surface=HeightMapShape3D.new()
	surface.map_width=225
	surface.map_depth=225
	var samples=PackedFloat32Array()
	for row in 225:
		for col in 225:
			var x=(col-112)*.75-46
			var z=(row-112)*.75-46
			var h=height(x,z)
			samples.append((.48*h+.13*(height(x-.38,z)+height(x+.38,z)+height(x,z-.38)+height(x,z+.38)))/.75)
	surface.map_data=samples
	var ground=StaticBody3D.new()
	var shape=CollisionShape3D.new()
	shape.shape=surface
	ground.add_child(shape)
	ground.position=Vector3(-46,0,-46)
	ground.scale=Vector3.ONE*.75
	add_child(ground)

func box(parent:Node3D,center:Vector3,size:Vector3):
	var body=StaticBody3D.new()
	var shape=CollisionShape3D.new()
	shape.shape=BoxShape3D.new()
	shape.shape.size=size
	body.add_child(shape)
	body.position=center
	parent.add_child(body)

func decorate(model:Node3D):
	for part in model.find_children("*","MeshInstance3D",true,false):
		for i in part.mesh.get_surface_count():
			var key=part.mesh.surface_get_material(i).resource_name
			if key.is_empty():continue
			part.mesh.surface_set_material(i,mats[key])

func _house(c:Vector3):
	var h=IZBA.instantiate()
	decorate(h)
	h.position=Vector3(c.x,terrace(c.x,c.y)-.12,c.y)
	h.rotation.y=c.z
	props.add_child(h)
	box(h,Vector3(0,1.58,0),Vector3(6.44,3.2,8.44))
	box(h,Vector3(4.04,1.3,-1.92),Vector3(1.96,2.60,1.74))

func _garden():
	for p in [Vector3(-10,1,0),Vector3(-7,1,0),Vector3(-4,1,0),Vector3(-1,1,0),Vector3(7,4,1.57),Vector3(7,1,1.57),Vector3(7,-2,1.57),Vector3(7,-5,1.57),Vector3(7,-8,1.57),Vector3(7,-11,1.57)]:
		var f=FENCE.instantiate()
		decorate(f)
		f.position=Vector3(p.x,height(p.x,p.y)-.14,p.y)
		f.rotation.y=p.z
		f.rotation.z=clampf((height(p.x+1.5*cos(p.z),p.y-1.5*sin(p.z))-height(p.x-1.5*cos(p.z),p.y+1.5*sin(p.z)))/3,-.25,.25)
		props.add_child(f)
		box(f,Vector3(0,.65,0),Vector3(3,1.3,.24))

func _vegetation():
	for species in ["Spruce","Birch","Shrub","Grass"]:
		var model=load("res://art/trees/Winter"+species+".glb").instantiate()
		decorate(model)
		var transforms:Array[Transform3D]=[]
		var tree=species in ["Spruce","Birch"]
		var count=240 if tree else (110 if species=="Shrub" else 1150)
		for j in count:
			var r=rng.randf_range(14,150) if tree else rng.randf_range(2,34)
			var x=r*cos(j*2.4)
			var z=r*sin(j*2.4)
			if tree and j<6:
				var pos=([Vector2(-13,-4),Vector2(-15,3),Vector2(12,9),Vector2(14,-4),Vector2(6,-26),Vector2(-9,-16)] if species=="Spruce" else [Vector2(6.4,6),Vector2(-6.3,3.8),Vector2(-12,5),Vector2(8,-5),Vector2(-4,-15),Vector2(6,-12)])[j]
				x=pos.x
				z=pos.y
			if lane(x,z)<2.16 or (x>-1 and x<6 and z>-20 and z<11):continue
			if z< -35 and absf(x)<40:continue
			var blocked=false
			for c in CABINS:
				if Vector2(x-c.x,z-c.y).length()<5.55:blocked=true
			if blocked:continue
			var size=rng.randf_range(.62,1.32)
			var at=Vector3(x,height(x,z)-.06,z)
			var rotation_angle=rng.randf()*TAU
			# Consume the original random sequence before thinning distant tiles.
			if z< -127 or (x< -103 and absf(z+90)<20) or Vector2(x-20.8,z+19).length()<4:continue
			transforms.append(Transform3D(Basis(Vector3.UP,rotation_angle).scaled(Vector3.ONE*size),at))
			if tree and x>=-123 and x<31 and z<=31:
				var trunk=StaticBody3D.new()
				var collider=CollisionShape3D.new()
				collider.shape=CylinderShape3D.new()
				collider.shape.radius=(.128 if species=="Birch" else .18)*size
				collider.shape.height=4
				trunk.add_child(collider)
				trunk.position=at+Vector3.UP*1.8
				add_child(trunk)
		var groups={}
		for t in transforms:
			var tile=Vector2i(floori(t.origin.x/16),floori(t.origin.z/16))
			if not groups.has(tile):groups[tile]=[]
			groups[tile].append(t)
		for part in model.find_children("*","MeshInstance3D",true,false):
			var far=part.name.ends_with("LOD1")
			if far and not tree:continue
			for tile in groups:
				if tree and not far and Vector2(tile).length()>8.5 and (tile.x< -9 or tile.y< -9):continue
				var batch=MultiMeshInstance3D.new()
				var multi=MultiMesh.new()
				multi.transform_format=MultiMesh.TRANSFORM_3D
				multi.mesh=part.mesh
				var group=groups[tile]
				multi.instance_count=group.size()
				for i in group.size():multi.set_instance_transform(i,group[i])
				batch.multimesh=multi
				batch.set_meta("species",species)
				if far or not tree:batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if far:batch.set_meta("distant",true)
				if tree:graphics.append(batch)
				else:batch.visibility_range_end=34
				props.add_child(batch)
		model.free()

func _notification(what):
	if playing and what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT]:
		doc.store()

func _capture():
	for i in 8:await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("CHRONOS_CAPTURE")+"/view3.png")
	if OS.get_cmdline_user_args().has("--portrait"):
		get_tree().quit()
		return
	_play()
	if OS.get_cmdline_user_args().has("--cinematic"):_profile(2)
	if OS.get_cmdline_user_args().has("--performance"):_profile(0)
	for index in 3:
		if index>0:
			var p=[Vector2(1.35,8),Vector2(3,2),Vector2(-2,10)][index]
			observer.position=Vector3(p.x,height(p.x,p.y)+.04,p.y)
			observer.rotation.y=[.34,.04,.62][index]
		for i in 12: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var file=OS.get_environment("CHRONOS_CAPTURE")+"/view"+str(index)+".png"
		print("capture ",file," ",get_viewport().get_texture().get_image().save_png(file))
	get_tree().quit()
