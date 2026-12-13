extends Node3D

var actors: Array[Node3D] = []
var trees: Array[AnimationTree] = []
var ground: Callable
var sled: Node3D
var ropes: Array[MeshInstance3D] = []
var walker: Skeleton3D

func setup(world):
	ground = world.height
	var wool := StandardMaterial3D.new()
	wool.vertex_color_use_as_albedo = true
	wool.roughness = .93
	for scene in ["Woodsman","Neighbor","Daughter","Sled"]:
		var actor = load("res://people/"+scene+".glb").instantiate()
		add_child(actor)
		for mesh in actor.find_children("*","MeshInstance3D",true,false):
			mesh.material_override = wool
		if scene == "Sled":
			sled = actor
			continue
		var idx = actors.size()
		actors.append(actor)
		actor.scale *= [1.0,.95,.72][idx]
		var rig = actor.find_children("*","Skeleton3D",true,false)[0]
		if idx == 0: walker = rig
		var player := AnimationPlayer.new()
		actor.add_child(player)
		var clip := Animation.new()
		clip.length = [1.12,6.1,5.3][idx]
		clip.loop_mode = Animation.LOOP_LINEAR
		var path = str(actor.get_path_to(rig))
		for joint in rig.get_bone_count():
			var bone = rig.get_bone_name(joint)
			var track = clip.add_track(Animation.TYPE_ROTATION_3D)
			clip.track_set_path(track,NodePath(path+":"+bone))
			for i in 33:
				var a = TAU*i/32.0
				var pose = _pose(idx,bone,a)
				clip.rotation_track_insert_key(track,clip.length*i/32.0,Quaternion.from_euler(pose))
		var bounce = clip.add_track(Animation.TYPE_POSITION_3D)
		clip.track_set_path(bounce,NodePath(path+":Pelvis"))
		for i in 33:
			var a = TAU*i/32.0
			var shift = Vector3(.018*sin(a),-.036-.016*cos(a*2),0) if idx==0 else Vector3(.012*sin(a),.007*sin(a*2),0)
			clip.position_track_insert_key(bounce,clip.length*i/32.0,Vector3(0,.91,0)+shift)
		var library := AnimationLibrary.new()
		library.add_animation("Daily",clip)
		player.add_animation_library("",library)
		var node := AnimationNodeAnimation.new()
		node.animation = "Daily"
		var graph := AnimationNodeBlendTree.new()
		graph.add_node("Cycle",node)
		graph.add_node("Clock",AnimationNodeTimeSeek.new())
		graph.connect_node("Clock",0,"Cycle")
		graph.connect_node("output",0,"Clock")
		var tree := AnimationTree.new()
		tree.tree_root = graph
		actor.add_child(tree)
		tree.anim_player = tree.get_path_to(player)
		tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		tree.active = true
		trees.append(tree)
	var cord = CylinderMesh.new()
	cord.height = 1.
	cord.top_radius = .008
	cord.bottom_radius = .008
	cord.radial_segments = 6
	cord.rings = 0
	var hemp = StandardMaterial3D.new()
	hemp.albedo_color = Color("80604b")
	cord.material = hemp
	for i in 2:
		var strand = MeshInstance3D.new()
		strand.mesh = cord
		ropes.append(strand)
		add_child(strand)
	sync(0,0.)

func _pose(index:int, bone:String, a:float) -> Vector3:
	var side = -1 if bone.ends_with("L") else 1
	var b = bone.trim_suffix("L").trim_suffix("R")
	if index == 0:
		var cycle = a if side==1 else a+PI
		var knee = .085 + .6*pow(maxf(0.,-sin(cycle+.32)),2)
		match b:
			"Chest": return Vector3(.107,.088*cos(a),.026*sin(a))
			"Head": return Vector3(-.052,-.057*cos(a),0)
			"Thigh": return Vector3(-.328*cos(cycle)-.54*knee,0,0)
			"Knee": return Vector3(knee,0,0)
			"Foot": return Vector3(.23*cos(cycle)-.34*knee,0,0)
			"Arm": return Vector3(.42 if side>0 else .34*cos(cycle),0,side*.08)
			"Elbow": return Vector3(-.19,0,0)
	else:
		var gesture = pow((1+sin(a))*.5,4)
		match b:
			"Chest": return Vector3(.035,.075*sin(a),.022*cos(a))
			"Head": return Vector3((.18 if index==1 else -.25)+.075*sin(a*3),.14*cos(a),.052*sin(a*2))
			"Arm": return Vector3(-.13-.29*gesture if side==1 else -.08,0,.065*side)
			"Elbow": return Vector3(-.48-1.11*gesture if side==1 else -.38,.08,-.29*side)
			"Foot": return Vector3(0,.12*side,0)
	return Vector3.ZERO

func _place(actor:Node3D,x:float,z:float,yaw:float):
	actor.position = Vector3(x,ground.call(x,z),z)
	actor.rotation.y = yaw

func sync(chapter:int,seconds:float):
	visible = chapter != 7
	if not visible: return
	var t = seconds+chapter*3.1
	_place(actors[1],4.6,-2.98,-.49)
	_place(actors[2],4.03,-1.98,2.7)
	# Straight sections joined by half circles, with a gentle curve following the lane.
	var phase = fposmod(t,32.+TAU)
	var turn = clampf(phase-16.,0.,PI)+clampf(phase-32.-PI,0.,PI)
	var z = 1.2-minf(phase,16.)+clampf(phase-16.-PI,0.,16.)-sin(turn)
	var x = 2.15+1.6*sin(z*.133)-cos(turn)
	var yaw = PI-turn+.21*cos(z*.133)*cos(turn)**2
	_place(actors[0],x,z,yaw)
	_place(sled,x-1.47*sin(yaw),z-1.47*cos(yaw),yaw)
	for i in trees.size():
		var tree = trees[i]
		var duration = tree.get_animation("Daily").length
		tree.set("parameters/Clock/seek_request",fposmod(t,duration))
		tree.advance(0.)

	# Keep both ropes attached to the animated mitten even when the sled is on a slope.
	var elbow = walker.get_bone_global_pose(walker.find_bone("ElbowR"))
	var hand = walker.global_transform * elbow * Vector3(.021,-.364,.01)
	for i in 2:
		var runner = sled.global_transform * Vector3(-.23 if i == 0 else .23,.18,.59)
		var dy = hand-runner
		var dx = dy.cross(Vector3.UP).normalized()
		var dz = dx.cross(dy).normalized()
		ropes[i].global_transform = Transform3D(Basis(dx,dy,dz), (runner+hand)*.5)
