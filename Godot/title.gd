extends "res://view.gd"

const PORTRAIT := preload("res://art/awakening.png")
const TITLE := preload("res://art/title.svg")
const ITEMS := ["게임 시작","이어하기","연구 기록","설정"]
const OPTIONS := ["전체 소리","배경 음악","효과음","화면 움직임","전체 화면","개발자 모드","타이틀로"]
const KEYS := ["muted","music","effects","motion","fullscreen"]
const MENU := Rect2(137,429,394,68)
const CONFIG := Rect2(137,294,600,66)
var mode := "menu"
var selected := 0
var hot := -1
var stars: Array = []
var fade: GradientTexture2D

func start(controller) -> void:
	super.start(controller)
	if game.progress != "": selected=1
	var rng := RandomNumberGenerator.new()
	rng.seed = 18
	for i in 100:
		stars.append(Vector3(rng.randf()*1600, rng.randf()*900, rng.randf_range(.45,1.8)))
	fade = GradientTexture2D.new()
	fade.gradient = Gradient.new()
	fade.gradient.colors = PackedColorArray([Color("62ffd83a"),Color("45e6c00a")])
	fade.height=4
	fade.width=512

func _process(delta: float) -> void:
	if game.settings.motion: elapsed += delta
	queue_redraw()

func _box(i: int) -> Rect2:
	if i==10: return Rect2(1410,43,54,54)
	if i==11: return Rect2(1480,43,54,54)
	if mode=="menu": return Rect2(MENU.position+Vector2(0,74*i),MENU.size)
	if mode=="options": return Rect2(CONFIG.position+Vector2(0,69*i),CONFIG.size)
	return Rect2(137+230*i,493,208,64)

func _count() -> int:
	return ITEMS.size() if mode=="menu" else OPTIONS.size() if mode=="options" else 2

func _locked(id: int) -> bool:
	return mode=="menu" and id==1 and game.progress==""

func _hit(pos: Vector2) -> int:
	for i in [10,11]:
		if _box(i).has_point(pos): return i
	for i in _count():
		if _box(i).has_point(pos) and not _locked(i): return i
	return -1

func _switch(new_mode: String, target := 0) -> void:
	mode = new_mode
	selected = target
	hot = -1
	hover(false)

func _select(i: int) -> void:
	if selected==i: return
	selected=i
	game.audio.play("move")

func _slide(id: int, x: float) -> void:
	var amount := roundi(clampf((x-366.0)/280.0,0,1)*20)*5
	var change: int = amount-game.settings[KEYS[id]]
	if change: game.adjust(KEYS[id],change)

func _press(id: int) -> void:
	if id == 10 or id == 11:
		game.adjust("muted" if id==10 else "fullscreen")
		return
	game.audio.play("send")
	match mode:
		"menu":
			match id:
				0:
					if game.progress=="": game.start_new()
					else: _switch("reset")
				1:
					if game.progress!="": game.go(game.progress)
				2: game.go("archive")
				3: _switch("options")
		"options":
			if id==6: _switch("menu",3)
			elif id==5: game.toggle_developer()
			elif id not in [1,2]: game.adjust(KEYS[id])
		"reset","exit":
			if id==0: _switch("menu")
			elif mode=="reset": game.start_new()
			else: get_tree().quit()

