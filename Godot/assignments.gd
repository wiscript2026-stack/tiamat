extends RefCounted

const Catalog := preload("res://catalog.gd")
const Texts := preload("res://excerpts.gd")
const Reading := preload("res://reading_rules.gd")
const Patrons := preload("res://patrons.gd")
const Collection := preload("res://collection.gd")
const Rotation := preload("res://rotation.gd")
const Research := preload("res://research.gd")
const Staff := preload("res://staff_cases.gd")
var lab := Research.new()
const Solbit := preload("res://solbit_progress.gd")
var solbit := Solbit.new()
const DEFAULT_TIMEOUT_SECONDS := 120
const WARNING_MS := 30_000
# Fixed path retained for 0.7 saves and the future tutorial.
const LOOKUPS := 3
const TASKS := [
	{"id":"Q-001","difficulty":1,"target":"S-21","subject":"대출 가능 여부와 서가 위치",
	 "patron":Patrons.PATIENT,
	 "timeout_reply":"오늘 밤에 별을 보려면 지금 책을 찾아야 해서요. 사서에게 물어볼게요.",
	 "farewell":"여러 번 물었는데도 책을 찾기 어렵네요.\n이제 그만하고 제가 서가를 둘러볼게요.",
	 "question":"『밤하늘 지도』를 오늘 빌릴 수 있나요?\n어느 서가에 있는지도 궁금해요.",
	 "thanks":"자연과학실에서 한 권 찾았어요!\n오늘 밤에 별자리를 찾아볼게요. 고마워요."},
	{"id":"Q-002","difficulty":2,"target":"A-12","subject":"도서 위치와 반납 예정일",
	 "patron":Patrons.CAREFUL,
	 "timeout_reply":"기다려도 답이 없네요. 아이랑 대출 데스크에 가 볼게요.",
	 "farewell":"아이한테 언제 책을 볼 수 있을지 알려 줘야 하는데요.\n계속 확인하기도 지치네요. 데스크에 가 볼게요.",
	 "question":"아이와 『달의 정원』을 읽고 싶어요.\n어디 있나요? 빌려 갔다면 언제 돌아오나요?",
	 "thanks":"그럼 17일에 다시 확인해 볼게요.\n아동자료실 위치까지 알려 주셔서 고마워요."},
	{"id":"Q-003","difficulty":2,"target":"C-12","subject":"자료 열람과 대출",
	 "patron":Patrons.HURRIED,
	 "timeout_reply":"더 기다리긴 어렵네요. 지도집은 제가 직접 찾아볼게요.",
	 "farewell":"또 물어봐야 해요? 지도집 하나 보려다 시간만 갔네요.\n됐어요. 직접 알아볼게요.",
	 "question":"『옛 항구 지도집』은 어디에 있나요?\n집에 빌려 가서 봐도 될까요?",
	 "thanks":"밖으로 가져갈 수 없는 자료군요.\n지역자료실에서 보고 갈게요. 고맙습니다."}
] + Texts.TASKS
var tasks: Array = TASKS
var collection := Collection.new()
var arrivals := []
var announced := 0
const STAFF_PRACTICE := {"sort":"pickup","join":"issues","group":"monthly"}
var preferred_staff := []
const Days := preload("res://operating_days.gd")
var days := Days.new()
const OUTCOMES := ["resolved","departed","timed_out"]
# Retain one compact outcome and award per past ID, not its passages or draft.
var history := {}
var carried_hundredths := 0
var receipt := {}
var active := 0
var more := false
var reading_open := false
var done: Array[int] = []
var departed: Array[int] = []
var timed_out: Array[int] = []
var notes: Dictionary = {}
# One entry per closed request. Keep 0.01 P units so the balance is the exact
# sum of what the player saw, including after a save or a change of policy.
var awards_hundredths: Dictionary = {}
# Only already settled awards may exceed the new caps after a v0.17 upgrade.
var previous_awards := {}
var timeout_seconds := DEFAULT_TIMEOUT_SECONDS
var sent_count := 0
var total_response_ms := 0
var warning_count := 0

# New runs own their entire inventory and opening day. Saved games never
# call build(), even when their checkpoint is still in the opening sequence.
func new_run(prior, seed_value: int) -> void:
	days.guided=true
	lab.day=days.stage()
	var rng := RandomNumberGenerator.new()
	rng.seed=seed_value
	var order := Rotation.new(days.stage()).build(collection,prior.tasks,prior.issued(),seed_value,prior.collection.shelves,days.draw(rng))
	tasks=order.tasks
	arrivals=order.arrivals
	_publish()

