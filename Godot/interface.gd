extends CanvasLayer

signal start
signal home
signal profile_changed(profile: int)
signal fps_changed(fps: int)

const PROFILES := ["Performance", "Balanced", "Cinematic"]
const INK := Color("11161e")
const WHITE := Color("f7f8fa")
const MUTED := Color("c6ccd4")

var _profile := 1
var _fps := 30
var _playing := false
var _settings := false
var _page := Control.new()
var _fade: Tween


func _ready() -> void:
	layer = 8
	add_child(_page)
	_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(_layout, CONNECT_DEFERRED)


func menu() -> void:
	_playing = false
	_settings = false
	_layout.call_deferred()


func play() -> void:
	_playing = true
	_settings = false
	_layout.call_deferred()


func _safe_rect() -> Rect2:
	var viewport := get_viewport()
	var bounds := viewport.get_visible_rect()
	if OS.has_feature("mobile"):
		var screen := Rect2(DisplayServer.get_display_safe_area())
		var safe := bounds.intersection(viewport.get_screen_transform().affine_inverse() * screen)
		if safe.has_area():
			return safe
	return bounds


func _layout() -> void:
	if _fade and _fade.is_valid():
		_fade.kill()
	for child in _page.get_children():
		child.free()
	var safe := _safe_rect()
	if _playing:
		_hud(safe)
	elif _settings:
		_options(safe)
	else:
		_cover(safe)


func _font(weight: float, tracking := 0) -> FontVariation:
	var font := FontVariation.new()
	font.base_font = ThemeDB.fallback_font
	font.variation_embolden = weight
	font.spacing_glyph = tracking
	return font


func _text(content: String, at: Vector2, height: int, color := WHITE, weight := 0.0, tracking := 0) -> Label:
	var label := Label.new()
	label.position = at
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", _font(weight, tracking))
	label.add_theme_font_size_override("font_size", height)
	label.add_theme_color_override("font_color", color)
	label.text = content
	_page.add_child(label)
	return label


func _surface(color: Color, radius: int) -> StyleBoxFlat:
	var bg := StyleBoxFlat.new()
	bg.bg_color = color
	bg.set_corner_radius_all(radius)
	bg.corner_detail = 12
	return bg


func _button(caption: String, rect: Rect2, action: Callable, primary := false, font_size := 21) -> Button:
	var button := Button.new()
	button.text = caption
	button.position = rect.position
	button.size = rect.size
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var fill := WHITE if primary else Color(0.055, 0.075, 0.1, 0.72)
	var radius := int(rect.size.y / 2)
	button.add_theme_font_override("font", _font(0.66))
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_stylebox_override("normal", _surface(fill, radius))
	button.add_theme_stylebox_override("hover", _surface(fill.lightened(0.075), radius))
	button.add_theme_stylebox_override("pressed", _surface(fill.darkened(0.16), radius))
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(key, INK if primary else WHITE)
	button.pressed.connect(action)
	_page.add_child(button)
	return button


func _shade(bottom_start: float) -> void:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.23, bottom_start, lerpf(bottom_start, 1.0, 0.59), 1.0])
	gradient.colors = PackedColorArray([
		Color("060c158a"), Color("060c1500"), Color("060c1500"),
		Color("060c15bc"), Color("060c15f7")
	])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 2
	texture.height = 512
	texture.fill_to = Vector2.DOWN
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _cover(safe: Rect2) -> void:
	var portrait := safe.size.y > safe.size.x
	var margin := 34.0 if portrait else 42.0
	var left := safe.position.x + margin
	var top := safe.position.y + 14
	var bottom := safe.end.y - (40 if portrait else 26)
	_shade(0.44 if portrait else 0.24)
	_text("CHRONOS", Vector2(left, top + 16), 19, WHITE, 0.74, 4)
	var settings := _button("", Rect2(safe.end.x - margin - 58, top, 58, 58), _toggle_settings)
	settings.tooltip_text = "Настройки"
	settings.draw.connect(func():
		for i in range(3):
			var y := 20 + i * 9
			var x := 34 if i == 1 else 24
			settings.draw_line(Vector2(17, y), Vector2(41, y), WHITE, 2, true)
			settings.draw_circle(Vector2(x, y), 3.5, WHITE, true, -1, true)
	)
	var width := minf(510, safe.size.x - 2 * margin) if portrait else 262.0
	var title := "Перемиловская\nвысота" if portrait else "Перемиловская высота"
	var font_size := 57 if portrait else 47
	var available := safe.size.x - 2 * margin
	var typeface := _font(0.91, -1)
	while typeface.get_multiline_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > available:
		font_size -= 1
		if font_size <= 28:
			break
	var title_y := bottom - (310 if portrait else 212)
	var headline := _text(title, Vector2(left - 2, title_y), font_size, WHITE, 0.91, -1)
	headline.add_theme_constant_override("line_spacing", -9)
	_text("ПОДМОСКОВЬЕ    ·    ЗИМА 1941 ГОДА", Vector2(left, title_y - 34), 15, WHITE, 0.48, 1)
	_text("Планировка дворов условна.", Vector2(left, bottom - (144 if portrait else 134)), 19, MUTED)
	var enter := _button("     Погрузиться", Rect2(left, bottom - 70, width, 70), start.emit, true, 23)
	enter.draw.connect(func():
		var p := enter.size / 2 - Vector2(91, 0)
		enter.draw_colored_polygon(PackedVector2Array([p + Vector2(-4,-10), p + Vector2(11,0), p + Vector2(-4,10)]), INK)
	)


