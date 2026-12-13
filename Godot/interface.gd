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
var doc
var panel := ""
var label: Label
var track: ColorRect
var insert:Control
var archive_index:=0
var record:=0
var point:Button
var nearest:=-1
var guide_until:=0


func _ready() -> void:
	layer = 8
	add_child(_page)
	_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(_layout, CONNECT_DEFERRED)


func menu() -> void:
	panel=""
	_playing = false
	_settings = false
	_layout.call_deferred()


func play() -> void:
	guide_until=Time.get_ticks_msec()+5200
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
	label=null
	point=null
	track=null
	insert=null
	for child in _page.get_children():
		child.free()
	var safe := _safe_rect()
	if _settings:
		_options(safe)
	elif _playing:
		if panel=="":_hud(safe)
		else:_sheet(safe)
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
	_button("Для класса",Rect2(safe.end.x-margin-222,top,154,58),_school,false,18)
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
	_text("БИТВА ЗА МОСКВУ    ·    1941", Vector2(left, title_y - 34), 15, WHITE, 0.48, 1)
	var length=0.
	for clip in doc.soundtracks:length+=clip.get_length()
	_text("8 глав   ·   %d мин %02d с   ·   Реконструкция"%[int(length/60),roundi(length)%60], Vector2(left, bottom - (144 if portrait else 134)), 19, MUTED)
	var enter := _button("     Продолжить" if doc.seconds>0 or doc.chapter>0 else "     Погрузиться", Rect2(left, bottom - 70, width, 70), start.emit, true, 23)
	enter.draw.connect(func():
		var p := enter.size / 2 - Vector2(91, 0)
		enter.draw_colored_polygon(PackedVector2Array([p + Vector2(-4,-10), p + Vector2(11,0), p + Vector2(-4,10)]), INK)
	)


func _school():
	doc.school=true
	start.emit()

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
	var left=safe.position+Vector2(88,12)
	var w=minf(safe.size.x-(207 if doc.exploring else 313),340)
	var title="Прогулка · сегодня" if doc.exploring and doc.chapter>=6 else "Свободная прогулка" if doc.exploring else "%02d   %s"%[doc.chapter+1,doc.chapters[doc.chapter].title]
	if w<270:title="Главы   ·   %02d"%(doc.chapter+1)
	_button(title, Rect2(left,Vector2(w,58)),_open.bind("Главы"),false,17)
	if not doc.exploring:
		_button("Повтор" if doc.ended else ("Пуск" if doc.paused else "Пауза"),Rect2(safe.end.x-212,left.y,100,58),_pause,false,17)
	_button("Меню",Rect2(safe.end.x-105,left.y,89,58),_open.bind("Меню"),false,17)
	if safe.size.x>840:
		_button("Идти" if doc.cinema and not doc.exploring else "Кино",Rect2(safe.end.x-313,left.y,94,58),_action.bind("film"),false,17)
	if doc.cinema and not doc.exploring and doc.chapter in [1,3]:
		insert=Control.new()
		insert.position=Vector2(safe.get_center().x-222,safe.position.y+79)
		insert.size=Vector2(444,323)
		insert.mouse_filter=Control.MOUSE_FILTER_IGNORE
		_page.add_child(insert)
		var photo=TextureRect.new()
		photo.texture=preload("res://archive/669616.jpg") if doc.chapter==1 else preload("res://archive/133590.jpg")
		photo.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		photo.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		photo.mouse_filter=Control.MOUSE_FILTER_IGNORE
		photo.size=Vector2(444,289)
		insert.add_child(photo)
		var source=Label.new()
		source.text="Москва, 1941 · РИА · "+("А. Гаранин" if doc.chapter==1 else "Л. Доренский")+" · CC BY-SA 3.0"
		source.add_theme_stylebox_override("normal",_surface(Color("060b12e6"),4))
		source.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		source.size=Vector2(444,29)
		source.position.y=289
		source.add_theme_font_size_override("font_size",14)
		insert.add_child(source)
		insert.hide()
	if not doc.cinema or doc.exploring:
		point=_button("",Rect2(safe.get_center().x-145,safe.position.y+79,290,48),_inspect,false,16)
		point.hide()
	var rail=ColorRect.new()
	rail.position=left+Vector2(26,50)
	rail.size=Vector2(w-52,2)
	rail.color=Color("ffffff55")
	rail.mouse_filter=Control.MOUSE_FILTER_IGNORE
	rail.visible=not doc.exploring
	_page.add_child(rail)
	track=ColorRect.new()
	track.mouse_filter=Control.MOUSE_FILTER_IGNORE
	rail.add_child(track)
	label=_text("",Vector2.ZERO,19)
	label.hide()
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label.size.x=minf(safe.size.x-64,660)
	var style=_surface(Color("060b12ca"),16)
	style.set_content_margin_all(12)
	label.add_theme_stylebox_override("normal",style)
	label.position.x=safe.get_center().x-label.size.x/2