# Publish only the new prefix when the queue grows, even if a later request
# finishes first. Buying SQL at night must never reclassify today's reports.
func _publish() -> void:
	var count := issued()
	while announced<count:
		lab.receive(tasks[announced],"sql" in lab.owned)
		announced+=1

func rotating() -> bool:
	return not arrivals.is_empty()

func issued() -> int:
	if not rotating(): return tasks.size() if reading_open else LOOKUPS if more else 1
	var closed := closed_count()
	var total := 0
	for i in mini(closed+1,arrivals.size()): total+=arrivals[i]
	# A later arrival can be selected before earlier ones. Hold the summary
	# itself (and its suffix) until the first reading actually ends.
	if days.stage()==3:
		var title := tasks.find_custom(func(t): return t.get("kind")==2)
		if not is_closed(title):
			total=mini(total,tasks.find_custom(func(t): return t.get("kind")==3))
	return total

# TIAMAT events can read these totals from the saved mission IDs. Derive them
# on demand so restoring or revisiting a closed request cannot double-count it.
func patron_totals() -> Dictionary:
	var totals := {"resolved":done.size(), "departed":departed.size(), "timed_out":timed_out.size()}
	for record in history.values(): totals[record[0]]+=1
	for id in lab.staff_ids:
		if id in history: totals[history[id][0]]-=1
	for i in tasks.size():
		if tasks[i].has("staff") and is_closed(i):
			totals["resolved" if i in done else "departed" if i in departed else "timed_out"]-=1
	return totals

func closed_count() -> int:
	return done.size()+departed.size()+timed_out.size()

func exhausted() -> bool:
	return closed_count()==tasks.size()

func clock() -> String:
	return days.clock(closed_count(),tasks.size())

func next_day() -> bool:
	if not exhausted(): return false
	var count := days.advance(tasks.size())
	lab.open_day(days.stage())
	var rotation := Rotation.new(days.stage())
	rotation.needs_guidance="floor" not in lab.owned
	var order := rotation.refill(collection,tasks,history.size()+tasks.size(),not rotating(),preferred_staff,count,days.today)
	carried_hundredths=earned_hundredths()
	for i in tasks.size():
		var id: String=tasks[i].id
		var outcome := "resolved" if i in done else "departed" if i in departed else "timed_out"
		history[id]=[outcome,awards_hundredths.get(id,0)]
	tasks=order.tasks
	arrivals=order.arrivals
	# Announce access at opening. Only the actual arrival in _publish can
	# reveal the staff research branch or the contents of a request.
	for task in tasks:
		if task.has("staff"):
			lab.authorize_staff()
			preferred_staff.erase(task.staff)
	more=false
	reading_open=false
	active=0
	notes.clear()
	awards_hundredths.clear()
	done.clear()
	departed.clear()
	timed_out.clear()
	announced=0
	_publish()
	return true

func is_closed(index: int) -> bool:
	return index in done or index in departed or index in timed_out

func earned_hundredths() -> int:
	var total := carried_hundredths
	for id in awards_hundredths: total+=awards_hundredths[id]
	return total

func balance_hundredths() -> int:
	return earned_hundredths()+solbit.total(solbit.ledger)-lab.spent()-solbit.total(solbit.paid_auto)

func train(key: String) -> bool:
	if not solbit.night(self) or key not in lab.visible_keys() or not lab.purchase(key,balance_hundredths()): return false
	if key in STAFF_PRACTICE: preferred_staff.append(STAFF_PRACTICE[key])
	return true

func reanalyze() -> bool:
	if not is_reading() or is_closed(active) or not lab.can_extract(note()): return false
	if not Reading.consult(note()): return false
	if "legacy" not in note().skills: lab.used=true
	return true

func reward_hundredths() -> int:
	return awards_hundredths.get(current().id,0)

static func _maximum_hundredths(task: Dictionary) -> int:
	return 30+10*(task.difficulty-1)

