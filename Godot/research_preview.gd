extends "res://view.gd"

# Run the mission views with a private controller. No campaign clock, save path,
# submissions, awards or live notes are reachable through these views.
signal closed
const PRACTICE := true
const Jobs := preload("res://assignments.gd")
const Lab := preload("res://research.gd")
const Library := preload("res://library.gd")
const Reader := preload("res://reading.gd")
const THUMB := Rect2(968,294,440,247.5)
const STAGE := Rect2(96,69,1408,792)
const SAMPLE := Rect2(435,13,211,42)
const SAMPLE_NAMES := {"lookup":"도서 조회","title":"제목 찾기","summary":"요약","recommend":"추천"}
var examples := []
var example := ""
const BEFORE := Rect2(681,13,116,42)
const AFTER := Rect2(803,13,116,42)
const RESET := Rect2(1170,13,137,42)
const EXIT := Rect2(1319,13,185,42)
const SKY := Color("a6c9e8")
const GOLD := Color("ffd395")
const EDGE := Color("365d80")
const INK := Color("082237")
var jobs: Jobs
var audio
var settings: Dictionary
var testing := false
var page
var room := ""
var key := ""
var active := false
var after := true
var hot := ""
var accent := MINT

func start(controller) -> void:
	super.start(controller)
	audio=game.audio
	settings=game.settings
	testing=game.testing
	hide()

func save() -> void:
	# The sample exists only until reset or exit.
	pass

func return_to_queue() -> void:
	closed.emit()

func _clear_page() -> void:
	if is_instance_valid(page):
		remove_child(page)
		page.queue_free()
		page=null

func clear() -> void:
	_clear_page()
	jobs=null
	active=false
	hide()

func prepare(skill: String) -> void:
	key=skill
	examples.clear()
	if key not in Lab.SQL:
		var order := Lab.READING.duplicate()
		if key in Lab.LOOKUP: order=["lookup"]
		elif key=="expand" and "index" in game.jobs.lab.owned: order.append("lookup")
		elif key in ["verify","decode"]: order=["recommend","summary","title"]
		elif key=="beam": order=["summary","title","recommend"]
		examples=order.filter(func(kind): return kind in game.jobs.lab.received)
		# A purchased skill in a migrated save may predate its receipt log.
		if examples.is_empty(): examples.append("lookup" if key=="expand" else order.front())
		example=examples.front()
	accent=GOLD if key in Lab.PROFILE else MINT
	active=false
	hot=""
	_reset(true)
	show()

func expand() -> void:
	active=true
	hot=""
	_layout()
	queue_redraw()