func caption(line:String,ratio:float):
	if not is_instance_valid(label):return
	track.size=Vector2(track.get_parent().size.x*ratio,2)
	var safe=_safe_rect()
	var pos:Vector3=doc.world.observer.position
	if is_instance_valid(point):
		nearest=-1
		var xz=Vector2(pos.x,pos.z)
		if doc.chapter>=6 and xz.distance_to(Vector2(20.8,-19))<8:nearest=14
		elif pos.x< -108:nearest=9
		elif pos.x< -88:nearest=10
		elif pos.x< -65:nearest=8
		elif xz.distance_to(Vector2(4.5,-2.5))<4:nearest=13
		elif xz.distance_to(Vector2(-6,-6))<9 or xz.distance_to(Vector2(12,-18))<9:nearest=12
		point.visible=nearest>=0 and safe.size.x>safe.size.y
		if nearest>=0:point.text="О месте   ·   "+doc.evidence[nearest].title
		elif Time.get_ticks_msec()<guide_until and safe.size.x>safe.size.y:
			point.visible=true
			point.text="Слева ходьба   ·   Справа обзор" if DisplayServer.is_touchscreen_available() else "WASD   ·   Обзор мышью"
			point.mouse_filter=Control.MOUSE_FILTER_IGNORE
		point.mouse_filter=Control.MOUSE_FILTER_STOP if nearest>=0 else Control.MOUSE_FILTER_IGNORE
	if safe.size.y>safe.size.x:line="Поверните телефон горизонтально"
	elif (doc.exploring or not doc.cinema) and (pos.x>28 or pos.x< -120 or pos.z>28 or pos.z< -120):line="Край доступной территории"
	elif doc.ended and not doc.exploring:line="Конец рассказа   ·   В меню доступна свободная прогулка"
	if is_instance_valid(insert):
		insert.visible=doc.seconds>=7 and doc.seconds<13
		insert.modulate.a=smoothstep(7,7.6,doc.seconds)*(1-smoothstep(12.4,13,doc.seconds))
	if label.text==line:return
	label.text=line
	label.visible=line!=""
	label.size.y=0
	label.position.y=safe.end.y-label.size.y-18

func _pause():
	if doc.ended:doc.jump(doc.chapter)
	else:
		doc.paused=not doc.paused
		doc.refresh()

func _open(tab:String):
	if tab=="Карта" and panel!="Карта":era=int(doc.chapter>=6)
	panel=tab
	doc.blocked=tab!=""
	if tab=="Архив":archive_index=doc.chapter
	if tab=="Источники":record=doc.chapter
	doc.refresh()

func _action(key:String):
	match key:
		"walk":
			doc.exploring=not doc.exploring
			if not doc.exploring:
				doc.ambient_time=doc.seconds
				doc.people.sync(doc.chapter,doc.seconds)
		"film":
			doc.cinema=not (doc.cinema and not doc.exploring)
			doc.exploring=false
		"mute":doc.muted=not doc.muted
		"sub":doc.subtitles=not doc.subtitles
		"epoch":
			panel=""
			doc.cinema=false
			doc.jump(2 if doc.chapter>=6 else 7)
			_travel(3)
			return
		"options":
			_toggle_settings()
			return
	_open("Меню" if key in ["mute","sub"] else "")
	doc.store()