func _settle(data: Dictionary, solved: bool) -> void:
	var task := current()
	if awards_hundredths.has(task.id): return
	var maximum := _maximum_hundredths(task)
	if solved:
		# In thousandths: 75% for resolution, up to 10% for the first
		# answer, and 15% less five percentage points per follow-up.
		var efficiency := maxi(0,150-50*data.requests)
		awards_hundredths[task.id]=roundi(maximum*(750+data.first_score+efficiency)/1000.0)
	else:
		# Only the best single qualifying, already sent answer earns 25% pro rata.
		awards_hundredths[task.id]=roundi(maximum*data.best_verified/400.0)
	# Keep the last receipt until the player returns to the console.
	receipt={"task":task,"reward":reward_hundredths(),"solved":solved,"requests":data.requests}
	solbit.Story.capture(self,task,data,solved)
	if task.has("staff"): lab.record_report(task.id,data.best_verified>0)
	lab.settle(task.id,data,active in timed_out,history.size()+closed_count(),task.get("kind",1))
	_publish()

func pending() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var count := issued()
	for i in count:
		if not is_closed(i): result.append(tasks[i])
	return result

func can_accept() -> bool:
	return not rotating() and not reading_open and pending().is_empty()

func accept() -> void:
	if not can_accept(): return
	if more: reading_open=true
	else: more=true
	_publish()

func lookup_clue(task: Dictionary) -> String:
	if task.has("staff") or task.has("kind"): return ""
	var skills: Array=notes[task.id].skills if notes.has(task.id) else lab.owned
	return Catalog.lookup_clue(task.target,skills)

func is_reading() -> bool:
	return current().has("kind")

func is_staff() -> bool:
	return current().has("staff")

func begin(task: Dictionary) -> void:
	var index := tasks.find(task)
	if index<0 or index>=issued() or is_closed(index): return
	_publish()
	active=index
	if not notes.has(task.id):
		notes[task.id] = _new_note()
		lab.start(task,notes[task.id])
		if is_reading(): Reading.setup(task,notes[task.id],{})
		if is_staff(): Staff.setup(task,notes[task.id],{})

func _new_note() -> Dictionary:
	var data := {"floor":0, "area":-1, "shelf":"", "place":"", "loan":"", "requests":0,
		"first_score":0, "best_verified":0}
	_start_turn(data)
	return data

# A TIAMAT policy change applies to the next question, including a follow-up.
# Each in-progress turn keeps its own budget when paused or reloaded.
func set_timeout_policy(seconds: int) -> void:
	if seconds>0: timeout_seconds=seconds

func _start_turn(data: Dictionary) -> void:
	data.budget_ms=timeout_seconds*1000
	data.remaining_ms=data.budget_ms
	data.warned=false

func advance_response(ms: int) -> bool:
	if is_closed(active) or not notes.has(current().id): return false
	var data := note()
	data.remaining_ms=maxi(0,data.remaining_ms-maxi(ms,0))
	if not data.warned and data.remaining_ms<=WARNING_MS:
		data.warned=true
		warning_count+=1
	if data.remaining_ms>0: return false
	# No answer was sent. Do not grade the draft or consume a retry.
	timed_out.append(active)
	_settle(data,false)
	notes.erase(current().id)
	return true

func current() -> Dictionary:
	return tasks[active]

func note() -> Dictionary:
	return notes[current().id]

func draft() -> PackedStringArray:
	var result := PackedStringArray()
	var data := note()
	if data.place != "":
		result.append("『%s』의 위치는 %s입니다." % [collection.book(data.place).title,Catalog.location(data.place)])
	if data.loan != "":
		var book := collection.book(data.loan)
		var subject := ""
		if data.loan != data.place:
			var title: String = book.title
			var particle := "는" if (title.unicode_at(title.length()-1)-0xac00)%28==0 else "은"
			subject = "『%s』%s " % [title,particle]
		match collection.status(data.loan):
			"관내 열람": result.append(subject+"도서관 안에서만 읽을 수 있습니다.")
			"대출 중":
				result.append(subject+"현재 모두 대출 중입니다.")
				result.append("가장 빠른 반납 예정일은 %s입니다." % book.due)
			_: result.append(subject+"지금 %d권을 대출할 수 있습니다." % book.stock)
	return result