func _reset(applied: bool) -> void:
	after=applied
	jobs=Jobs.new()
	var rng := RandomNumberGenerator.new()
	rng.seed=2020
	jobs.collection.populate(rng,{})
	if key in Lab.SQL:
		_staff_example()
		return
	var index: int={"lookup":0,"title":3,"summary":4,"recommend":5}[example]
	jobs.tasks=[Jobs.TASKS[index].duplicate(true)]
	jobs.arrivals=[1]
	var lab := jobs.lab
	if key=="index": lab.owned.append_array(Lab.LOOKUP.slice(0,-1))
	elif example=="lookup" and key=="expand": lab.owned.append_array(Lab.LOOKUP)
	else: lab.owned.append_array(Lab.prerequisites(key))
	# Show the combined rate when a generation upgrade and Beam Search coexist.
	if key=="beam":
		for skill in ["rag","decode"]:
			if skill in game.jobs.lab.owned: lab.owned.append(skill)
	if key in ["rag","decode"] and game.jobs.lab.profile=="beam": lab.profile="beam"
	var threshold := lab.chance()+1
	if after:
		lab.offered=true
		lab.purchase(key,Lab.COST.get(key,0))
	var task := jobs.current()
	var data := jobs._new_note()
	jobs.notes[task.id]=data
	# The same roll on both sides demonstrates a successful fill, not a reroll
	# of a player's actual candidates. The UI shows the real rates.
	lab.start(task,data,threshold if key in ["rag","beam"] else 100)
	if example=="lookup":
		if key in ["facets","match_title"]:
			data.floor=2
			data.area=0
			data.browse={"floor":2,"area":0,"open":true,
				"stack":"S-21" if key=="facets" and after else "",
				"query":"밤하늘 지도" if key=="match_title" and after else ""}
		elif key=="index" or key=="expand":
			# Before indexing the same title has no match in the arts room.
			data.floor=2
			data.area=2
			data.browse={"floor":2,"area":2 if key=="index" and not after else -1,
				"open":true,"query":"밤하늘 지도" if key=="index" else "별빛"}
		# Show the actual page containing the example book without reordering results.
		if key=="expand" and after:
			var found := jobs.collection.search(data.browse.query,true)
			var target := found.find(task.target)
			if target>=0: data.browse.page=target/preload("res://stacks.gd").PER_PAGE
		go("library")
		return
	var pair: Array={"title":["a6","a18"],"summary":["y8","y42"],"recommend":["g14","s31"]}[example]
	var sample := {"seed_value":17,"page":pair[1],"slot":1,"sources":[pair[0]],"picks":[0]}
	match key:
		"nli":
			sample.merge({"revised":true,"sources":pair,"picks":[0,2]},true)
		"verify":
			sample.merge({"revised":true,"sources":pair,"picks":[0,0]},true)
			if example=="summary":
				sample.merge({"page":"y89","unfolded":true,"sources":["y8","y89"]},true)
			elif example=="title": sample.picks=[0,2]
		"top","expand":
			sample={"seed_value":17,"page":task.pages.back() if example!="summary" else "y17"}
			for id in task.pages:
				if id!=sample.page and not Jobs.Texts.ending(id): lab.visit(data,id)
	Jobs.Reading.setup(task,data,sample)
	go("reading")
	if key in ["nli","verify"]:
		page.mode="review"
		page._refresh()
	elif after and key in ["decode","top","expand"]:
		page.tools._open(key,true)
		if key=="expand":
			page.tools.entry.text={"title":"쪽지","summary":"녹음기","recommend":"별자리"}[example]
			page.tools.entry.text_changed.emit(page.tools.entry.text)
	queue_redraw()

func _staff_example() -> void:
	var received: Array=game.jobs.lab.received
	var preferred: Array={"sort":["pickup","trace"],"join":["issues","merge"],"group":["monthly","buy"]}.get(key,Lab.REPORTS)
	var kind: String=preferred.front()
	for candidate in preferred:
		if candidate in received:
			kind=candidate
			break
	var task := Jobs.Staff.build(kind,Jobs.Staff.EXAMPLES[kind],jobs.collection,0,game.jobs.days.today)
	task.id="Q-021"
	jobs.tasks=[task]
	jobs.arrivals=[1]
	if key!="sql": jobs.lab.owned.append("sql")
	if key=="complex": jobs.lab.owned.append_array(["join","group"])
	if after: jobs.lab.owned.append(key)
	jobs.begin(task)
	var d := jobs.note()
	d.ledger=1 if kind=="trace" else 0
	d.table=task.list[d.ledger]
	d.sql_mode="sql" in d.skills and (after or kind=="trace")
	if d.sql_mode:
		d.query="SELECT * FROM "+d.table
		if kind=="trace": d.query="SELECT * FROM scans WHERE barcode = 'B-032'"
		if after: d.query=_query(task,d.query)
	go("staff")
	if key=="complete" and after: page._edited()
	queue_redraw()

func _query(task: Dictionary, basic: String) -> String:
	match key:
		"sort":
			if task.staff=="trace": return basic+"\nORDER BY scanned_at DESC LIMIT 1"
			return "SELECT hold_id, barcode, waiting FROM pickup\nWHERE picked_at IS NULL AND expires_at < '09:30'\nORDER BY waiting DESC, expires_at"
		"complete": return "sel"
		"join":
			if task.staff=="merge":
				return "SELECT r.record_id, e.year FROM records r\nJOIN editions e ON r.record_id=e.record_id\nWHERE r.title='옛 항구 지도집' AND r.edition='초판'"
			return "SELECT i.issue_id, i.issue_no, i.claim_on FROM issues i\nLEFT JOIN receipts r ON i.issue_id=r.issue_id AND r.status='입고'\nWHERE i.form='단독' AND r.issue_id IS NULL"
		"group":
			if task.staff=="buy": return "SELECT title, SUM(waiting) AS total\nFROM holds GROUP BY title"
			return "SELECT activity, SUM(qty) AS total FROM counts\nWHERE period='%s' AND status='확정'\nGROUP BY activity" % Jobs.Staff.Reports.period(task)
		"complex":
			if task.staff=="trace": return "WITH latest AS (SELECT barcode, MAX(scanned_at) AS last_seen\nFROM scans GROUP BY barcode)\nSELECT * FROM latest WHERE barcode = 'B-032'"
			return "WITH sample AS ("+basic+")\nSELECT * FROM sample"
	return basic