func _sheet(safe:Rect2):
	var bg=ColorRect.new()
	bg.color=Color("090e17ee")
	_page.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var portrait=safe.size.y>safe.size.x
	var width=minf(870,safe.size.x-44)
	var origin=safe.get_center()-Vector2(width/2,360 if portrait else 224)
	_text(panel,origin,30,WHITE,.76)
	_button("Закрыть",Rect2(origin+Vector2(width-116,0),Vector2(116,50)),_open.bind(""),false,17)
	if panel!="Меню":
		_button("Меню",Rect2(origin+Vector2(width-217,0),Vector2(96,50)),_open.bind("Меню"),false,17)
	origin.y+=65
	if panel=="Класс":
		_classroom(origin,width,portrait)
		return
	if panel=="Источники":
		_evidence(origin,width,portrait)
		return
	if panel=="Архив":
		_archive(origin,width,portrait)
		return
	if panel=="Карта":
		_map(origin,width,portrait)
		return
	var actions=["Главы","Архив","Карта","walk","film","epoch","mute","sub","options","replay","Источники","Класс"]
	var captions=["Главы","Архив","Карта","К рассказу" if doc.exploring else "Свободная прогулка","Ручная камера" if doc.cinema and not doc.exploring else "Кинокамера","В 1941 год" if doc.chapter>=6 else "В наши дни","Включить звук" if doc.muted else "Выключить звук","Скрыть субтитры" if doc.subtitles else "Показать субтитры","Настройки","Повторить главу","Источники","Для класса · QR"]
	var columns=1 if portrait else 2
	var w=(width-12*(columns-1))/columns
	for i in (8 if panel=="Главы" else actions.size()):
		var rect=Rect2(origin+Vector2(i%columns*(w+12),floori(float(i)/columns)*61),Vector2(w,57))
		if panel=="Главы":
			_button("%02d    %s"%[i+1,doc.chapters[i].title],rect,_select.bind(i),doc.chapter==i,18)
		else:
			var action=actions[i]
			var fn=_open.bind(action) if i<3 or i>=10 else _action.bind(action)
			_button(captions[i],rect,_select.bind(doc.chapter) if action=="replay" else fn,false,18)
	if panel=="Главы":
		var y=origin.y+(530 if portrait else 268)
		_button("−10 с",Rect2(origin.x,y,96,55),_seek.bind(-10),false,17)
		_button("+10 с",Rect2(origin.x+106,y,96,55),_seek.bind(10),false,17)
		_text("%d / %d с"%[doc.seconds,doc.voice.stream.get_length()],Vector2(origin.x+225,y+14),18)

func _select(i:int):
	panel=""
	doc.jump(i)

func _seek(by:int):
	panel=""
	doc.jump(doc.chapter,doc.seconds+by)

func _paragraph(content:String,at:Vector2,width:float,size:int):
	var l=_text("",at,size,MUTED)
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	l.size=Vector2(width,0)
	l.text=content
	return l

func _browse(step:int):
	archive_index=posmod(archive_index+step,8)
	_layout.call_deferred()