func submit() -> Dictionary:
	if is_closed(active): return {}
	var data := note()
	var task := current()
	var result: Dictionary
	if is_staff(): result=Staff.evaluate(task,data)
	elif is_reading(): result=Reading.evaluate(task,data)
	else: result=_lookup(task,data)
	if data.requests==0: data.first_score=result.score
	if result.verified: data.best_verified=maxi(data.best_verified,result.score)
	Patrons.respond(task,data,result)
	if not is_staff() and not is_reading() and result.score<=50: data.low=true
	if is_reading() and not result.ended and not result.hallucinations.is_empty():
		data.invented=true
	sent_count+=1
	total_response_ms+=data.budget_ms-data.remaining_ms
	if is_reading() and data.sources.any(Texts.ending): data.spoiled=true
	if result.ended:
		if result.departed: departed.append(active)
		else: done.append(active)
		_settle(data,not result.departed)
	else:
		_start_turn(data)
		if is_reading():
			# A partial answer must also give the player a way to recover.
			data.revised=true
			data.slot=result.retry
			if data.sources[data.slot]!="": data.page=data.sources[data.slot]
	return result

# A fact is tied to its source. Two titles may have the same stock.
func _lookup(task: Dictionary, data: Dictionary) -> Dictionary:
	var place_ok: bool = data.place == task.target
	var loan_ok: bool = data.loan == task.target
	var score := (int(place_ok)+int(loan_ok))*50
	var reply: String
	if score == 100:
		reply = task.thanks
	elif place_ok:
		reply = "서가 위치는 알겠어요.\n대출할 수 있는지도 알려 주시겠어요?" if data.loan == "" else "말씀하신 서가가 맞네요. 그런데 대출 안내는\n다른 책에 대한 거예요. 다시 확인해 주실래요?"
	elif loan_ok:
		reply = "대출 안내 고마워요. 어느 층에 있는지,\n서가 번호도 같이 알려 주실래요?" if data.place == "" else "대출 안내는 맞는데 그 서가엔 다른 책이 있어요.\n제가 찾는 책의 위치를 다시 봐 주시겠어요?"
	else:
		reply = "제가 찾는 건 『%s』인데요.\n이 책의 서가와 대출 상태를 다시 봐 주실래요?" % collection.book(task.target).title
	return {"place":place_ok,"loan":loan_ok,"score":score,"reply":reply,"verified":place_ok or loan_ok}

func store(cfg: ConfigFile) -> void:
	lab.store(cfg)
	solbit.store(cfg)
	if rotating():
		cfg.set_value("run","version",3 if days.guided else 2)
		days.store(cfg)
		cfg.set_value("run","history",history.duplicate(true))
		cfg.set_value("run","shelves",collection.snapshot())
		cfg.set_value("run","tasks",tasks.duplicate(true))
		cfg.set_value("run","arrivals",arrivals.duplicate())
		cfg.set_value("run","preferred_staff",preferred_staff.duplicate())
	elif cfg.has_section("run"): cfg.erase_section("run")
	cfg.set_value("tiamat","default_timeout_seconds",DEFAULT_TIMEOUT_SECONDS)
	cfg.set_value("tiamat","timeout_seconds",timeout_seconds)
	cfg.set_value("tiamat","sent_count",sent_count)
	cfg.set_value("tiamat","total_response_ms",total_response_ms)
	cfg.set_value("tiamat","warning_count",warning_count)
	cfg.set_value("tiamat","parameter_scale",100)
	cfg.set_value("tiamat","previous_awards",previous_awards.keys())
	cfg.set_value("tiamat","parameter_awards_hundredths",awards_hundredths.duplicate())
	cfg.set_value("library","active",active)
	cfg.set_value("library","more",more)
	cfg.set_value("library","reading_open",reading_open)
	# Keep the saved snapshot independent of later replies and restore().
	cfg.set_value("library","done",done.duplicate())
	cfg.set_value("library","departed",departed.duplicate())
	cfg.set_value("library","timed_out",timed_out.duplicate())
	cfg.set_value("library","notes",notes.duplicate(true))

func _counter(cfg: ConfigFile, key: String) -> int:
	var saved = cfg.get_value("tiamat",key,0)
	return saved if saved is int and saved>=0 else 0