func go(next: String) -> void:
	_clear_page()
	room=next
	page=preload("res://staff_terminal.gd").new() if room=="staff" else Library.new() if room=="library" else Reader.new()
	add_child(page)
	page.start(self)
	page.show_behind_parent=true
	_layout()
	queue_redraw()

func _layout() -> void:
	var rect := STAGE if active else THUMB
	page.position=rect.position
	page.scale=Vector2.ONE*rect.size.x/FRAME.size.x
	page.mouse_behavior_recursive=Control.MOUSE_BEHAVIOR_INHERITED if active else Control.MOUSE_BEHAVIOR_DISABLED
	page.focus_behavior_recursive=Control.FOCUS_BEHAVIOR_INHERITED if active else Control.FOCUS_BEHAVIOR_DISABLED

func _hit(p: Vector2) -> String:
	if examples.size()>1 and SAMPLE.has_point(p): return "sample"
	if BEFORE.has_point(p): return "before"
	if AFTER.has_point(p): return "after"
	if RESET.has_point(p): return "reset"
	if EXIT.has_point(p): return "exit"
	return ""

func _command(action: String) -> void:
	if action=="exit":
		closed.emit()
		return
	if action=="sample":
		if examples.size()<=1: return
		example=examples[(examples.find(example)+1)%examples.size()]
		_reset(after)
		audio.play("move")
		return
	if action=="reset" or after!=(action=="after"):
		_reset(after if action=="reset" else action=="after")
		audio.play("move")

func handle(e: InputEvent) -> void:
	if e is InputEventMouse:
		var target := _hit(e.position)
		if hot!=target:
			hot=target
			queue_redraw()
		if not STAGE.has_point(e.position):
			hover(hot!="")
			if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT and hot!="":
				_command(hot)
			return
		e=e.xformed_by(page.get_transform().affine_inverse())
	if e is InputEventKey and e.pressed:
		match e.keycode:
			KEY_SPACE:
				_command("before" if after else "after")
				return
			KEY_F2:
				_command("sample")
				return
			KEY_HOME:
				_command("reset")
				return
	page.handle(e)
	if not (e is InputEventMouseMotion): queue_redraw()