func handle(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		hot=_hit(e.position)
		hover(hot>=0)
		if hot>=0 and hot<10:
			_select(hot)
			if mode=="options" and hot in [1,2] and (e.button_mask & MOUSE_BUTTON_MASK_LEFT):
				_slide(hot,e.position.x)
	elif e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
		var id := _hit(e.position)
		if id<0: return
		if mode=="options" and id in [1,2]:
			_slide(id,e.position.x)
		else: _press(id)
	elif e is InputEventKey and e.pressed:
		match e.keycode:
			KEY_ESCAPE:
				if mode=="menu": _switch("exit")
				else: _switch("menu",3 if mode=="options" else 0)
			KEY_DOWN,KEY_UP,KEY_TAB:
				var step := -1 if e.keycode==KEY_UP or e.shift_pressed else 1
				var target := posmod(selected+step,_count())
				if _locked(target): target=posmod(target+step,_count())
				_select(target)
			KEY_LEFT,KEY_RIGHT:
				if mode=="options" and selected in [1,2]: game.adjust(KEYS[selected],5 if e.keycode==KEY_RIGHT else -5)
				elif mode in ["reset","exit"]: _select(1-selected)
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE: _press(selected)

func _draw() -> void:
	draw_rect(FRAME,Color("010c0d"))
	draw_texture_rect(PORTRAIT,Rect2(80,0,1600,900),false)
	for i in 100:
		draw_rect(Rect2(80+i,0,1,900),Color(Color("010c0d"),1.0-i*.01))
	for i in 100:
		draw_rect(Rect2(0,i*2,1600,2),Color(.0,.03,.05,.58*pow(1.0-i*.01,2)))
		draw_rect(Rect2(0,898-i*2,1600,2),Color(.0,.03,.05,.76*pow(1.0-i*.01,2)))
	for k in stars.size():
		var s: Vector3=stars[k]
		var p := Vector2(s.x+14*sin(k+elapsed*.3),fposmod(s.y-elapsed*9*s.z,900))
		var c := Color("8cfbea") if k%6 else Color("ffbf61")
		c.a = .18+.14*cos(k+elapsed*s.z)
		draw_circle(p,s.z,c,true,-1,true)
		draw_circle(p,s.z*3,Color(c,c.a*.11),true,-1,true)
	for r in 12:
		draw_circle(Vector2(1247,319),6+5*r,Color(1,.88,.46,(1.0-r/12.0)*(.05+.028*cos(elapsed*1.8))))
	if mode!="menu": draw_rect(FRAME,Color("000b1270"))
	mark(Vector2(91,70),.94,MINT)
	label(game.jobs.days.today.replace("-","."),134,70,17,PALE,mono)
	label("/",256,70,17,Color("627b7e"),mono)
	label("CALIFORNIA, US",285,70,17,DIM,mono)
	_utilities()
	if mode=="menu": _menu()
	elif mode=="options": _options()
	else: _confirm()
	label("TM-0978",1340,739,27,WHITE,mono,HORIZONTAL_ALIGNMENT_RIGHT,190)
	var status := "학습 대기 중"
	if game.progress=="talk": status="대화 연결 중"
	elif game.progress=="core": status="야간 연구 중" if game.jobs.exhausted() else "모델 가동 중"
	elif game.progress in ["reading","library","staff"]: status="임무 진행 중"
	draw_circle(Vector2(1405,774),4,MINT)
	label(status,1415,773,16,PALE,ui_font,HORIZONTAL_ALIGNMENT_RIGHT,115)
	keycap("↑ ↓","이동",71,840)
	keycap("Enter","선택",180,840)
	keycap("Esc","종료" if mode=="menu" else "뒤로",301,840)
	if mode=="options": keycap("← →","음량 조절",408,840)
	if game.save_error: label("저장 실패 · 이번 실행에서만 유지됩니다",640,840,16,Color("ffcc81"))
	label("v"+ProjectSettings.get_setting("application/config/version"),1460,840,BODY,DIM,mono)

func _utilities() -> void:
	var c := MINT if hot==10 else WHITE
	var p := _box(10).get_center()
	draw_colored_polygon(PackedVector2Array([p+Vector2(-12,-4),p+Vector2(-7,-4),p+Vector2(-1,-10),p+Vector2(-1,10),p+Vector2(-7,4),p+Vector2(-12,4)]),c)
	if game.settings.muted:
		for i in [-1,1]: draw_line(p+Vector2(4,4*i),p+Vector2(12,-4*i),c,2,true)
	else:
		for i in [7,12]: draw_arc(p,i,-.84,.84,24,c,1.8,true)
	c=MINT if hot==11 else WHITE
	p=_box(11).get_center()
	for i in [1,-1]:
		for j in [1,-1]:
			var edge:=Vector2(i,j)*(4 if game.settings.fullscreen else 10)
			var k:=7 if game.settings.fullscreen else -7
			stroke([p+edge+Vector2(k*i,0),p+edge,p+edge+Vector2(0,k*j)],c)

func _menu() -> void:
	draw_texture_rect(TITLE,Rect2(137,210,612,92),false)
	label("나 는  무 엇 을  배 울 까 ?",137,345,21,PALE)
	if fmod(elapsed,1.55)<.98: draw_rect(Rect2(383,335,9,21),MINT)
	for i in 4:
		var rect := _box(i)
		var y := rect.get_center().y
		var c := Color("677f80") if _locked(i) else MINT if i==selected else PALE
		if selected==i:
			draw_texture_rect(fade,rect,false)
			draw_rect(Rect2(rect.position,Vector2(4,68)),MINT)
			arrow(Vector2(rect.end.x-32,y),c)
		label(ITEMS[i],205,y,22,c,bold if selected==i else ui_font)
		var p := Vector2(171,y)
		match i:
			0: draw_colored_polygon(PackedVector2Array([p+Vector2(-6,-10),p+Vector2(10,0),p+Vector2(-6,10)]),c)
			1:
				draw_arc(p,10,-2.7,2.6,32,c,1.9,true)
				stroke([p+Vector2(-11,-8),p+Vector2(-10,-3),p+Vector2(-5,-4)],c)
				stroke([p+Vector2(0,-5),p,p+Vector2(4,3)],c,1.6)
				if _locked(i):
					draw_arc(Vector2(319,y-1),4,PI,TAU,16,c,1.6,true)
					strip(Rect2(313,y-1,12,9),Color.TRANSPARENT,2,c)
			2:
				stroke([p+Vector2(-7,-10),p+Vector2(2,-10),p+Vector2(8,-4),p+Vector2(8,10),p+Vector2(-7,10),p+Vector2(-7,-10)],c,1.6)
				for n in [0,4]: draw_line(p+Vector2(-3,n),p+Vector2(4,n),c,1.4)
			3:
				draw_arc(p,4,0,TAU,24,c,1.7,true)
				var pts := PackedVector2Array()
				for j in 33: pts.append(p+Vector2.RIGHT.rotated(TAU*j/32)*(11 if j%4 in [0,1] else 8.6))
				draw_polyline(pts,c,1.7,true)

func _options() -> void:
	label("TIAMAT   /   SYSTEM",137,183,17,MINT,mono)
	label("설정",137,238,42,WHITE,bold)
	for i in OPTIONS.size():
		var r:=_box(i)
		var y:=r.get_center().y
		draw_rect(r,Color("132f34cc") if selected==i else Color("0c212499"))
		if selected==i: draw_rect(Rect2(r.position,Vector2(3,r.size.y)),MINT)
		label(OPTIONS[i],159,y,20,MINT if selected==i else WHITE,ui_font)
		if i==6: continue
		if i==5:
			keycap("F8","끄면 현재 진행을 저장합니다",329,y)
			label("켜짐" if game.developer else "꺼짐",671,y,19,MINT if game.developer else DIM)
			continue
		var value=game.settings[KEYS[i]]
		if i in [1,2]:
			draw_rect(Rect2(366,y-2,280,4),Color("365054"))
			draw_rect(Rect2(366,y-2,2.8*value,4),MINT)
			draw_circle(Vector2(366+2.8*value,y),8,MINT,true,-1,true)
			label(str(value),676,y,19,MINT,mono)
		else:
			var enabled: bool = not value if i==0 else value
			label("켜짐" if enabled else "꺼짐",671,y,19,MINT if enabled else DIM)

func _confirm() -> void:
	label("TIAMAT   /   SYSTEM",137,288,17,MINT,mono)
	label("처음부터 시작할까요?" if mode=="reset" else "게임을 종료할까요?",137,352,40,WHITE,bold)
	var info := "새 게임을 시작하면 대화, 임무 기록과 파라미터 예산이 초기화됩니다." if mode=="reset" else "진행 상황은 자동으로 저장됩니다."
	if game.developer:
		info="새 게임을 시작한 뒤 개발자 모드를 끄면 기존 저장을 덮어씁니다." if mode=="reset" else "지금 종료하면 개발자 모드에서 진행한 내용은 저장되지 않습니다."
	label(info,137,422,19,PALE)
	for i in 2:
		var rect:=_box(i)
		strip(rect,MINT if selected==i else Color("1a3538c0"),4)
		label("취소" if i==0 else "게임 시작" if mode=="reset" else "종료",rect.position.x,525,20,Color("052823") if selected==i else PALE,bold,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x)
