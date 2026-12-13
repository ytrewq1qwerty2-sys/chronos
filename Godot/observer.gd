extends CharacterBody3D

const WALK_SPEED := 3.2
const ACCELERATION := 13.0
const MAX_PITCH := deg_to_rad(83.0)

var camera := Camera3D.new()
var _stick := Node2D.new()
var _move_touch := -1
var _look_touch := -1
var _dragging := false
var _axis := Vector2.ZERO
var _origin := Vector2.ZERO
var _radius := 58.0
var _pending := Vector2.ZERO
var _speed := Vector2.ZERO
var _keys: Dictionary = {}


func _ready() -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.28
	shape.height = 1.83
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = shape.height * 0.5
	add_child(collider)
	floor_snap_length = 0.45
	floor_max_angle = deg_to_rad(48)
	max_slides = 8
	safe_margin = 0.003
	floor_constant_speed = true
	camera.position.y = 1.65
	camera.near = 0.055
	camera.far = 3000.0
	camera.fov = 70.0
	add_child(camera)
	camera.make_current()

	var overlay := CanvasLayer.new()
	add_child(overlay)
	overlay.add_child(_stick)
	_stick.hide()
	_stick.draw.connect(_draw_stick)
	get_viewport().size_changed.connect(_reset_controls)
	get_window().focus_exited.connect(_reset_controls)


func _draw_stick() -> void:
	_stick.draw_circle(Vector2.ZERO, _radius, Color(0.06, 0.08, 0.1, 0.32))
	_stick.draw_arc(Vector2.ZERO, _radius, 0.0, TAU, 64, Color(1, 1, 1, 0.47), 1.5, true)
	_stick.draw_circle(_axis * _radius * 0.63, _radius * 0.35, Color(1, 1, 1, 0.78), true, -1.0, true)


func _reset_controls() -> void:
	_keys.clear()
	_pending = Vector2.ZERO
	_speed = Vector2.ZERO
	velocity = Vector3.ZERO
	_axis = Vector2.ZERO
	_move_touch = -1
	_look_touch = -1
	_dragging = false
	_stick.hide()


func _safe_rect() -> Rect2:
	var viewport := get_viewport()
	var bounds := viewport.get_visible_rect()
	if not OS.has_feature("mobile"):
		return bounds
	var screen := Rect2(DisplayServer.get_display_safe_area())
	var safe := bounds.intersection(viewport.get_screen_transform().affine_inverse() * screen)
	return safe if safe.has_area() else bounds


func _begin_touch(id: int, point: Vector2) -> void:
	var safe := _safe_rect()
	if not safe.has_point(point):
		return
	var position_ratio := (point - safe.position) / safe.size
	if position_ratio.x < 0.47 and position_ratio.y > 0.44:
		if _move_touch != -1:
			return
		_move_touch = id
		_radius = minf(safe.size.x, safe.size.y) * 0.115
		var margin := Vector2.ONE * (_radius + 4.0)
		_origin = point
		_stick.position = point.clamp(safe.position + margin, safe.end - margin)
		_stick.show()
		_stick.queue_redraw()
	elif _look_touch == -1:
		_look_touch = id


func _look(delta: Vector2) -> void:
	var scale_factor := 2.35 / maxf(1.0, get_viewport().get_visible_rect().size.y)
	_pending += (delta * scale_factor).limit_length(0.32)


# Release even if a gesture ends over a GUI control. New gestures only begin after GUI dispatch.
func _input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	# Continue a gesture across HUD buttons once its finger has been claimed.
	if event is InputEventScreenDrag:
		if event.index == _move_touch:
			var raw: Vector2 = ((event.position - _origin) / _radius).limit_length()
			_axis = raw.normalized() * smoothstep(0.075, 0.88, raw.length())
			_stick.queue_redraw()
		elif event.index == _look_touch:
			_look(event.relative)
	elif event is InputEventScreenTouch and (not event.pressed or event.canceled):
		if event.index == _move_touch:
			_move_touch = -1
			_axis = Vector2.ZERO
			_stick.hide()
		if event.index == _look_touch:
			_look_touch = -1
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_dragging = false
	elif event is InputEventKey and not event.pressed:
		_keys.erase(event.physical_keycode)


func _unhandled_input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch and event.pressed and not event.canceled:
		_begin_touch(event.index, event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
	elif event is InputEventMouseMotion and _dragging:
		_look(event.relative)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode in [KEY_W, KEY_A, KEY_S, KEY_D]:
			_keys[event.physical_keycode] = true


func _physics_process(delta: float) -> void:
	var turn := _pending * (1.0 - exp(-32.0 * delta))
	_pending -= turn
	rotate_y(-turn.x)
	camera.rotation.x = clampf(camera.rotation.x - turn.y, -MAX_PITCH, MAX_PITCH)
	var keyboard := Vector2(int(_keys.has(KEY_D)) - int(_keys.has(KEY_A)),
			int(_keys.has(KEY_S)) - int(_keys.has(KEY_W)))
	var input := (keyboard + _axis).limit_length()
	var desired := global_basis * Vector3(input.x, 0, input.y) * WALK_SPEED
	_speed = _speed.move_toward(Vector2(desired.x, desired.z), ACCELERATION * delta)
	# Fade only the outward component at the edge of the surveyed patch.
	velocity.x = _speed.x * smoothstep(0.0,1.8,30-position.x if _speed.x>0 else position.x+122)
	velocity.z = _speed.y * smoothstep(0.0,1.8,30-position.z if _speed.y>0 else position.z+122)
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity += get_gravity() * delta
	move_and_slide()
	var pos := global_position
	var edge := minf(minf(pos.x+122,30.0-pos.x), minf(pos.z + 122.0, 30.0 - pos.z))
	if edge < 1.8:
		pos.x = clampf(pos.x, -122, 30)
		pos.z = clampf(pos.z, -122, 30)
		global_position = pos