func _restore_order(cfg: ConfigFile, scale: int, old_ids: Array) -> bool:
	var past = cfg.get_value("run","history",{})
	if not past is Dictionary or not days.restore(cfg,past.size()): return false
	var credit := 0
	for i in past.size():
		var id := "Q-%03d" % (i+1)
		var row = past.get(id)
		if not row is Array or row.size()!=2 or row[0] not in OUTCOMES: return false
		var cap := 320 if scale==10 or id in old_ids else 70
		if not row[1] is int or row[1]<0 or row[1]>cap/scale: return false
		var amount: int=row[1]*scale
		if amount>70: previous_awards[id]=true
		history[id]=[row[0],amount]
		credit+=amount
	var saved = cfg.get_value("run","tasks",[])
	var groups = cfg.get_value("run","arrivals",[])
	var rows = cfg.get_value("run","shelves",{})
	if not rows is Dictionary or not collection.restore(rows): return false
	if not saved is Array or not groups is Array or saved.size() not in Days.LOADS or groups.size()!=saved.size(): return false
	if cfg.get_value("run","version")==1 and saved.size()!=Days.LEGACY_COUNT: return false
	var total := 0
	var tiers := []
	for i in saved.size():
		var t = saved[i]
		if not t is Dictionary or t.get("id")!="Q-%03d" % (past.size()+i+1): return false
		if not t.get("patron") in Patrons.LIMITS or not t.get("targets") is Array: return false
		for id in t.targets:
			if not id in collection.records: return false
		tiers.append(t.get("difficulty"))
		if t.has("kind"):
			if t.kind not in [2,3,4] or not t.get("pages") is Array or t.pages.is_empty(): return false
			for p in t.pages:
				if not p in Texts.PAGES or not Texts.shelf(p) in collection.records: return false
		elif t.get("staff") in Staff.Reports.KINDS:
			if t.get("target")!="": return false
		elif t.get("target") not in collection.records: return false
		if t.has("staff"):
			if t.staff not in Staff.KINDS or not t.get("case_seed") is int or not t.get("next_staff") is Array: return false
			for key in t.next_staff:
				if key not in Staff.KINDS: return false
			if t.get("previous_staff","")!="" and t.previous_staff not in Staff.KINDS: return false
			if t.has("date") and t.date!=days.today: return false
			var original := Staff.build(t.staff,t.target,collection,t.case_seed,t.get("date",""))
			for field in original:
				if original[field]!=t.get(field): return false
		if not groups[i] is int or groups[i]<0: return false
		total+=groups[i]
		if total<=i or total>mini(saved.size(),i+Rotation.QUEUE_LIMIT): return false
	# Saved 0.8 schedules may contain only three question types.
	if groups[0]!=1 or not days.valid_schedule(saved.size()): return false
	if days.stage() in range(1,Rotation.Opening.LAST+1):
		if not Rotation.Opening.valid(days.stage(),saved,collection): return false
	elif not Rotation.valid(tiers,3): return false
	carried_hundredths=credit
	tasks=saved.duplicate(true)
	if scale==10 and days.stage()==1:
		# Old tutorial patrons named both the floor and the room.
		for task in tasks.slice(0,2):
			task.question=task.question.replace("1층 ","")
	arrivals=groups
	return true

