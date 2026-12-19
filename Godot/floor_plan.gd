extends "res://view.gd"

# Local drawing and hit testing share every room and shelf boundary.
const Catalog := preload("res://catalog.gd")
const ORIGIN := Vector2(84,152)
const BOUNDS := Rect2(0,0,910,516)
const LIFT_UP := Rect2(412,354,43,62)
const LIFT_DOWN := Rect2(455,354,43,62)
const INK := Color("071629")
const METAL := Color("83b8cc")
const PALETTE := [
	[Color("ffbe82"),Color("74e5cb"),Color("83cdff"),Color("c2afff")],
	[Color("ffae91"),Color("aeb7ff"),Color("f4cd77"),Color("83dfdc")],
	[Color("77e1ec"),Color("efb986"),Color("c1a1ff"),Color("92d4af")]
]
const SPINES := [Color("55c7bf"),Color("b58565"),Color("eab977"),Color("769bcd"),Color("d27d78"),Color("adbbca"),Color("568ab9")]
var level := 0
var selected := -1
var shelf := ""
var over := -1
var over_shelf := ""
var lift_hot := ""

func room_box(i: int) -> Rect2:
	return Rect2(510 if i%2 else 0,294 if i>=2 else 0,400,222)

func shelf_box(i: int, j: int) -> Rect2:
	return Rect2(room_box(i).position+Vector2(24+121*j,158 if i>=2 else 17),Vector2(110,47))

func hit(point: Vector2) -> Vector2i:
	var local := point-ORIGIN
	for i in 4:
		if room_box(i).has_point(local):
			for j in Catalog.FLOORS[level].rooms[i].shelves.size():
				if shelf_box(i,j).has_point(local): return Vector2i(i,j)
			return Vector2i(i,-1)
	return Vector2i(-1,-1)

func display(data: Dictionary, hover_area: int, hover_shelf: String) -> void:
	level = data.floor
	selected = data.area
	shelf = data.get("stack","") if data.shelf=="" else Catalog.stack(data.shelf)
	over = hover_area
	over_shelf = hover_shelf
	queue_redraw()

func _draw() -> void:
	draw_set_transform(ORIGIN)
	strip(BOUNDS.grow(20),Color("06142980"),14)
	strip(BOUNDS.grow(12),Color("284965"),7,Color("779fb4"))
	draw_rect(BOUNDS.grow(5),Color("122e45"))
	for x in 24:
		draw_line(Vector2(15+38*x,0),Vector2(15+38*x,516),Color("37617b50"))
	for y in 14:
		draw_line(Vector2(0,11+38*y),Vector2(910,11+38*y),Color("37617b50"))
	_hall()
	for i in 4: _room(i)
	draw_set_transform(Vector2.ZERO)

func _hall() -> void:
	# The vertical core stays fixed while the public rooms change floors.
	for x in [74,265,645,829]:
		for k in 3:
			var step := 5 if x<455 else -5
			var p := Vector2(x+step*k,258)
			stroke([p+Vector2(-step, -5),p,p+Vector2(-step,5)],Color("6196ad80"),1.4)
	for x in [34,346,547,859]:
		_plant(Vector2(x,258),.86)
	var c := Vector2(455,258)
	draw_circle(c,31,Color("0b2237"),true,-1,true)
	draw_circle(c,30,Color("5e9ab4"),false,1.2,true)
	draw_arc(c,26,-1.1,3.9,52,Color("497085"),1.0,true)
	for i in 4:
		var dir := Vector2.UP.rotated(i*PI*.5)
		var across := dir.orthogonal()
		var tip := c+dir*(22 if i==0 else 16)
		draw_colored_polygon(PackedVector2Array([c-across*5,tip,c+across*5,c]),Color("f7c88d") if i==0 else Color("7bb6c8"))
	draw_circle(c,4,INK,true,-1,true)
	label("N",435,210,14,Color("b0d7e3"),mono,HORIZONTAL_ALIGNMENT_CENTER,40)
	strip(Rect2(412,9,86,96),INK,3,METAL)
	for i in 9:
		draw_rect(Rect2(419,15+i*9,72,7),Color("335270").lerp(Color("66899c"),i*.08))
	draw_line(Vector2(455,87),Vector2(455,25),WHITE,1.8,true)
	stroke([Vector2(449,31),Vector2(455,24),Vector2(461,31)],WHITE,1.8)
	label("계단",403,125,SMALL,Color("b9d7e4"),null,HORIZONTAL_ALIGNMENT_CENTER,104)
	label("승강기",405,334,SMALL,Color("b9d7e4"),null,HORIZONTAL_ALIGNMENT_CENTER,100)
	for i in 2:
		var box := LIFT_UP if i==0 else LIFT_DOWN
		var enabled := level<2 if i==0 else level>0
		var tint := MINT if enabled else Color("4f6c85")
		var focused := lift_hot==("up" if i==0 else "down")
		strip(box.grow(-2),Color("1a5867") if focused else Color("193a51"),5,tint)
		var p := box.get_center()
		var d := 1-i*2
		draw_line(p+Vector2(0,9*d),p-Vector2(0,9*d),tint,1.6,true)
		stroke([p+Vector2(-6,-4*d),p+Vector2(0,-10*d),p+Vector2(6,-4*d)],tint,1.6)
	if level==0:
		draw_rect(Rect2(411,507,88,23),Color("112e44"))
		for x in [416,456]:
			draw_rect(Rect2(x,508,38,7),Color("74dccf"))
		for k in 3:
			stroke([Vector2(446,462-k*9),Vector2(455,454-k*9),Vector2(464,462-k*9)],Color(MINT,1.0-.25*k),2.3)
		label("출입구",405,485,BODY,MINT,bold,HORIZONTAL_ALIGNMENT_CENTER,100)
	else:
		strip(Rect2(420,473,70,24),Color("34687a"),7,Color("76a3b8"))
		draw_line(Vector2(455,474),Vector2(455,495),METAL)
		_plant(Vector2(430,449),.83)
		_plant(Vector2(480,449),.83)

