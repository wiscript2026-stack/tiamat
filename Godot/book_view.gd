extends "res://view.gd"

const Catalog := preload("res://catalog.gd")
const Texts := preload("res://excerpts.gd")
const Rules := preload("res://reading_rules.gd")
const INK := Color("071a30")
const SKY := Color("a3c8e4")
const GOLD := Color("ffce8f")
const RULE := Color("77b5dc47")
const CARD := Color("0e2744")

const Collection := preload("res://collection.gd")
var collection: Collection

# LineEdit owns the IME and caret. Include the underlined syllable in the
# live filter only, without feeding it back into the editable or saved text.
class SearchEntry extends LineEdit:
	signal query_changed(value: String)
	var composing := false

	func _init() -> void:
		text_changed.connect(func(_value: String): _refresh_query())
		editing_toggled.connect(func(editing: bool):
			if not editing and composing: _publish_query("")
		)

	func _notification(what: int) -> void:
		if what==NOTIFICATION_OS_IME_UPDATE and has_focus():
			# Read the caret after LineEdit has processed this IME update.
			_refresh_query.call_deferred()

	func _refresh_query() -> void:
		if not editable or not is_visible_in_tree(): return
		_publish_query(DisplayServer.ime_get_text() if has_focus() and has_ime_text() else "")

	func _publish_query(preedit: String) -> void:
		if max_length>0: preedit=preedit.left(maxi(0,max_length-text.length()))
		composing=not preedit.is_empty()
		query_changed.emit(text.insert(caret_column,preedit))

func start(controller) -> void:
	super.start(controller)
	collection=game.jobs.collection

func setup_search(entry: LineEdit, rect: Rect2) -> void:
	add_child(entry)
	entry.position=rect.position
	entry.size=rect.size
	entry.clear_button_enabled=true
	entry.max_length=42
	entry.add_theme_font_override("font",ui_font)
	entry.add_theme_font_size_override("font_size",16)
	entry.add_theme_color_override("font_color",WHITE)
	entry.add_theme_color_override("font_placeholder_color",SKY)
	entry.add_theme_color_override("caret_color",MINT)
	for key in ["normal","focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color=Color("08192e")
		style.set_border_width_all(1)
		style.border_color=MINT if key=="focus" else Color("365d80")
		style.set_corner_radius_all(9)
		style.content_margin_left=16
		style.content_margin_right=12
		entry.add_theme_stylebox_override(key,style)
	entry.text_submitted.connect(func(_text: String): entry.release_focus())

func _cover(p: Vector2, code: String, factor: float) -> void:
	# A pocket-sized illustration generated from the edition identity.
	draw_set_transform(p,0,Vector2.ONE*factor)
	var serial := Catalog.BOOKS.keys().find(Catalog.stack(code))
	var extra := code.contains(".")
	var number := code.get_slice(".",1).to_int() if extra else 0
	var colors := [Color("6760b1"),Color("247e90"),Color("b36351"),Color("4268ac"),Color("217a73")]
	var cover: Color = colors[serial%colors.size()]
	if extra:
		var hue := fposmod(.58+serial*.079+number*.382,1.0)
		cover=Color.from_hsv(hue,.62+number%3*.055,.55+number%4*.048)
	strip(Rect2(3,3,55,74),Color("050e20"),3)
	strip(Rect2(0,0,55,74),cover,3,Color(WHITE,.32))
	draw_rect(Rect2(4,67,50,5),Color("e4d8bf"))
	draw_line(Vector2(7,69),Vector2(53,69),Color("9d8e76"))
	var art := (serial*3+number*5)%9 if extra else serial%4
	if code in ["S-21","A-12"]: art=0
	if code=="S-20": art=3
	if code=="C-12": art=4
	match art:
		0:
			draw_circle(Vector2(32,30),12,Color("ffdc92"),true,-1,true)
			draw_circle(Vector2(37,26),10,cover,true,-1,true)
			for star in [Vector2(16,39),Vector2(40,47),Vector2(44,18),Vector2(20,15),Vector2(22,50)]:
				draw_circle(star,1.25,WHITE,true,-1,true)
		1:
			draw_circle(Vector2(36,22),8,Color("ffcc90"),true,-1,true)
			draw_colored_polygon(PackedVector2Array([Vector2(8,51),Vector2(24,24),Vector2(34,42),Vector2(43,33),Vector2(54,51)]),Color("93e6ce"))
		2:
			for j in 4:
				draw_arc(Vector2(31,32),6+4*j,-1.3+.5*j,3.8+.5*j,28,Color("ffdeac"),1.5,true)
		3:
			for j in 3:
				var wave := PackedVector2Array()
				for k in 37: wave.append(Vector2(13+k,25+j*8+sin(k*.29+j)*3))
				draw_polyline(wave,Color("b5f5f6"),1.5,true)
			draw_circle(Vector2(26,14),3.5,Color("c3eddc"),false,1,true)
		5:
			for row in 3:
				var tip := Vector2(31,13+12*row)
				stroke([tip+Vector2(-16,10),tip,tip+Vector2(16,10)],Color("ffe9b3"),2)
			draw_circle(Vector2(31,46),3,Color("c1f4de"))
		6:
			strip(Rect2(16,13,29,39),Color("fff4d4"),14)
			draw_rect(Rect2(16,34,29,18),Color("fff4d4"))
			draw_circle(Vector2(30,28),8,cover,true,-1,true)
			draw_line(Vector2(30,28),Vector2(30,52),cover,2)
		7:
			for n in 6:
				var tip := Vector2(31,32)+Vector2.from_angle(n*TAU/6)*11
				draw_circle(tip,7,Color("fee6b9"),false,1.6,true)
			draw_circle(Vector2(31,32),4,Color("ffbd79"))
		8:
			for n in 5:
				var x := 15+7*n
				var y := 50-((n*13+number)%24)
				draw_line(Vector2(x,y),Vector2(x,52),Color("fff0c9"),2)
				draw_circle(Vector2(x,y-5),3,Color("b0f3df"))
		4:
			draw_rect(Rect2(14,14,34,37),Color("f6d79a"))
			stroke([Vector2(17,39),Vector2(25,30),Vector2(34,35),Vector2(42,23)],Color("9f6347"),1.5)
			draw_circle(Vector2(42,23),3,Color("bb5945"),true,-1,true)
	draw_rect(Rect2(2,1,5,71),Color("04102166"))
	draw_line(Vector2(13,58),Vector2(47,58),Color(WHITE,.75))
	draw_set_transform(Vector2.ZERO)