func _archive(origin:Vector2,width:float,portrait:bool):
	var d=doc.chapters[archive_index]
	var photo=TextureRect.new()
	var second=archive_index in [1,3,5,7]
	photo.texture=preload("res://archive/133590.jpg") if second else preload("res://archive/669616.jpg")
	photo.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	photo.position=origin
	photo.size=Vector2(width if portrait else width*.42,206)
	_page.add_child(photo)
	var credit="Москва · Санитарная дружина\nЛ. Доренский · РИА №133590" if second else "Москва · Читатель газеты\nА. Гаранин · РИА №669616"
	_paragraph(credit+" · 1941",origin+Vector2(0,211),photo.size.x,15)
	_button("Фото · CC BY-SA 3.0",Rect2(origin+Vector2(0,258),Vector2(215,45)),OS.shell_open.bind("https://creativecommons.org/licenses/by-sa/3.0/"),false,15)
	var start=origin+Vector2(0,316) if portrait else origin+Vector2(photo.size.x+22,0)
	var w=width+origin.x-start.x
	_text("%02d    %s"%[archive_index+1,d.title],start,23,WHITE,.65)
	_paragraph(d.note,start+Vector2(0,44),w,17)
	_button("Источник",Rect2(start+Vector2(0,209),Vector2(130,51)),OS.shell_open.bind(d.url),false,17)
	_button("Оценка",Rect2(start+Vector2(142,209),Vector2(120,51)),_record.bind(archive_index),false,17)
	_paragraph(d.source,start+Vector2(0,264),w,14)
	var y=origin.y+(650 if portrait else 328)
	_button("Назад",Rect2(origin.x,y,113,52),_browse.bind(-1),false,17)
	_button("Смотреть",Rect2(origin.x+width/2-77,y,154,52),_select.bind(archive_index),true,17)
	_button("Далее",Rect2(origin.x+width-113,y,113,52),_browse.bind(1),false,17)

var era:=0

func _era(i:int):
	era=i
	_open("Карта")

func _view(i:int):
	doc.cinema=true
	_select(i)

func _map(origin:Vector2,width:float,portrait:bool):
	var side=minf(310 if portrait else 366,width if portrait else width*.45)
	var map=TextureRect.new()
	map.texture=load("res://art/modern.png" if era==1 else "res://art/1941.png")
	map.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	map.position=origin+Vector2((width-side)/2 if portrait else 0.,0)
	map.size=Vector2.ONE*side
	_page.add_child(map)
	var marker=Control.new()
	map.add_child(marker)
	var pos:Vector3=doc.world.observer.position
	var dot=Vector2(pos.x+2200,pos.z+1200)*side/3200
	marker.draw.connect(func():
		marker.draw_circle(dot,10,Color("214d8a44"))
		marker.draw_circle(dot,7,WHITE)
		marker.draw_circle(dot,5,Color("1854ab"))
	)
	var start=origin+Vector2(0,side+10) if portrait else origin+Vector2(side+24,0)
	var space=width+origin.x-start.x
	var third=(space-16)/3
	for i in 3:
		_button(["1941","Сегодня","События"][i],Rect2(start+Vector2(i*(third+8),0),Vector2(third,49)),_era.bind(i),era==i,17)
	if era==2:
		_paragraph("Битва за Москву   /   1941 год\nВыберите дату для показа главы.",start+Vector2(0,64),space,17)
		for i in 3:
			_button(["30 сентября    Начало битвы","Конец ноября    Два берега","5–6 декабря    Контрнаступление"][i],Rect2(start+Vector2(0,121+54*i),Vector2(space,48)),_view.bind([1,2,4][i]),false,16)
		_button("Обзорная карта · 1981 ↗",Rect2(start+Vector2(0,286),Vector2(space,48)),OS.shell_open.bind("https://www.prlib.ru/node/400106"),false,16)
		return
	var past=era==0
	_text("Схема по листам 1941 года" if past else "Современная схема",start+Vector2(0,64),21,WHITE,.6)
	_paragraph("Канал разделяет Яхрому и Перемилово. Коричневым показана застройка, синей точкой — место прогулки. Дворы условны." if past else "На высоте появился мемориал. Канал получил имя Москвы. Синяя точка — место прогулки. Плита в игре условна.",start+Vector2(0,99),space,17)
	var half=(space-10)/2
	var photo="https://moskva-volga.ru/gallery/picture.php?/1208/category/51" if past else "https://savelrr.ru/content/oldmedia/gallery/yahroma04.jpg"
	var actions=[_view.bind(2 if past else 7),OS.shell_open.bind(photo),_travel.bind(0),_travel.bind(1),_record.bind(24+era),_travel.bind(2)]
	for i in 6:
		var caption=["Панорама 3D","Аэрофото 1942 ↗" if past else "Фото долины ↗","Улица","Обзор долины","Как проверяли","Место памяти"][i]
		_button(caption,Rect2(start+Vector2(i%2*(half+10),184+floori(i/2.)*55),Vector2(half,49)),actions[i],i==0,16)