func _wall(a: Vector2,b: Vector2) -> void:
	draw_line(a+Vector2(0,4),b+Vector2(0,4),Color("081423"),11)
	draw_line(a,b,Color("51738c"),10)
	draw_line(a-Vector2(0,2),b-Vector2(0,2),Color("9dc7d5"),4)

func _room(i: int) -> void:
	var rect := room_box(i)
	var room: Dictionary = Catalog.FLOORS[level].rooms[i]
	var accent: Color = PALETTE[level][i]
	var chosen := selected==i
	var lit := over==i
	var ground := Color("102038").lerp(accent,.24 if chosen else .19 if lit else .105)
	draw_rect(rect,ground)
	for n in range(1,14):
		var p := rect.position+Vector2(0,16*n)
		draw_line(p,p+Vector2(400,0),Color(accent,.09))
		for j in 4:
			var cut := p+Vector2(((n*37)%94)+98*j,0)
			draw_line(cut,cut-Vector2(0,16),Color(accent,.065))
	var outer := rect.position.y if i<2 else rect.end.y
	var inner := rect.end.y if i<2 else rect.position.y
	var x := rect.position.x
	var near := 1 if i<2 else -1
	_wall(Vector2(x,outer),Vector2(x,inner))
	_wall(Vector2(x+400,outer),Vector2(x+400,inner))
	_wall(Vector2(x-5,outer),Vector2(x+405,outer))
	_wall(Vector2(x-5,inner),Vector2(x+166,inner))
	_wall(Vector2(x+234,inner),Vector2(x+405,inner))
	for offset in [47,166,285]:
		draw_rect(Rect2(x+offset,outer-5,68,10),Color("174263"))
		draw_rect(Rect2(x+offset+3,outer-3,62,4),Color("8ce8ff"))
		draw_rect(Rect2(x+offset+32,outer-5,3,10),Color("4c7b92"))
	var hinge := Vector2(x+166,inner)
	draw_line(hinge,hinge+Vector2(15,-near*32),METAL,3,true)
	draw_arc(hinge,34,-near*1.14,0,18,Color(METAL,.53),1,true)
	draw_line(hinge+Vector2(0,4),hinge+Vector2(68,4),Color(accent,.65),2)
	if room.shelves.is_empty():
		_facility(rect,room.type,accent)
	else:
		for j in 3: _stack(shelf_box(i,j),room.shelves[j],accent,i*3+j)
		var y := rect.position.y+(186 if i<2 else 37)
		_table(Vector2(x+91,y),accent,i%2==1)
		_table(Vector2(x+308,y),accent,i%2==0)
		_plant(Vector2(x+24,y))
		_plant(Vector2(x+376,y))
	if chosen or lit:
		draw_rect(rect.grow(-6),Color(accent,.65 if lit else .98),false,2.5)
		draw_rect(rect.grow(-10),Color(accent,.19),false,4)
	var center := rect.get_center()
	var plate := Rect2(center-Vector2(124,33),Vector2(248,66))
	strip(plate,Color("0a1a2df5") if not chosen else Color("0a293b"),9,Color(accent,.98 if lit or chosen else .55))
	draw_circle(center-Vector2(103,9),3.6,accent,true,-1,true)
	label(room.title,plate.position.x,center.y-11,19,WHITE,bold,HORIZONTAL_ALIGNMENT_CENTER,248)
	label(Catalog.topics(room),plate.position.x,center.y+13,SMALL,accent,ui_font,HORIZONTAL_ALIGNMENT_CENTER,248)
	arrow(center+Vector2(103,-9),accent)

