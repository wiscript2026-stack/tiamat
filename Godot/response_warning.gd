extends "res://view.gd"

# Draw above the plan, reading desk, review, and librarian overlays.
const URGENT_MS := 5_000
const RED := Color("ff3545")
const BADGE := Rect2(955,23,196,38)
var glow := 0.0

func display(left_ms: int) -> void:
	if left_ms>game.jobs.WARNING_MS:
		hide()
		return
	var urgent := left_ms<=URGENT_MS
	var hz := 1.6 if urgent else 1.0 if left_ms<=15_000 else .6
	var peak := .80 if urgent else .63 if left_ms<=15_000 else .48
	var pulse := .5+.5*cos(TAU*hz*left_ms/1000.0)
	var intensity := lerpf(.14,peak,pulse) if game.settings.motion else .44
	if visible and is_equal_approx(glow,intensity): return
	glow=intensity
	show()
	queue_redraw()

func _edge(a: Vector2, b: Vector2, inward: Vector2) -> void:
	var red := Color(RED,glow)
	var clear := Color(RED,0)
	draw_polygon(PackedVector2Array([a,b,b+inward,a+inward]),PackedColorArray([red,red,clear,clear]))

func _draw() -> void:
	_edge(Vector2.ZERO,Vector2(1600,0),Vector2(0,55))
	_edge(Vector2(0,900),FRAME.end,Vector2(0,-19))
	_edge(Vector2.ZERO,Vector2(0,900),Vector2(52,0))
	_edge(Vector2(1600,0),FRAME.end,Vector2(-52,0))
	draw_rect(FRAME.grow(-2),Color(RED,.55+glow*.5),false,4)
	strip(BADGE,Color("411927"),9,Color("f8727f"))
	var p := Vector2(982,42)
	stroke([p+Vector2(0,-10),p+Vector2(11,9),p+Vector2(-11,9),p+Vector2(0,-10)],CORAL,1.7)
	draw_line(p+Vector2(0,-3),p+Vector2(0,3),CORAL,2)
	draw_circle(p+Vector2(0,6),1.1,CORAL)
	label("응답 시간 초과 임박",1005,42,BODY,Color("ffe2db"),bold)