func _travel(i:int):
	var p=[Vector2(1.35,8),Vector2(-115,-90),Vector2(20,-13),Vector2(20,-13)][i]
	var player=doc.world.observer
	player.position=Vector3(p.x,doc.world.height(p.x,p.y)+.24,p.y)
	player.rotation.y=[.24,2.13,-.16,-.16][i]
	player.camera.rotation.x=[.04,-.12,0.,0.][i]
	player.reset_physics_interpolation()
	doc.cinema=false
	if i==2 and doc.chapter!=7:doc.jump(7)
	doc.exploring=true
	_open("")
	doc.store()

func _inspect():
	if nearest>=0:_record(nearest)

func _record(i:int):
	_open("Источники")
	record=posmod(i,doc.evidence.size())

func _evidence(at:Vector2,width:float,portrait:bool):
	var d=doc.evidence[record]
	var names={"A":"Несколько источников","B":"Один источник","C":"Вероятный облик","D":"Художественное решение","X":"Данных недостаточно"}
	_text("%02d / %02d    %s"%[record+1,doc.evidence.size(),d.title],at,20 if portrait else 22,WHITE,.76)
	_text(d.grade+"   ·   "+names[d.grade],at+Vector2(0,41),18,Color("eed6a9"),.52)
	_paragraph(d.why,at+Vector2(0,85),width,18)
	_paragraph(d.limits,at+Vector2(0,235 if portrait else 170),width,17)
	_paragraph(d.author+"   ·   "+d.date,at+Vector2(0,376 if portrait else 239),width,16)
	var bottom=at.y+(508 if portrait else 307)
	_button("Назад",Rect2(at.x,bottom,104,55),_record.bind(record-1),false,17)
	_button("Источник",Rect2(at.x+width/2-78,bottom,156,55),OS.shell_open.bind(d.url),true,17)
	_button("Далее",Rect2(at.x+width-104,bottom,104,55),_record.bind(record+1),false,17)

func _classroom(at:Vector2,width:float,portrait:bool):
	var qr=TextureRect.new()
	qr.texture=preload("res://archive/school.png")
	qr.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	qr.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	qr.size=Vector2.ONE*(244 if portrait else 284)
	qr.position=at+Vector2((width-244)/2 if portrait else 0,0)
	_page.add_child(qr)
	var p=at+Vector2(0,255) if portrait else at+Vector2(314,0)
	var w=width if portrait else width-314
	_text("Откройте на телефоне",p,24,WHITE,.68)
	_paragraph("Сканируйте код камерой. Для прогулки ведите слева, для обзора — справа.",p+Vector2(0,41),w,17)
	_text("Громкость",p+Vector2(0,107),18)
	var slider=HSlider.new()
	slider.size=Vector2(w-140,48)
	slider.position=p+Vector2(130,97)
	slider.value=0 if doc.muted else doc.volume*100
	slider.value_changed.connect(func(value):
		doc.volume=value/100.
		doc.muted=false
		doc.apply_volume()
	)
	_page.add_child(slider)
	_button("Показ с начала",Rect2(p+Vector2(0,166),Vector2(w,55)),_restart,true,18)
	_button("Источники",Rect2(p+Vector2(0,233),Vector2(w,55)),_open.bind("Источники"),false,18)
	_paragraph("Пробел — пауза. Стрелки — смена главы.",p+Vector2(0,310),w,16)

func _restart():
	panel=""
	doc.school=true
	doc.cinema=true
	doc.jump(0)

func _unhandled_key_input(event):
	if not _playing or not event.pressed or event.echo or _settings:return
	match event.keycode:
		KEY_ESCAPE:
			_open("Меню" if panel=="" else "")
		KEY_SPACE:
			if panel=="" and not doc.exploring:_pause()
		KEY_LEFT,KEY_RIGHT:
			if panel=="":_select(clampi(doc.chapter+(-1 if event.keycode==KEY_LEFT else 1),0,7))
		KEY_HOME:_restart()