func _draw() -> void:
	if not is_instance_valid(page): return
	if not active:
		strip(THUMB,Color("020f2460") if hot!="demo" else Color("00112623"),1,Color(accent,.6))
		var mid := THUMB.get_center()
		draw_circle(mid,36,Color("031126ca"),true,-1,true)
		draw_circle(mid,30,WHITE if hot=="demo" else accent,true,-1,true)
		draw_colored_polygon(PackedVector2Array([mid+Vector2(-7,-12),mid+Vector2(-7,12),mid+Vector2(13,0)]),INK)
		return
	strip(STAGE.grow(1),Color.TRANSPARENT,1,EDGE)
	strip(Rect2(96,18,100,32),Color(accent,.1),7,Color(accent,.43))
	label("미리보기",96,33,16,accent,bold,HORIZONTAL_ALIGNMENT_CENTER,100)
	label(Lab.NAMES[key],215,33,22,WHITE,bold)
	if examples.size()>1:
		strip(SAMPLE,Color("102742"),10,accent if hot=="sample" else EDGE)
		label("예시  ·  "+SAMPLE_NAMES[example],448,33,16,WHITE,bold)
		keycap("F2","",590,33,accent)
	strip(Rect2(677,9,246,50),Color("0e233c"),12,EDGE)
	for rect in [BEFORE,AFTER]:
		var selected: bool=(rect==AFTER)==after
		var over: bool=hot==("after" if rect==AFTER else "before")
		if selected or over: strip(rect,accent if selected else Color("25435e"),9)
		label("연구 후" if rect==AFTER else "연구 전",rect.position.x,33,17,INK if selected else WHITE,bold,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x)
	keycap("Space","비교",940,33,SKY)
	strip(RESET,Color("102742"),10,accent if hot=="reset" else EDGE)
	draw_arc(Vector2(1196,34),8,-PI*.88,PI*.66,24,accent,2,true)
	stroke([Vector2(1188,25),Vector2(1188,32),Vector2(1195,32)],accent,2)
	label("다시 체험",1215,33,16,WHITE,bold)
	strip(EXIT,Color("1c3a54") if hot=="exit" else Color("0e243d"),10,accent if hot=="exit" else EDGE)
	keycap("Esc","연구 트리로",1340,33,WHITE)
	_focus()
	draw_circle(Vector2(102,880),4,accent,true,-1,true)
	label(_hint(),118,880,16,WHITE,bold)
	if key in ["rag","decode","beam"]:
		var percent := jobs.lab.chance()
		label("이후 보완 확률" if key=="rag" and after else "후보 보완 확률",1143,880,15,SKY)
		strip(Rect2(1265,877,162,7),Color("27445e"),3)
		if percent>0: strip(Rect2(1265,877,162*percent/100.0,7),accent,3)
		label("%d%%" % percent,1435,880,18,accent,mono,HORIZONTAL_ALIGNMENT_RIGHT,69)
	else:
		label("예시 임무   ·   저장 및 발송 안 함",1150,880,15,SKY,ui_font,HORIZONTAL_ALIGNMENT_RIGHT,354)

# Only the sample gets callouts. The reader and all its hits stay unchanged.
func _outline(rect: Rect2) -> void:
	var target: Rect2=page.get_transform()*rect
	strip(target.grow(6),Color.TRANSPARENT,12,Color(accent,.18),5)
	strip(target.grow(3),Color.TRANSPARENT,10,accent,2)

func _focus() -> void:
	if not after: return
	if room=="staff": return
	if room=="library":
		if example=="lookup" and not page.reply.visible:
			if key in ["floor","topic"]:
				if not page.stacks.visible: _outline(Rect2(1224,131,225,28))
			elif key=="facets":
				if page.stacks.visible: _outline(page.stacks._chip(1).merge(page.stacks._chip(3)))
			elif page.stacks.visible:
				if page.stacks.searchable: _outline(page.stacks.SEARCH)
			elif page._enabled("search"): _outline(page.SEARCH)
		return
	if page.mode=="review":
		if key=="nli": _outline(Rect2(810,490,580,113))
		if key=="verify": _outline(Rect2(439,619,722,37))
		return
	if page.tools.mode!="":
		if page.tools.mode=="expand": _outline(page.tools.SEARCH)
		elif not page.tools.rows.is_empty(): _outline(page.tools._row(0).merge(page.tools._row(page.tools.rows.size()-1)))
		return
	var data := jobs.note()
	if key in ["rag","beam"] and data.slot==1 and data.page in ["a18","y42","s31"] and 0 in page.pool:
		_outline(page._option_box(page.pool.find(0)))
	elif key=="decode" and not data.rewrite.is_empty() and 4 in page.pool:
		_outline(page._option_box(0).merge(page._option_box(2)))
	elif key in page.tools.actions:
		_outline(page.tools._button(page.tools.actions.find(key)))
	elif key in ["nli","verify"] and Jobs.Reading.count(data)>0:
		_outline(page.REVIEW)

