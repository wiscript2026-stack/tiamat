extends Control

const KR := preload("res://art/Korean.ttf")
const BODY := 16
const SMALL := 14
const PATRON_LABEL := "도서관 이용자"
const MINT := Color("80fadb")
const CORAL := Color("ff9c8e")
const WHITE := Color("effaf9")
const PALE := Color("cadddd")
const DIM := Color("9ab5bc")
const FRAME := Rect2(0,0,1600,900)
var game
var bold := FontVariation.new()
var mono := SystemFont.new()
var ui_font := FontVariation.new()
var elapsed := 0.0

func start(controller) -> void:
	game = controller
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_font.base_font = KR
	ui_font.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 450}
	bold.base_font = KR
	bold.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 670}
	mono.font_names = PackedStringArray(["Consolas","Cascadia Mono","Lucida Console","DejaVu Sans Mono"])
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func handle(_event: InputEvent) -> void:
	pass

func hover(hand: bool) -> void:
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if hand else Input.CURSOR_ARROW)

func background(console_mode: bool) -> ShaderMaterial:
	var sky := ColorRect.new()
	add_child(sky)
	sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky.show_behind_parent = true
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://atmosphere.gdshader")
	mat.set_shader_parameter("console_mode", console_mode)
	sky.material = mat
	return mat

func label(s: String, x: float, y: float, px: int, color := WHITE, face: Font = null, align := HORIZONTAL_ALIGNMENT_LEFT, span := -1.0) -> void:
	if not face: face = ui_font
	var base := y + (face.get_ascent(px)-face.get_descent(px)) * .5
	draw_string(face,Vector2(x,round(base)),s,align,span,px,color)

func strip(box: Rect2, color: Color, radius := 8, edge := Color.TRANSPARENT, thickness := 1) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	if edge.a > 0:
		style.border_color = edge
		style.set_border_width_all(thickness)
	draw_style_box(style,box)

func stroke(points: Array, color: Color, width := 2.0) -> void:
	draw_polyline(PackedVector2Array(points),color,width,true)

func arrow(p: Vector2, color: Color, right := true) -> void:
	var dx := 6.0 if right else -6.0
	stroke([p+Vector2(-dx*.5,-7),p+Vector2(dx*.5,0),p+Vector2(-dx*.5,7)],color)

func mark(p: Vector2, scale_factor: float, color: Color) -> void:
	draw_set_transform(p,0,Vector2.ONE*scale_factor)
	draw_colored_polygon(PackedVector2Array([Vector2(0,-20),Vector2(-22,18),Vector2(-15.6,18),Vector2(0,-9),Vector2(8,5),Vector2(-5,5),Vector2(-8.2,10.5),Vector2(18,10.5)]),color)
	draw_colored_polygon(PackedVector2Array([Vector2(-9.5,12.5),Vector2(-12.7,18),Vector2(22,18),Vector2(18.8,12.5)]),color)
	draw_colored_polygon(PackedVector2Array([Vector2(0,-4),Vector2(-4,3),Vector2(4,3)]),color)
	draw_set_transform(Vector2.ZERO)

func keycap(key: String, desc: String, x: float, y: float, color := DIM) -> void:
	var w := maxf(24,mono.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,SMALL).x+12)
	strip(Rect2(x,y-11,w,22),Color("06131d50"),4,Color(color,.58))
	label(key,x,y,SMALL,color,mono,HORIZONTAL_ALIGNMENT_CENTER,w)
	label(desc,x+w+8,y,SMALL,color)

func reply_heading(result: Dictionary, x: int, y: int, width: int) -> void:
	var heading := "추가 확인 요청"
	var tint := Color("ffd395")
	if result.departed:
		heading = "대화 종료"
		tint = CORAL
	elif result.ended:
		heading = "임무 완료"
		tint = MINT
	label(heading,x,y,20,tint,bold)
	label("정확도  %d%%" % result.score,x+width-214,y,18,tint,bold,HORIZONTAL_ALIGNMENT_RIGHT,214)

func bookmark_icon(p: Vector2, tint: Color, filled: bool) -> void:
	var path := PackedVector2Array([p+Vector2(-7,-10),p+Vector2(7,-10),p+Vector2(7,10),p+Vector2(0,5),p+Vector2(-7,10)])
	if filled: draw_colored_polygon(path,tint)
	path.append(path[0])
	draw_polyline(path,tint,1.8,true)

func padlock(p: Vector2, tint: Color, scale_factor := 1.0) -> void:
	draw_set_transform(p,0,Vector2.ONE*scale_factor)
	draw_arc(Vector2(0,-3),6.5,PI,TAU,24,tint,2.5,true)
	for x in [-6.5,6.5]: draw_line(Vector2(x,-3),Vector2(x,0),tint,2.5,true)
	strip(Rect2(-10,-2,20,14),tint,3)
	draw_circle(Vector2(0,3.7),2,Color("09243a"),true,-1,true)
	draw_line(Vector2(0,4),Vector2(0,8),Color("09243a"),2,true)
	draw_set_transform(Vector2.ZERO)

func budget_icon(center: Vector2, tint: Color) -> void:
	var top := center+Vector2(0,-11)
	var left := center+Vector2(-10,-5.5)
	var right := center+Vector2(10,-5.5)
	var bottom := center+Vector2(0,11)
	draw_colored_polygon(PackedVector2Array([left,top,right,center]),Color(tint,.28))
	stroke([top,right,right+Vector2(0,11),bottom,left+Vector2(0,11),left,top],tint,1.5)
	stroke([left,center,right],tint,1.5)
	draw_line(center,bottom,tint,1.5,true)
	draw_circle(center,2.2,tint,true,-1,true)

func budget_receipt(box: Rect2) -> void:
	var jobs = game.jobs
	var reward: int = jobs.receipt.reward
	var reason := "근거 일부 인정" if reward>0 else "인정된 근거 없음"
	if jobs.receipt.solved:
		reason = "첫 답변으로 해결" if jobs.receipt.requests==0 else "답변을 보완해 해결"
	var tint := MINT if reward>0 else DIM
	var x := box.position.x
	var y := box.get_center().y
	var end := box.end.x
	strip(box,Color(tint,.065),9,Color(tint,.26))
	budget_icon(Vector2(x+26,y),tint)
	label("파라미터 예산",x+47,y,BODY,WHITE,bold)
	label(("+%.1f P" if reward>0 else "%.1f P") % (reward/10.0),x+160,y,20,tint,mono)
	label(reason,end-300,y,15,PALE,ui_font,HORIZONTAL_ALIGNMENT_RIGHT,156)
	draw_line(Vector2(end-126,y-9),Vector2(end-126,y+9),Color(DIM,.42))
	label("운영 종료" if jobs.exhausted() else "대기 임무  %d건" % jobs.pending().size(),end-112,y,SMALL,DIM,ui_font,HORIZONTAL_ALIGNMENT_RIGHT,94)