func _toggle_settings() -> void:
	_settings = not _settings
	_layout.call_deferred()


func _select_profile(index: int) -> void:
	_profile = index
	profile_changed.emit(index)
	_layout.call_deferred()


func _select_fps(value: int) -> void:
	_fps = value
	fps_changed.emit(value)
	_layout.call_deferred()


func _options(safe: Rect2) -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color("070c14e5")
	_page.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var width := minf(482, safe.size.x - 48)
	var origin := safe.get_center() - Vector2(width / 2, 224)
	_text("Настройки", origin, 34, WHITE, 0.82)
	_text("Качество графики", origin + Vector2(0, 71), 18, MUTED)
	var third := (width - 12) / 3
	for i in range(3):
		_button(PROFILES[i], Rect2(origin + Vector2(i * (third + 6), 103), Vector2(third, 56)),
			_select_profile.bind(i), _profile == i, 17)
	_text("Частота кадров", origin + Vector2(0, 181), 18, MUTED)
	var half := (width - 6) / 2
	for i in range(2):
		var value := 30 * (i + 1)
		_button("%d FPS" % value, Rect2(origin + Vector2(i * (half + 6), 213), Vector2(half, 56)),
			_select_fps.bind(value), _fps == value, 18)
	_button("Готово", Rect2(origin + Vector2(0, 301), Vector2(width, 58)), _toggle_settings, true)
	_text("Godot Engine · Poly Haven · Copernicus DEM", origin + Vector2(0, 372), 14, MUTED)
	_button("Источники и лицензии", Rect2(origin + Vector2(0,401), Vector2(width,48)), func(): OS.shell_open("https://github.com/ytrewq1qwerty2-sys/chronos/tree/graphics-engine-migration/research"), false, 16)


func _hud(safe: Rect2) -> void:
	var back := _button("", Rect2(safe.position + Vector2(18, 12), Vector2(58, 58)), home.emit)
	back.tooltip_text = "К событиям"
	back.draw.connect(func():
		back.draw_polyline(PackedVector2Array([Vector2(33,18), Vector2(22,29), Vector2(33,40)]), WHITE, 3, true)
	)
	var touch := DisplayServer.is_touchscreen_available()
	var copy := "Слева движение   ·   Справа обзор" if touch else "WASD для ходьбы   ·   Ведите мышью с зажатой кнопкой для обзора"
	if touch and safe.size.y>safe.size.x: copy = "Поверните телефон горизонтально"
	var hint := _text(copy, Vector2.ZERO, 17)
	var bg := _surface(Color("09101cc8"), 25)
	bg.content_margin_left = 22
	bg.content_margin_right = 22
	bg.content_margin_top = 12
	bg.content_margin_bottom = 12
	hint.add_theme_stylebox_override("normal", bg)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.size.x = minf(680, safe.size.x - 56)
	hint.reset_size()
	hint.size.x = minf(680, safe.size.x - 56)
	hint.position = Vector2(safe.get_center().x - hint.size.x / 2, safe.end.y - 82)
	_fade = create_tween()
	_fade.tween_interval(4.5)
	_fade.tween_property(hint, "modulate:a", 0.0, 0.6)
	_fade.parallel().tween_property(back, "modulate:a", 0.65, 0.6)
	_fade.tween_callback(hint.hide)