func _stack(box: Rect2, code: String, accent: Color, seed_index: int) -> void:
	var lit := code==over_shelf or code==shelf
	var p := box.position
	strip(Rect2(p+Vector2(1,4),box.size),Color("07142bb0"),4)
	strip(box,Color("6d574a"),4,Color("ffd190") if lit else Color("ac9276"),2 if lit else 1)
	for row in 2:
		var start := p+Vector2(5,4+row*21)
		draw_rect(Rect2(start,Vector2(100,17)),Color("162337"))
		for j in 20:
			var value := j*13+row*5+seed_index*9+level*11
			if value%11==2 or j==10: continue
			var color: Color = SPINES[value%SPINES.size()]
			var spine := start+Vector2(j*5,2+value%3)
			draw_rect(Rect2(spine,Vector2(4,12-value%4)),color)
			draw_rect(Rect2(spine+Vector2(0,2),Vector2(4,1)),Color(WHITE,.4))
		draw_rect(Rect2(start+Vector2(49,0),Vector2(3,17)),Color("bda082"))
	strip(Rect2(p+Vector2(29,11),Vector2(52,25)),Color("ffda94") if lit else INK,4,Color(accent,.68))
	label(code,p.x,p.y+23,15,INK if lit else WHITE,mono,HORIZONTAL_ALIGNMENT_CENTER,110)
	if lit:
		draw_rect(box.grow(2),Color("ffdb94"),false,2.0)
		draw_rect(box.grow(5),Color("ffdc9155"),false,3.0)

func _plant(p: Vector2, factor := 1.0) -> void:
	draw_circle(p+Vector2(2,4),13*factor,Color("04132789"),true,-1,true)
	draw_circle(p,10*factor,Color("92694c"),true,-1,true)
	for j in 7:
		var tip := Vector2.from_angle(j*TAU/7+.28)*factor
		var side := tip.orthogonal()*4
		var leaf := PackedVector2Array([p,p+tip*7+side,p+tip*(12+j%3),p+tip*6-side])
		draw_colored_polygon(leaf,Color("3f9182") if j%2 else Color("75c890"))
	draw_circle(p,3*factor,Color("97deb2"),true,-1,true)

func _table(p: Vector2, accent: Color, screen: bool) -> void:
	for sign_y in [-1,1]:
		for sign_x in [-1,1]:
			var seat := p+Vector2(22*sign_x,18*sign_y)
			strip(Rect2(seat-Vector2(9,8),Vector2(18,16)),Color("0c2133"),5,Color(accent,.66))
			draw_line(seat+Vector2(-6,6*sign_y),seat+Vector2(6,6*sign_y),accent,2)
	strip(Rect2(p-Vector2(45,13),Vector2(90,31)),Color("071429bf"),5)
	strip(Rect2(p-Vector2(45,16),Vector2(90,31)),Color("9b7657"),5,Color("dcb888"))
	draw_line(p-Vector2(39,0),p+Vector2(39,0),Color("7c5946"),1.8)
	if screen:
		for x in [-24,24]:
			draw_rect(Rect2(p+Vector2(x-11,-7),Vector2(22,10)),INK)
			draw_rect(Rect2(p+Vector2(x-9,-5),Vector2(18,5)),Color("7cd5e4"))
			draw_rect(Rect2(p+Vector2(x-7,5),Vector2(14,5)),Color("c2d3e0"))
	else:
		draw_rect(Rect2(p-Vector2(29,7),Vector2(19,14)),Color("ffefd2"))
		draw_line(p-Vector2(20,7),p-Vector2(20,-7),Color("a18061"),1.4)
		draw_rect(Rect2(p+Vector2(13,-7),Vector2(12,15)),accent)
		draw_circle(p+Vector2(33,-4),4,Color("ffdc98"),true,-1,true)

func _facility(rect: Rect2, kind: String, accent: Color) -> void:
	var center := rect.get_center()
	for offset in [-1,1]:
		_plant(center+Vector2(169*offset,78))
		_plant(center+Vector2(169*offset,-78))
	match kind:
		"study":
			for x in [-95,95]:
				for y in [-66,66]: _table(center+Vector2(x,y),accent,x<0)
		"desk":
			strip(Rect2(center-Vector2(132,82),Vector2(264,124)),Color("071c33"),16)
			strip(Rect2(center-Vector2(132,85),Vector2(264,43)),Color("aa8868"),7,Color("efcaa0"))
			for x in [-87,0,87]:
				draw_rect(Rect2(center+Vector2(x-16,-74),Vector2(32,15)),Color("18344a"))
				draw_rect(Rect2(center+Vector2(x-13,-71),Vector2(26,7)),Color("9de2ef"))
				draw_rect(Rect2(center+Vector2(x-10,-57),Vector2(20,8)),Color("e8ded4"))
			for x in [-66,66]:
				var seat := center+Vector2(x,69)
				strip(Rect2(seat-Vector2(43,13),Vector2(86,26)),Color("276482"),8,accent)
				for delta in [-18,18]:
					draw_line(seat+Vector2(delta,-11),seat+Vector2(delta,11),Color(accent,.6))
		"story":
			strip(Rect2(center-Vector2(139,89),Vector2(278,178)),Color("855c4f"),45,Color("dfa869"))
			strip(Rect2(center-Vector2(129,79),Vector2(258,158)),Color("945d4c"),40,Color("c38b60"))
			for j in 8:
				var p := center+Vector2(-88+58*(j%4),-57 if j<4 else 57)
				draw_circle(p,17,Color("5a3842"),true,-1,true)
				draw_circle(p,14,SPINES[(j+2)%SPINES.size()],true,-1,true)