func restore(cfg: ConfigFile) -> void:
	lab=Research.new()
	solbit=Solbit.new()
	days=Days.new()
	receipt={}
	history={}
	preferred_staff=[]
	carried_hundredths=0
	tasks=TASKS
	arrivals=[]
	collection=Collection.new()
	previous_awards.clear()
	var scale := 10 if cfg.get_value("tiamat","parameter_scale",10)==10 else 1
	var old_ids = cfg.get_value("tiamat","previous_awards",[])
	if not old_ids is Array: old_ids=[]
	if cfg.has_section("run") and (cfg.get_value("run","version",0) not in [1,2,3] or not _restore_order(cfg,scale,old_ids)):
		history.clear()
		previous_awards.clear()
		solbit.damaged=true
		push_error("Invalid library snapshot")
		collection=Collection.new()
		return
	timeout_seconds=DEFAULT_TIMEOUT_SECONDS
	# 0.6.0 saved the old default as if it were a company policy.
	var previous_default = cfg.get_value("tiamat","default_timeout_seconds",240)
	var saved_limit := _counter(cfg,"timeout_seconds")
	if saved_limit!=previous_default: set_timeout_policy(saved_limit)
	sent_count=_counter(cfg,"sent_count")
	total_response_ms=_counter(cfg,"total_response_ms")
	warning_count=_counter(cfg,"warning_count")
	var completed = cfg.get_value("library","done",[])
	var left = cfg.get_value("library","departed",[])
	var expired = cfg.get_value("library","timed_out",[])
	var awards = cfg.get_value("tiamat","parameter_awards_tenths" if scale==10 else "parameter_awards_hundredths",{})
	var saved = cfg.get_value("library","notes",{})
	done.clear()
	departed.clear()
	timed_out.clear()
	awards_hundredths.clear()
	notes.clear()
	more=false
	reading_open=false
	# Only restore an accepted batch after the preceding one has ended.
	for i in tasks.size():
		if rotating():
			if i>=issued(): continue
		elif i==1:
			more = can_accept() and cfg.get_value("library","more",false)==true
			if not more: break
		elif i==LOOKUPS:
			reading_open = can_accept() and cfg.get_value("library","reading_open",false)==true
			if not reading_open: break
		if completed is Array and i in completed: done.append(i)
		elif left is Array and i in left: departed.append(i)
		elif expired is Array and i in expired: timed_out.append(i)
		# Older saves have no per-answer history. Never infer an award from
		# the outcome alone or accept an award for an open/locked request.
		if is_closed(i) and awards is Dictionary:
			var id: String=tasks[i].id
			var amount = awards.get(id)
			var maximum := _maximum_hundredths(tasks[i])
			var cap: int=200+30*(tasks[i].difficulty-1) if scale==10 or id in old_ids else maximum
			if amount is int and amount>=0 and amount<=cap/scale:
				awards_hundredths[id]=amount*scale
				if amount*scale>maximum: previous_awards[id]=true
	var closed_ids := history.keys()
	for i in tasks.size():
		if is_closed(i): closed_ids.append(tasks[i].id)
	lab.day=days.stage()
	announced=issued()
	solbit.restore_ledger(cfg,self)
	lab.restore(cfg,earned_hundredths()+solbit.total(solbit.ledger),closed_ids+solbit.closed_cases.keys(),tasks.slice(0,announced),solbit.closed_cases)
	solbit.restore(cfg,self)
	for i in announced:
		lab.receive(tasks[i],"sql" in lab.owned and not exhausted())
	var preferences = cfg.get_value("run","preferred_staff",[])
	if preferences is Array:
		for kind in preferences:
			if kind not in preferred_staff and STAFF_PRACTICE.find_key(kind) in lab.owned: preferred_staff.append(kind)
	var last := issued()-1
	active = clampi(int(cfg.get_value("library","active",0)),0,last)
	for task in pending():
		var data = saved.get(task.id) if saved is Dictionary else null
		if not data is Dictionary: continue
		var clean := _new_note()
		lab.restore_note(data,clean,task,collection.records,not cfg.has_section("research"))
		if data.get("budget_ms") is int and data.budget_ms>0:
			clean.budget_ms=data.budget_ms
		clean.remaining_ms=clampi(data.remaining_ms,0,clean.budget_ms) if data.get("remaining_ms") is int else clean.budget_ms
		# Cap legacy drafts without extending short turns or losing elapsed time.
		if saved_limit==previous_default and clean.budget_ms==saved_limit*1000 and clean.remaining_ms>timeout_seconds*1000:
			clean.budget_ms-=clean.remaining_ms-timeout_seconds*1000
			clean.remaining_ms=timeout_seconds*1000
		clean.warned=clean.remaining_ms<=WARNING_MS and data.get("warned")==true
		if data.get("requests") is int:
			clean.requests=clampi(data.requests,0,Patrons.retry_limit(task))
		if clean.requests>0:
			for key in ["first_score","best_verified"]:
				if data.get(key) is int and data[key]>=0 and data[key]<100:
					clean[key]=data[key]
		if data.get("floor") is int and data.floor in range(Catalog.FLOORS.size()):
			clean.floor = data.floor
		var rooms: Array = Catalog.FLOORS[clean.floor].rooms
		if data.get("area") is int and data.area in range(rooms.size()):
			clean.area = data.area
			if data.get("shelf") in collection.records and Catalog.stack(data.shelf) in rooms[clean.area].shelves:
				clean.shelf=data.shelf
		if rotating() and data.get("browse") is Dictionary: clean.browse=data.browse.duplicate(true)
		for key in ["place","loan"]:
			if data.get(key) in collection.records: clean[key] = data[key]
		if task.has("kind"): Reading.setup(task,clean,data)
		if task.has("staff"): Staff.setup(task,clean,data)
		notes[task.id] = clean