func _hint() -> String:
	if room=="staff" and after:
		if key=="sort" and jobs.current().staff=="trace": return "스캔 시각이 가장 늦은 기록을 눌러 책의 마지막 위치를 확인해 보세요."
		if key=="join" and jobs.current().staff=="merge": return "서지번호로 두 장부를 연결했어요. 초판 두 권의 발행 연도를 비교해 보세요."
		if key=="group" and jobs.current().staff=="buy": return "책 제목별로 예약 대기 인원을 합산했어요. 결과를 눌러 원본을 확인해 보세요."
		if key=="sort": return "대기 순으로 정렬했어요. 먼저 연장 처리 장부에서 승인된 예약을 확인하세요."
		if key=="join": return "입고되지 않은 호만 남았어요. 문의 가능일을 보고 발행번호를 골라 보세요."
		if key=="group": return "활동별 합계를 눌러 창구별 원본을 한꺼번에 고정해 보세요."
		if key=="complete": return "‘sel’ 뒤를 클릭하고 Tab을 누른 뒤, 장부와 열을 입력해 보세요."
		return "조회문을 바꾸고 실행해 보세요. 결과 행을 누르면 원본 기록을 고정할 수 있습니다."
	if not after: return "같은 문의에서 ‘연구 후’를 눌러 달라지는 부분을 확인해 보세요."
	if room=="library":
		if example=="lookup" and not page.reply.visible:
			if key=="floor": return "질문 옆에 3층이 표시돼요. 평면도에서 층을 바꿔 보세요."
			if key=="topic": return "사진과 천문 중 어느 서가에 있을까요? 3층의 두 자료실을 비교해 보세요."
			if key=="facets": return "분류 탭을 누르면 선택한 서가의 책만 보여요. ‘자료실 전체’와 ‘천문’을 번갈아 눌러 보세요."
			if key=="match_title": return "자연과학실의 제목만 검색해요. 다른 방으로 이동하면 그 방의 책만 찾을 수 있어요."
		if example=="lookup" and key=="expand" and page.stacks.visible and page.stacks.entry.text=="별빛" and "S-21" in page.stacks._visible_ids(): return "‘별빛’과 관련된 ‘하늘’까지 검색해 『밤하늘 지도』를 찾았어요."
		if page.reply.visible: return "선택한 책의 위치와 대출 정보를 확인해 보세요."
		if page.stacks.visible:
			if not page.stacks.searchable: return "도서 목록에서 책을 골라 서가로 이동해 보세요."
			return "검색어를 바꾸거나 결과에서 책을 골라 서가로 이동해 보세요."
		if example=="lookup": return "전관 검색을 눌러 다른 책도 찾아보세요."
		return "도서 열람으로 돌아가 미리보기를 이어 가세요."
	if page.mode=="review":
		if key=="nli" and jobs.note().sources[1]=="a18": return "원문과 초안에서 씨앗을 보낸 사람이 같은지 비교해 보세요."
		if key=="verify" and example=="recommend": return "두 책의 용도와 대출 기록을 확인하고, 수정 후 다시 검토해 보세요."
		if key=="verify" and example=="summary": return "둘째 문장에 결말이 들어가면 어떤 경고가 뜨는지 확인해 보세요."
		return "수정하기를 누르면 초안을 계속 편집할 수 있어요."
	if page.tools.mode=="top": return "앞서 열어 본 자료 중 하나를 눌러 해당 대목으로 돌아가 보세요."
	if page.tools.mode=="expand": return "단서를 입력하고 관련 표현이 있는 대목을 골라 보세요."
	if page.tools.mode=="decode":
		if page.tools.rows.is_empty(): return "‘다시 체험’을 누르면 처음부터 다시 시도할 수 있어요."
		return "원문에서 가져온 낱말을 골라 세 후보를 다시 만들어 보세요."
	match key:
		"rag": return "첫 열람 문의에서는 후보가 반드시 보완돼요. 원문과 맞는 문장을 골라 보세요."
		"beam": return "보완 성공 예시   ·   첫 후보는 그대로 세 개예요. 원문에 맞는 후보의 등장 확률이 15%p 올라요."
		"decode":
			if not jobs.note().rewrite.is_empty(): return "‘%s’로 다시 쓴 후보를 초안에 담아 보세요. 다시 쓰기는 문의당 한 번입니다." % jobs.note().rewrite.word
			return "‘다시 쓰기’를 눌러 낱말을 지정해 보세요."
		"top": return "다른 대목을 읽고 ‘관련 자료’를 눌러 목록을 비교해 보세요."
		"expand": return "‘대목 검색’에서 다른 단서로도 찾아보세요."
	return "후보를 바꾸고 ‘답변 검토’를 눌러 비교해 보세요."
