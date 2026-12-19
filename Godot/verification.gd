extends Node

# Opt-in integration checks, driven through the same scene router as player
# input. Run with -- --self-test [--gallery <existing directory>].
var app
var passed := 0
var failed := 0
var gallery := ""
var simulated_ms := 0

func _elapse(ms: int) -> void:
	simulated_ms+=ms
	app._process(0.0)

func _check(value: bool, detail: String) -> void:
	if value: passed+=1
	else:
		failed+=1
		printerr("FAILED ",detail)

func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode=code
	event.pressed=true
	app._input(event)

func _click(x: int, y: int) -> void:
	var event := InputEventMouseButton.new()
	event.position = Vector2(x,y)
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=true
	app._input(event)
	event.pressed=false
	app._input(event)

func _point(p: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position=p
	app._input(event)

func _shot(filename: String, same_as := "") -> void:
	if gallery=="": return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var shot := get_viewport().get_texture().get_image()
	var path := gallery.path_join(filename+".png")
	_check(shot.save_png(path)==OK,filename+" screenshot")
	if same_as!="":
		# Only the number of earned P may differ between console histories.
		var reference := Image.load_from_file(gallery.path_join(same_as+".png"))
		var scale_factor: Vector2 = Vector2(shot.get_size())/app.page.FRAME.size
		var value: Rect2 = app.page.BUDGET_VALUE
		var region := Rect2i(Rect2(value.position*scale_factor,value.size*scale_factor).grow(2))
		shot.convert(Image.FORMAT_RGBA8)
		reference.convert(Image.FORMAT_RGBA8)
		_check(shot.get_region(region).get_data()!=reference.get_region(region).get_data(),filename+" reflects different balances")
		for img in [shot,reference]: img.fill_rect(region,Color.BLACK)
		_check(shot.get_data()==reference.get_data(),filename+" hides outcome totals")

func _until_input() -> void:
	for i in 300:
		if app.page.waiting: return
		app.page._process(.08)
	_check(false,"conversation did not settle")

func _boot() -> void:
	var tty = app.page
	var commands := PackedStringArray()
	var hidden := 0
	var kept_private := true
	var last_row := ""
	var fading := false
	var shown_ready := false
	var written := false
	for i in 600:
		if app.room!="boot": break
		tty._process(.05)
		var line: String = tty.rows.back()[0]
		if line.begins_with("Password:"):
			kept_private = kept_private and line=="Password: "
			hidden=app.audio.keys-6
		if last_row!=line and (last_row.begins_with("tm_god@") or last_row.begins_with("tm-01 login")) and not line.begins_with(last_row):
			commands.append(last_row)
		last_row=line
		if line.ends_with("./awakening.sh") and not written:
			written=true
			await _shot("startup")
		if line.begins_with("[ READY ]"):
			if not shown_ready: await _shot("logs")
			shown_ready=true
		if tty.modulate.a>0.0 and tty.modulate.a<.9: fading=true
	_check(commands==PackedStringArray(["tm-01 login: tm_god","tm_god@tm-01:~$ ls -al","tm_god@tm-01:~$ cd prod","tm_god@tm-01:~/prod$ ls -al","tm_god@tm-01:~/prod$ ./awakening.sh"]),"shell sequence "+str(commands))
	_check(kept_private and hidden==10,"invisible password")
	_check(app.audio.enters==6 and app.audio.keys==49,"typing counts: "+str(app.audio.keys))
	var key: AudioStreamWAV = app.audio.sounds.key
	var enter: AudioStreamWAV = app.audio.sounds.enter
	_check(key.resource_path.ends_with("keystroke.wav") and key.get_length()>.20,"recorded key press/release")
	_check(enter.resource_path.ends_with("enter.wav") and enter.get_length()>.12,"recorded Enter")
	_check(key.data!=enter.data and key.mix_rate==32000 and enter.mix_rate==32000,"distinct PCM recordings")
	_check(shown_ready and fading and app.room=="talk","ready and fade")

func _restart() -> void:
	_key(KEY_ESCAPE)
	_click(225,467)
	_check(app.page.mode=="reset","new game confirmation")
	_click(445,519)
	_check(app.room=="boot" and app.answers=="","cleared route")
	_key(KEY_SPACE)
	_check(app.room=="talk","skip")
	_until_input()

func _exercise_library() -> void:
	var catalog := preload("res://catalog.gd")
	var sample := preload("res://assignments.gd").new()
	sample.restore(ConfigFile.new())
	_check(sample.pending().size()==1 and sample.done.is_empty(),"upgrade without library section")
	sample.begin(sample.pending()[0])
	var seen: Array[String] = []
	var widest := 0.0
	for floor_data in catalog.FLOORS:
		for area in floor_data.rooms:
			for key in area.shelves:
				if catalog.BOOKS.has(key) and key not in seen: seen.append(key)
				sample.note().place=key
				sample.note().loan=key
				for line in sample.draft():
					widest=maxf(widest,app.page.ui_font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x)
	_check(widest<=510.0,"all book replies fit the text box, max %s" % widest)
	_check(seen.size()==catalog.BOOKS.size() and seen.size()==27,"unique shelves with lending records")
	_check(catalog.location("A-12")=="2층 아동자료실 A-12 서가","library matches tutorial")
	sample.note().place="S-21"
	sample.note().loan="C-11"
	_check(catalog.circulation("C-11")==catalog.circulation("S-21") and sample.submit().score==50,"wrong title with same stock gets no loan credit")
	_key(KEY_Q)
	_click(1445,663)
	_check(app.room=="library" and app.page.data.floor==0,"start assigned request from Q")
	if app.room!="library": return
	await _shot("library-1f")
	_click(208,840)
	_check(app.page.data.floor==0,"no basement")
	_click(518,537)
	_check(app.page.data.floor==1,"elevator up")
	_click(562,537)
	_check(app.page.data.floor==0,"elevator down")
	_click(284,556)
	_check(app.page.data.area==2 and app.page._rows()==0,"service space information")
	_click(1454,807)
	_check(not app.page.reply.visible,"cannot send empty draft")
	_click(208,777)
	_check(app.page.data.floor==1 and app.page.data.area==-1,"move up and clear open room")
	await _shot("library-2f")
	_click(284,263)
	_click(1274,501)
	_check(app.page.data.shelf=="A-12" and catalog.status("A-12")=="대출 중","borrowed book reached through room")
	_key(KEY_UP)
	_key(KEY_UP)
	_check(app.page.data.floor==2,"no fourth floor")
	await _shot("library-3f")
	_click(405,191)
	_check(app.page.data.shelf=="S-22" and catalog.status("S-22")=="관내 열람","shelf click reaches reference book")
	_click(1470,516)
	_click(1470,636)
	_click(1454,807)
	_click(920,651)
	_check(app.page.reply.result.score==0 and app.jobs.pending().size()==1,"incorrect reply retained for correction")
	await _shot("library-wrong")
	_click(780,651)
	_click(1092,280)
	_check(app.page.data.area==0 and app.page.data.shelf=="","back to holdings")
	await _shot("library-books")
	_click(1217,500)
	_check(app.page.data.shelf=="S-21","astronomy title selected")
	await _shot("library-book")
	_click(1470,516)
	_click(1454,807)
	_click(622,650)
	_check(not app.page.reply.visible and app.page.data.place=="S-21","review cancelled without sending")
	_click(1470,516)
	_check(app.page.data.place=="","can withdraw evidence")
	_click(1470,516)
	_click(208,840)
	_check(app.page.data.place=="S-21","evidence persists across floors")
	_click(284,191)
	_click(1470,636)
	_check(app.page.data.loan=="A-12" and app.page.data.place=="S-21","different sources in draft")
	_click(1418,48)
	_check(app.room=="core" and app.page.missions.pending.size()==1,"leaving does not complete")
	var prior: Dictionary = app.jobs.note().duplicate(true)
	_click(1308,787)
	_key(KEY_RIGHT)
	_key(KEY_UP)
	_key(KEY_UP)
	_click(314,250)
	_key(KEY_ESCAPE)
	_check(app.room=="core" and app.jobs.note()==prior,"preview preserves active floor, shelf and both sources")
	_key(KEY_Q)
	_click(1445,663)
	_check(app.page.data.floor==1 and app.page.data.shelf=="A-12","return to active shelf")
	var path := "user://library-test-%d.cfg" % OS.get_process_id()
	app.save(path)
	app.restore(path)
	app.go(app.progress)
	_check(app.room=="library" and app.page.data.place=="S-21" and app.page.data.loan=="A-12","saved draft loaded")
	_key(KEY_R)
	_key(KEY_ENTER)
	_check(app.page.reply.result.score==50 and app.page.reply.result.place and app.page.data.loan=="","partial credit, keep location only")
	_check(app.jobs.awards_tenths.is_empty(),"no interim payment on follow-up")
	await _shot("library-partial")
	_key(KEY_ENTER)
	_key(KEY_UP)
	_key(KEY_1)
	_key(KEY_2)
	_key(KEY_2)
	_check(app.page.data.loan=="S-21" and app.jobs.draft().size()==2,"keyboard navigation and correct draft")
	await _shot("library-evidence")
	_click(1454,807)
	await _shot("library-review")
	_click(920,651)
	_check(app.page.reply.result.score==100 and app.jobs.pending().is_empty(),"first request complete")
	_check(app.jobs.reward_tenths()==16,"0, 50, 100 retains the first score and two follow-ups")
	await _shot("library-success")
	_click(800,650)
	_check(app.room=="core" and app.page.missions.pending.is_empty(),"return to cleared Q")
	app.page.missions._process(.4)
	await _shot("library-cleared")
	_click(1272,647)
	_check(app.page.missions.pending.size()==2,"accept follow-up pair")
	_click(1418,354)
	_check(app.page.missions.task_index==1,"choose assigned Q-003")
	await _shot("library-select")
	_click(1445,663)
	_check(app.page.task.id=="Q-003","selected task opened")
	_click(284,191)
	_key(KEY_2)
	_key(KEY_R)
	_key(KEY_ENTER)
	_check(app.page.reply.result.score==50 and app.page.reply.result.loan,"partial loan-only reply")
	_key(KEY_ESCAPE)
	_key(KEY_1)
	_key(KEY_R)
	_key(KEY_ENTER)
	_check(app.page.reply.result.score==100 and app.jobs.pending().size()==1,"reference answer accepted")
	_key(KEY_ESCAPE)
	_key(KEY_ENTER)
	_check(app.room=="library" and app.page.task.id=="Q-002","remaining task by keyboard")
	_key(KEY_UP)
	_click(284,191)
	_key(KEY_1)
	_key(KEY_2)
	_key(KEY_R)
	_check(app.page.reply.lines.size()==3 and app.page.reply.lines[2].contains("9월 17일"),"due date in draft")
	await _shot("library-due")
	_key(KEY_ENTER)
	_check(app.jobs.pending().is_empty() and app.page.reply.result.score==100,"all three complete")
	app.save(path)
	app.restore(path)
	app.go(app.progress)
	_check(app.room=="core" and app.page.missions.pending.is_empty() and app.jobs.can_accept(),"completed lookups unlock reading")
	_check(app.jobs.balance_tenths()==60,"lookup awards 1.6, 2.1 and 2.3 survive resume")
	_key(KEY_Q)
	app.page.missions._process(.4)
	await _shot("mission-empty")
	await _exercise_reading(path)
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)
	app.page.missions._process(.4)
	await _shot("budget-balance")
	await _exercise_departures(path)
	await _exercise_timeouts(path)
	if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

const Reading := preload("res://reading_rules.gd")
const Texts := preload("res://excerpts.gd")

# Check all source pairs including swapped roles and duplicate pages. Even
# with every loan already checked the first pool cannot give a perfect score.
func _pilot_ceiling(task: Dictionary, seed_value: int, revised: bool) -> int:
	var d := {}
	Reading.setup(task,d,{"seed_value":seed_value,"revised":revised,"unfolded":true})
	for src in task.pages: d.checked.append(Texts.shelf(src))
	var best := 0
	for left in task.pages:
		for right in task.pages:
			d.sources=[left,right]
			for i in Reading.choices(d,left,0):
				for j in Reading.choices(d,right,1):
					d.picks=[i,j]
					best=maxi(best,Reading.evaluate(task,d).score)
	return best

func _test_pilot() -> void:
	var legacy := ConfigFile.new()
	legacy.set_value("library","more",true)
	legacy.set_value("library","done",[0,1,2])
	var jobs := preload("res://assignments.gd").new()
	jobs.restore(legacy)
	_check(jobs.can_accept() and jobs.done.size()==3 and not jobs.reading_open,"previous save unlocks pilot")
	jobs.accept()
	var tasks := jobs.pending()
	_check(tasks.size()==3,"three planned requests")
	for task in tasks:
		jobs.begin(task)
		var d := jobs.note()
		var consistent := true
		for seed_value in 16:
			d.seed_value=seed_value
			d.revised=false
			for src in task.pages:
				var a := Reading.choices(d,src,0)
				var b := Reading.choices(d,src,1)
				consistent = consistent and ((0 in a)!=(0 in b)) and a.size()==3 and b.size()==3
				consistent = consistent and 2 in a and 2 in b and a==Reading.choices(d,src,0)
				for id in 4:
					consistent = consistent and not Texts.sentence(task,src,id).is_empty()
			d.revised=true
			for src in task.pages:
				for j in 2:
					var opts := Reading.choices(d,src,j)
					consistent = consistent and opts.size()==4 and 0 in opts
		_check(consistent,"stable pilot choices with reachable repair "+task.id)
		for missing in 2:
			var limit := 85 if task.kind==4 else 70
			_check(_pilot_ceiling(task,missing,false)==limit,"initial ceiling "+task.id+" slot "+str(missing))
			_check(_pilot_ceiling(task,missing,true)==100,"repair possible "+task.id+" slot "+str(missing))
		d.picks=[0,0]
		match task.kind:
			2:
				d.sources=["a6","a18"]
				_check(Reading.evaluate(task,d).score==100,"two story scenes")
				d.sources[1]="l14"
				_check(Reading.evaluate(task,d).score==70,"cross-book scene")
				d.sources[0]="b8"
				_check(Reading.evaluate(task,d).score==0,"wrong title")
			3:
				d.sources=["y42","y8"]
				_check(Reading.evaluate(task,d).score==100,"summary can reverse sentence order")
				d.sources=["y8","y89"]
				_check(Reading.evaluate(task,d).score==30,"ending penalty only on submission")
				d.sources=["y8","y42"]
				d.picks=[0,2]
				_check(Reading.evaluate(task,d).score==70,"reversed time is hallucinated")
			4:
				for pair in [["g14","s31"],["g14","b24"],["b12","s31"]]:
					d.sources=pair
					d.checked=[]
					_check(Reading.evaluate(task,d).score==70,"missing loans")
					d.checked=["A-11","A-13","S-21"]
					_check(Reading.evaluate(task,d).score==100,"valid books "+str(pair))
				d.sources=["b12","b24"]
				_check(Reading.evaluate(task,d).score==50,"one book twice")
				d.sources=["s31","g14"]
				_check(Reading.evaluate(task,d).score==0,"day and night reversed")
				d.sources=["b12","r23"]
				_check(Reading.evaluate(task,d).score==50,"borrowed photo book is not a night guide")
				d.sources=["g14","s31"]
				_check("꿈』을" in Reading.draft(task,d,0) and "지도』를" in Reading.draft(task,d,1),"Korean title particles")
				d.picks=[0,2]
				var answer := Reading.evaluate(task,d)
				_check(answer.score==85 and "방법" in answer.reply and answer.retry==1,"checked loan but invented activity")
				d.picks=[0,0]
				d.checked=["A-11"]
				answer=Reading.evaluate(task,d)
				_check(answer.score==85 and "빌릴" in answer.reply and answer.retry==1,"missing loan has different feedback")
	var invalid := {}
	Reading.setup(tasks[0],invalid,{"seed_value":1,"page":"s31","sources":["a6","a18"],"picks":[6,0],"checked":[null]})
	_check(Reading.count(invalid)==0 and invalid.page=="b8","reject unavailable saved options and wrong excerpt")

func _choose(id: int) -> void:
	var index: int=app.page.pool.find(id)
	_check(index>=0,"choice offered "+str(id))
	if index>=0: _key((KEY_1+index) as Key)

func _exercise_reading(path: String) -> void:
	_test_pilot()
	_click(1272,647)
	_check(app.page.missions.pending.size()==3,"accept reading missions")
	await _shot("pilot-queue")
	_key(KEY_ENTER)
	_check(app.room=="reading","enter reader from queue")
	if app.room!="reading": return
	app.page.data.seed_value=1
	_key(KEY_R)
	_check(app.page.mode=="read","no empty review")
	_click(164,652)
	_click(123,474)
	_check(app.page.data.questioned and app.page.data.page=="a6","ask patron and browse")
	_choose(0)
	_click(536,511)
	_check(app.page.data.page=="a18" and app.page.data.slot==1 and 0 not in app.page.pool,"first pilot has no exact second scene")
	_choose(2)
	await _shot("pilot-find")
	var snapshot: Dictionary=app.page.data.duplicate(true)
	var pool: Array=app.page.pool.duplicate()
	app.save(path)
	app.restore(path)
	app.go(app.progress)
	_check(app.room=="reading" and app.page.data==snapshot and app.page.pool==pool,"no reroll on save and restore")
	_click(877,261)
	_check(app.room=="library" and app.page.data.shelf=="A-12" and app.page.data.floor==1,"show book on map")
	_click(1209,496)
	_check(app.room=="reading" and app.page.data.page=="a18","map returns to same excerpt")
	_key(KEY_R)
	_key(KEY_ESCAPE)
	_check(not app.page.data.revised and app.page.data.picks==[0,2],"cancel never changes choices")
	_click(1481,789)
	await _shot("pilot-review")
	_click(1014,706)
	_check(app.page.mode=="result" and app.page.result.score==70 and app.page.result.hallucinations.size()==1,"wrong recipient feedback")
	_check(app.jobs.pending().size()==3 and app.page.data.picks[0]==0,"partial result retains correct sentence")
	await _shot("pilot-error")
	_key(KEY_ENTER)
	_check(app.page.data.revised and app.page.pool.size()==4,"revision adds options")
	_choose(0)
	_key(KEY_R)
	_key(KEY_RIGHT)
	_key(KEY_ENTER)
	_check(app.page.result.score==100 and app.jobs.pending().size()==2,"fixed answer resolves Q004")
	_key(KEY_ESCAPE)
	_key(KEY_ENTER)
	_check(app.room=="reading" and app.page.task.id=="Q-005","summary next")
	_check(not app.page.data.revised,"a revision is local to one request")
	_click(130,565)
	_key(KEY_1)
	_check(app.page.data.page=="y89" and Reading.count(app.page.data)==0,"hidden last chapter")
	_key(KEY_D)
	_choose(1)
	_key(KEY_DOWN)
	_choose(1)
	_key(KEY_R)
	_click(718,702)
	_check(app.page.mode=="consult" and app.page.data.revised and not app.page.data.spoiled and app.page.data.requests==0 and app.jobs.pending().size()==2,"staff recheck sends nothing")
	await _shot("pilot-staff")
	_key(KEY_ENTER)
	_key(KEY_LEFT)
	_choose(0)
	_key(KEY_R)
	_click(1020,701)
	_check(app.page.data.spoiled and app.page.result.score<100,"sending spoiler is remembered")
	_key(KEY_ENTER)
	_key(KEY_LEFT)
	_click(128,296)
	_choose(0)
	_key(KEY_RIGHT)
	_click(173,478)
	_choose(0)
	await _shot("pilot-summary")
	_key(KEY_R)
	_click(1048,717)
	_check(app.page.result.score==100 and app.page.data.spoiled,"summary fixed after spoiler")
	_key(KEY_ENTER)
	_key(KEY_ENTER)
	_check(app.room=="reading" and app.page.task.id=="Q-006","recommendations")
	_key(KEY_1)
	_key(KEY_DOWN)
	_key(KEY_DOWN)
	_key(KEY_DOWN)
	_key(KEY_2)
	_key(KEY_R)
	_key(KEY_RIGHT)
	_key(KEY_ENTER)
	_check(app.page.mode=="consult" and app.page.data.revised,"can avoid sending hallucinated text by keyboard")
	_key(KEY_ENTER)
	_key(KEY_LEFT)
	_choose(0)
	_key(KEY_RIGHT)
	_choose(0)
	_key(KEY_R)
	_click(1040,704)
	_check(app.page.result.score==70,"recommendation needs circulation checks")
	_key(KEY_ESCAPE)
	_key(KEY_LEFT)
	_key(KEY_D)
	_key(KEY_RIGHT)
	_click(891,262)
	await _shot("pilot-shelf")
	_click(1364,616)
	_key(KEY_R)
	_check(app.room=="reading" and app.page.data.checked==["A-11","S-21"],"two ways to check loans")
	_key(KEY_ESCAPE)
	_check(app.room=="core" and app.page.missions.pending.size()==1,"exit reader")
	app.save(path)
	app.restore(path)
	app.go(app.progress)
	_key(KEY_Q)
	_key(KEY_ENTER)
	_check(app.room=="reading" and app.page.data.revised and app.page.data.sources==["g14","s31"] and app.page.data.checked.size()==2,"resume sources and revision")
	await _shot("pilot-books")
	_key(KEY_R)
	await _shot("pilot-books-review")
	_click(1011,693)
	_check(app.page.result.score==100 and app.page.data.requests==1 and app.jobs.done.size()==6 and app.jobs.departed.is_empty(),"last reply solves Q-006 and all six are resolved")
	_check(app.jobs.reward_tenths()==29,"first answer without loans still contributes to a later resolution")
	await _shot("pilot-success")
	_key(KEY_ENTER)
	app.save(path)
	app.restore(path)
	app.go(app.progress)
	_check(app.room=="core" and not app.jobs.can_accept() and app.jobs.pending().is_empty() and app.jobs.done.size()==6,"restored six requests")
	_check(app.jobs.balance_tenths()==138,"six rounded rewards persist exactly once")
	_key(KEY_Q)
	app.page.missions._process(.4)
	await _shot("pilot-complete")

const Jobs := preload("res://assignments.gd")
const TURN_MS := Jobs.DEFAULT_TIMEOUT_SECONDS*1000

func _correct_draft(jobs) -> void:
	var task: Dictionary = jobs.current()
	var data: Dictionary = jobs.note()
	if jobs.is_reading():
		data.revised=true
		data.sources={2:["a6","a18"],3:["y8","y42"],4:["g14","s31"]}[task.kind]
		data.picks=[0,0]
		data.checked=["A-11","S-21"]
	else:
		data.place=task.target
		data.loan=task.target

func _test_parameter_budget() -> void:
	var perfect := Jobs.new()
	var corrected := Jobs.new()
	var cfg := ConfigFile.new()
	var maximum := [20,23,23,26,29,32]
	var partial := [3,3,3,5,5,7]
	var recovered := [18,21,21,24,27,30]
	for i in Jobs.TASKS.size():
		var task: Dictionary = Jobs.TASKS[i]
		for run in [perfect,corrected]:
			if run.can_accept(): run.accept()
			run.begin(task)
			_correct_draft(run)
		perfect.submit()
		_check(perfect.reward_tenths()==maximum[i],"full reward "+task.id)
		var data := corrected.note()
		if corrected.is_reading(): data.picks[1]=1
		else: data.loan=""
		var first := corrected.submit()
		_check(first.score==[50,50,50,70,70,85][i] and first.verified and not corrected.awards_tenths.has(task.id),"verified first answer, unpaid "+task.id)
		corrected.store(cfg)
		var expired := Jobs.new()
		expired.restore(cfg)
		_correct_draft(expired)
		expired.advance_response(TURN_MS)
		_check(expired.reward_tenths()==partial[i] and not expired.notes.has(task.id),"timeout pays only sent evidence "+task.id)
		var lost := Jobs.new()
		lost.restore(cfg)
		if lost.is_reading(): lost.note().picks=[2,2]
		else: lost.note().place="C-11"
		for attempt in 3:
			if lost.submit().departed: break
		_check(lost.reward_tenths()==partial[i] and i in lost.departed,"departure preserves best evidence "+task.id)
		var balance := lost.balance_tenths()
		_check(lost.submit().is_empty() and not lost.advance_response(TURN_MS) and lost.balance_tenths()==balance,"closed request cannot pay twice "+task.id)
		corrected.restore(cfg)
		_correct_draft(corrected)
		corrected.submit()
		_check(corrected.reward_tenths()==recovered[i],"follow-up resolved after reload "+task.id)
		if i==2:
			_check(perfect.balance_tenths()==66 and corrected.balance_tenths()==60,"intro balance for two paths")
	_check(perfect.balance_tenths()==153 and corrected.balance_tenths()==141,"two full campaign balances")
	perfect.store(cfg)
	corrected.restore(cfg)
	corrected.restore(cfg)
	_check(corrected.balance_tenths()==153 and corrected.awards_tenths.size()==6,"reloading never accumulates awards")

	# Same total score can represent very different evidence.
	var old := ConfigFile.new()
	old.set_value("library","more",true)
	old.set_value("library","done",[0,1,2])
	old.set_value("library","reading_open",true)
	var sample := Jobs.new()
	sample.restore(old)
	_check(sample.balance_tenths()==0 and sample.done.size()==3,"old completed requests have no invented payouts")
	for i in [3,4,5]:
		sample.begin(Jobs.TASKS[i])
		_correct_draft(sample)
		var note := sample.note()
		match i:
			3: note.picks=[1,1]
			4: note.sources[1]="y89"
			5: note.checked=[]
		var response := sample.submit()
		_check(response.score==[40,30,70][i-3] and not response.verified,"title, spoiler or unchecked loans cannot earn partial credit "+str(i))
		sample.advance_response(TURN_MS)
	_check(sample.balance_tenths()==0,"no partial reward for unsupported answers")
	sample.restore(old)
	sample.begin(Jobs.TASKS[5])
	_correct_draft(sample)
	sample.note().checked=["A-11"]
	sample.note().picks[1]=1
	_check(sample.submit().points==[50,20],"one complete recommendation")
	sample.advance_response(TURN_MS)
	_check(sample.reward_tenths()==6,"one complete recommendation at 70 earns 0.6 P")
	old.set_value("tiamat","parameter_awards_tenths",{"Q-001":-1,"Q-002":24,"Q-003":"23","Q-004":26,"Q-099":1234})
	sample.restore(old)
	_check(sample.awards_tenths.is_empty(),"invalid, unknown and pending awards ignored")

# Run both outcomes from exactly the same last-chance save for each patron.
func _test_patience() -> void:
	var jobs := Jobs.new()
	var legacy := ConfigFile.new()
	legacy.set_value("library","notes",{"Q-001":{"place":"S-21"}})
	jobs.restore(legacy)
	_check(jobs.note().requests==0 and jobs.note().place=="S-21","old draft starts with a full retry allowance")
	var damaged := ConfigFile.new()
	damaged.set_value("library","done",[0,0,4])
	damaged.set_value("library","departed",[0,3,-1])
	damaged.set_value("library","more",true)
	damaged.set_value("library","reading_open",true)
	damaged.set_value("library","notes",{"Q-002":{"requests":12},"Q-003":{"requests":-1}})
	var repaired := Jobs.new()
	repaired.restore(damaged)
	_check(repaired.done==[0] and repaired.departed.is_empty() and not repaired.reading_open,"conflicting and locked outcomes ignored")
	_check(repaired.notes["Q-002"].requests==2 and repaired.notes["Q-003"].requests==0,"restored retries bounded by personality")
	var limits := [3,2,1,3,2,1]
	for index in Jobs.TASKS.size():
		if jobs.can_accept(): jobs.accept()
		var task: Dictionary = jobs.pending()[0]
		jobs.begin(task)
		var data := jobs.note()
		_check(jobs.active==index and data.requests==0,"new patron "+task.id)
		if jobs.is_reading():
			data.sources=[task.pages[0],task.pages[0]]
			data.picks=[2,2]
		else:
			data.place="C-11"
			data.loan="C-11"
		var last_line := ""
		for n in limits[index]:
			var response := jobs.submit()
			_check(not response.ended and data.requests==n+1 and response.reply!=last_line,"new request %d for %s" % [n+1,task.id])
			_check("마지막 기회" not in response.reply and "한 번만 더" not in response.reply,"no retry warning "+task.id)
			last_line=response.reply
		var cfg := ConfigFile.new()
		jobs.store(cfg)
		var corrected := Jobs.new()
		corrected.restore(cfg)
		_check(corrected.note().requests==limits[index],"last opportunity saved for "+task.id)
		_correct_draft(corrected)
		var good := corrected.submit()
		_check(good.ended and not good.departed and good.score==100 and index in corrected.done,"last answer accepted "+task.id)
		var failed_answer := jobs.submit()
		_check(failed_answer.ended and failed_answer.departed and failed_answer.reply==task.farewell and jobs.done.is_empty(),"exit without credit "+task.id)
		_check(jobs.submit().is_empty() and jobs.departed.size()==index+1 and task not in jobs.pending(),"no double submission "+task.id)
		jobs.store(cfg)
		jobs=Jobs.new()
		jobs.restore(cfg)
		_check(jobs.is_closed(index) and jobs.departed.size()==index+1 and not jobs.notes.has(task.id),"departed patron stays gone "+task.id)
	_check(not jobs.can_accept() and jobs.pending().is_empty() and jobs.done.is_empty(),"all failures still reach the end")
	_check(jobs.patron_totals()=={"resolved":0,"departed":Jobs.TASKS.size(),"timed_out":0},"restored departures counted once")

# The same draft must render identically on the first and final attempt.
func _check_private_review() -> void:
	if gallery=="": return
	var data: Dictionary = app.jobs.note()
	var actual: int = data.requests
	var before := get_viewport().get_texture().get_image().get_data()
	data.requests=0
	app.page.queue_redraw()
	if app.room=="library": app.page.reply.queue_redraw()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var after := get_viewport().get_texture().get_image().get_data()
	data.requests=actual
	_check(actual>0 and before==after,"identical review regardless of retries in "+app.room)

func _exercise_departures(path: String) -> void:
	_restart()
	_key(KEY_1)
	_until_input()
	_key(KEY_ENTER)
	_key(KEY_Q)
	_key(KEY_ENTER)
	_click(284,191)
	for i in 3:
		_key(KEY_1)
		_key(KEY_R)
		_key(KEY_ENTER)
		_check(app.page.reply.visible and app.page.data.requests==i+1,"lookup retry "+str(i+1))
		if i==2: await _shot("patron-lookup-last")
		_key(KEY_ENTER)
	_key(KEY_1)
	_key(KEY_R)
	_key(KEY_ESCAPE)
	app.save(path)
	app.restore(path)
	app.go(app.progress)
	_check(app.page.data.requests==3 and app.page.data.place=="C-12","cancel and reload preserve final try")
	_key(KEY_R)
	await _shot("patron-lookup-review")
	await _check_private_review()
	_key(KEY_ENTER)
	_check(app.page.reply.result.departed and app.progress=="core" and app.jobs.done.is_empty(),"first patron walks out")
	await _shot("patron-lookup-exit")
	_key(KEY_ESCAPE)
	_check(app.room=="core" and app.jobs.can_accept() and app.page.missions.pending.is_empty(),"Esc exits finished lookup")
	_key(KEY_ENTER)
	for task in app.jobs.pending():
		app.jobs.begin(task)
		_correct_draft(app.jobs)
		app.jobs.submit()
	app.save(path)
	app.restore(path)
	app.go(app.progress)
	_check(app.jobs.done.size()==2 and app.jobs.departed==[0] and app.jobs.can_accept(),"mixed lookup results unlock reading")
	_key(KEY_Q)
	app.page.missions._process(.4)
	await _shot("patron-unlock","mission-empty")
	_key(KEY_ENTER)
	_key(KEY_UP)
	_key(KEY_ENTER)
	_check(app.room=="reading" and app.page.task.id=="Q-006","pick hurried patron")
	_key(KEY_DOWN)
	_choose(2)
	_key(KEY_R)
	_click(1010,704)
	_check(not app.page.result.ended and app.page.data.requests==1,"hurried patron asks just once")
	await _shot("patron-last")
	_key(KEY_ENTER)
	_key(KEY_RIGHT)
	_key(KEY_DOWN)
	_key(KEY_DOWN)
	_choose(2)
	_key(KEY_R)
	_click(714,700)
	_check(app.page.mode=="consult" and app.page.data.requests==1,"librarian does not consume last answer")
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)
	app.page.missions._process(.4)
	await _shot("patron-queue")
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	_check(app.page.task.id=="Q-004" and app.page.data.requests==0,"patience is not shared between patrons")
	_key(KEY_ESCAPE)
	_key(KEY_UP)
	_key(KEY_ENTER)
	_key(KEY_LEFT)
	_choose(0)
	_key(KEY_RIGHT)
	app.save(path)
	app.restore(path)
	app.go(app.progress)
	_check(app.page.data.requests==1 and app.page.data.sources==["b12","s31"],"reload preserves reading retry and draft")
	await _shot("patron-reading")
	_key(KEY_R)
	await _shot("patron-review")
	await _check_private_review()
	_click(1013,699)
	_check(app.page.result.score==55 and app.page.result.departed and app.jobs.pending().size()==2,"incomplete final recommendation ends request")
	await _shot("patron-exit")
	app.save(path)
	_click(801,699)
	_check(app.room=="core" and app.page.missions.pending.size()==2,"terminal reading result returns to queue")
	app.restore(path)
	app.go(app.progress)
	_check(app.room=="core" and app.jobs.departed==[0,5] and app.jobs.pending().size()==2,"closing on exit screen cannot revive a patron")
	for task in app.jobs.pending():
		app.jobs.begin(task)
		_correct_draft(app.jobs)
		app.jobs.submit()
	app.save(path)
	app.restore(path)
	app.go(app.progress)
	_key(KEY_Q)
	app.page.missions._process(.4)
	_check(app.jobs.patron_totals()=={"resolved":4,"departed":2,"timed_out":0} and app.page.missions.pending.is_empty(),"restored internal totals for both outcomes")
	await _shot("patron-summary","pilot-complete")
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)

func _test_timeout_policy() -> void:
	var legacy := ConfigFile.new()
	legacy.set_value("tiamat","timeout_seconds",240)
	legacy.set_value("library","notes",{"Q-001":{"budget_ms":240_000,"remaining_ms":193_000,"place":"C-12"}})
	var upgraded := Jobs.new()
	upgraded.restore(legacy)
	_check(upgraded.timeout_seconds==120 and upgraded.note().remaining_ms==120_000,"upgrade the old default and cap long turns")
	upgraded.submit()
	_check(upgraded.total_response_ms==47_000 and upgraded.note().remaining_ms==120_000,"upgrade preserves elapsed time and resets on follow-up")
	legacy.set_value("library","notes",{"Q-001":{"budget_ms":240_000,"remaining_ms":18_000,"warned":true}})
	upgraded.restore(legacy)
	_check(upgraded.note().remaining_ms==18_000 and upgraded.note().warned,"upgrade never extends a short turn")
	upgraded.set_timeout_policy(240)
	upgraded.store(legacy)
	upgraded.restore(legacy)
	_check(upgraded.timeout_seconds==240,"an explicit future policy may still use the old duration")

	var jobs := Jobs.new()
	var cfg := ConfigFile.new()
	cfg.set_value("library","notes",{"Q-001":{"requests":1,"place":"C-12"}})
	jobs.restore(cfg)
	_check(jobs.note().remaining_ms==TURN_MS and jobs.note().requests==1,"legacy draft retains retries and starts with a full turn")
	jobs.advance_response(TURN_MS-25_000)
	jobs.set_timeout_policy(300)
	jobs.store(cfg)
	jobs=Jobs.new()
	jobs.restore(cfg)
	_check(jobs.timeout_seconds==300 and jobs.note().remaining_ms==25_000 and jobs.note().budget_ms==TURN_MS,"policy saved without changing current turn")
	var again := jobs.submit()
	_check(not again.ended and jobs.note().remaining_ms==300_000 and jobs.total_response_ms==TURN_MS-25_000,"new policy applies only to next question")
	jobs.set_timeout_policy(0)
	_check(jobs.timeout_seconds==300,"reject invalid policy")
	jobs=Jobs.new()
	jobs.set_timeout_policy(20)
	jobs.begin(jobs.pending()[0])
	jobs.advance_response(0)
	jobs.advance_response(1000)
	_check(jobs.warning_count==1 and jobs.note().remaining_ms==19_000,"a short policy warns immediately and only once")
	jobs=Jobs.new()
	for index in Jobs.TASKS.size():
		if jobs.can_accept(): jobs.accept()
		jobs.begin(jobs.pending()[0])
		var line: String=jobs.current().timeout_reply
		_check(line!="" and app.page.ui_font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x<666,"timeout exit fits "+str(index))
		_check(jobs.note().remaining_ms==TURN_MS and not jobs.advance_response(TURN_MS-1),"uniform budget "+str(index))
		_check(jobs.advance_response(1) and jobs.is_closed(index) and jobs.timed_out.size()==index+1,"deadline closes only current request "+str(index))
		_check(not jobs.advance_response(1) and jobs.submit().is_empty(),"no repeat timeout or late submission "+str(index))
		jobs.store(cfg)
		jobs=Jobs.new()
		jobs.restore(cfg)
	_check(jobs.pending().is_empty() and not jobs.can_accept() and jobs.timed_out.size()==6,"timeout unlocks subsequent batches and persists")
	_check(jobs.sent_count==0 and jobs.warning_count==6 and jobs.departed.is_empty() and jobs.done.is_empty(),"no score or accuracy departure on timeout")
	_check(jobs.balance_tenths()==0 and jobs.awards_tenths.size()==6,"six first-turn timeouts settle at zero")
	cfg.set_value("library","done",[0])
	cfg.set_value("library","departed",[0,1])
	cfg.set_value("library","timed_out",[0,1,2,2,7,-1])
	jobs.restore(cfg)
	_check(jobs.done==[0] and jobs.departed==[1] and jobs.timed_out==[2],"conflicting and duplicate outcomes counted only once")

func _exercise_timeouts(path: String) -> void:
	_restart()
	_key(KEY_1)
	_until_input()
	_key(KEY_ENTER)
	_key(KEY_Q)
	_elapse(500_000)
	_check(app.jobs.notes.is_empty(),"preview has no timer")
	_key(KEY_ENTER)
	_elapse(TURN_MS-30_001)
	_check(not app.warning.visible and app.jobs.note().remaining_ms==30_001,"no early warning")
	_elapse(1)
	_check(app.warning.visible and app.jobs.warning_count==1,"warning starts at exactly thirty seconds")
	await _shot("timeout-warning")
	var bright: float=app.warning.glow
	_elapse(800)
	_check(app.warning.glow<bright,"warning pulses")
	_click(284,191)
	_key(KEY_1)
	_key(KEY_R)
	_elapse(24_200)
	_check(app.page.reply.visible and app.warning.visible and app.jobs.note().remaining_ms==5000,"review keeps the deadline")
	await _shot("timeout-lookup-review")
	_elapse(4999)
	_key(KEY_ENTER)
	_check(app.room=="library" and app.jobs.note().requests==1 and app.jobs.note().remaining_ms==TURN_MS and not app.warning.visible,"on-time lookup triggers a fresh follow-up")
	_key(KEY_ENTER)
	_key(KEY_1)
	_key(KEY_R)
	simulated_ms+=TURN_MS
	_key(KEY_ENTER)
	_check(app.room=="timeout" and app.progress=="core" and app.jobs.timed_out==[0],"deadline wins over send between frames")
	_check(app.jobs.sent_count==1 and app.jobs.total_response_ms==TURN_MS-1 and app.jobs.departed.is_empty(),"expired draft excluded from answer statistics")
	await _shot("timeout-prompt")
	app.save(path)
	_click(803,691)
	_check(app.room=="core" and app.page.missions.pending.is_empty(),"timeout button returns to queue")
	app.restore(path)
	app.go(app.progress)
	_check(app.room=="core" and app.jobs.timed_out==[0] and app.jobs.can_accept() and app.jobs.notes.is_empty(),"load cannot resurrect timed-out patron")
	_key(KEY_Q)
	_key(KEY_ENTER)
	_key(KEY_ENTER)
	_correct_draft(app.jobs)
	_key(KEY_R)
	_key(KEY_ENTER)
	_elapse(300_000)
	_check(app.room=="library" and app.jobs.done==[1],"successful result cannot time out")
	_key(KEY_ESCAPE)
	_key(KEY_ENTER)
	_click(284,191)
	_key(KEY_1)
	for i in 2:
		_key(KEY_R)
		_key(KEY_ENTER)
		_key(KEY_ESCAPE)
	_check(app.jobs.patron_totals()=={"resolved":1,"departed":1,"timed_out":1},"three distinct outcomes in the same batch")
	_key(KEY_ENTER)
	_key(KEY_ENTER)
	_elapse(60_000)
	_key(KEY_ESCAPE)
	_elapse(500_000)
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	_elapse(3000)
	_key(KEY_ESCAPE)
	_key(KEY_UP)
	_key(KEY_ENTER)
	_check(app.jobs.current().id=="Q-004" and app.jobs.note().remaining_ms==TURN_MS-60_000 and app.jobs.notes["Q-005"].remaining_ms==TURN_MS-3000,"console pause and independent budgets")
	_choose(2)
	_key(KEY_RIGHT)
	_choose(2)
	_key(KEY_R)
	_click(718,702)
	_elapse(TURN_MS-90_000)
	_check(app.page.mode=="consult" and app.jobs.note().remaining_ms==30_000,"librarian does not renew a turn")
	_key(KEY_ENTER)
	_click(666,42)
	_elapse(1234)
	app.save(path)
	app.restore(path)
	app.go(app.progress)
	_check(app.room=="library" and app.warning.visible and app.jobs.note().remaining_ms==28_766,"map and saved draft preserve warning")
	_click(1454,807)
	_check(app.room=="reading" and app.warning.visible and app.jobs.warning_count==3,"returning to reader never double counts a warning")
	await _shot("timeout-reading")
	app.settings.motion=false
	_elapse(10)
	var steady: float=app.warning.glow
	_elapse(900)
	_check(app.warning.visible and app.warning.glow==steady,"static warning with reduced motion")
	app.settings.motion=true
	_key(KEY_R)
	_click(1015,701)
	_check(app.page.mode=="result" and app.jobs.note().remaining_ms==TURN_MS and not app.warning.visible,"reading follow-up renews the timer")
	_key(KEY_ENTER)
	_key(KEY_R)
	_elapse(TURN_MS-5000)
	await _shot("timeout-review")
	_elapse(5000)
	_check(app.room=="timeout" and app.jobs.timed_out==[0,3],"reader expires during review without input")
	await _shot("timeout-reading-prompt")
	_key(KEY_ESCAPE)
	_check(app.room=="core" and app.page.missions.pending.size()==2,"Escape returns from timeout to remaining missions")
	_key(KEY_UP)
	_key(KEY_ENTER)
	_check(app.jobs.current().id=="Q-006","open recommendation before partial timeout")
	_correct_draft(app.jobs)
	app.jobs.note().picks[1]=1
	_key(KEY_LEFT)
	_key(KEY_R)
	_click(1015,701)
	_check(app.page.result.score==85 and app.jobs.reward_tenths()==0,"85 points stays pending until closure")
	_key(KEY_ENTER)
	_elapse(TURN_MS)
	_check(app.room=="timeout" and app.jobs.reward_tenths()==7,"expired follow-up retains 0.7 P")
	await _shot("budget-partial")
	_key(KEY_ENTER)
	for task in app.jobs.pending():
		app.jobs.begin(task)
		app.jobs.advance_response(TURN_MS)
	app.save(path)
	app.restore(path)
	app.go(app.progress)
	_key(KEY_Q)
	app.page.missions._process(.4)
	_check(app.jobs.patron_totals()=={"resolved":1,"departed":1,"timed_out":4} and app.jobs.warning_count==6,"persist all outcomes and warnings")
	await _shot("timeout-summary","pilot-complete")
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)

func _rotation_ui(path: String) -> void:
	app.tutorial_order=false
	app.go("title")
	_click(225,467)
	_click(445,519)
	_check(app.room=="boot" and app.jobs.rotating(),"production start creates an inventory")
	var first: Array=app.jobs.tasks.duplicate(true)
	var shelves: Dictionary=app.jobs.collection.shelves.duplicate(true)
	app.save(path)
	app.restore(path)
	app.go(app.progress)
	_check(app.jobs.tasks==first and app.jobs.collection.shelves==shelves,"boot checkpoint keeps entire run")
	app.go("title")
	_click(225,467)
	_click(445,519)
	_check(app.jobs.tasks!=first and app.jobs.collection.shelves!=shelves,"confirmed new game rerolls both")
	_key(KEY_SPACE)
	_until_input()
	_key(KEY_1)
	_until_input()
	_key(KEY_RIGHT)
	_key(KEY_Q)
	_key(KEY_ENTER)
	_check(app.room==("reading" if app.jobs.is_reading() else "library"),"randomized opening routes correctly")
	# Draw one repeatable instance of each opening type for UI checks.
	var openings := {}
	for number in 100:
		var run := Jobs.new()
		run.new_run(Jobs.new(),7654321+number)
		var kind: int=run.current().get("kind",1)
		if not openings.has(kind): openings[kind]=run
		if openings.size()==4: break
	_check(openings.size()==4,"four opening scenarios")
	app.jobs=openings[1]
	app.go("core")
	_key(KEY_ENTER)
	_key(KEY_ENTER)
	_key(KEY_ENTER)
	_key(KEY_1)
	_key(KEY_1)
	var guide = app.page.missions.briefing
	_check(guide.stacks.visible and guide.stacks.results.size()==12,"untimed preview lists full shelf")
	_key(KEY_RIGHT)
	_key(KEY_1)
	_check(guide.stacks.inspected!="" and app.jobs.notes.is_empty(),"preview inspects a book without evidence")
	await _shot("rotation-preview")
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)
	_key(KEY_Q)
	_key(KEY_ENTER)
	_check(app.room=="library","lookup from Q")
	_click(284,263)
	await _shot("rotation-room")
	_click(1274,501)
	var browser = app.page.stacks
	_check(browser.visible and browser.results.size()==12,"room opens shelf browser")
	var ids: Array=browser._visible_ids()
	_click(1235,205)
	_check(browser.state.page==1 and browser._visible_ids()[0] not in ids,"second page")
	_click(341,205)
	_check(browser.results.size()==36,"room inventory")
	_click(890,769)
	_elapse(12500)
	await _shot("rotation-stacks")
	var state: Dictionary=app.jobs.note().duplicate(true)
	app.save(path)
	app.restore(path)
	app.go(app.progress)
	browser=app.page.stacks
	_check(browser.visible and browser.state.page==1 and app.jobs.note()==state,"resume open browser and deadline")
	_key(KEY_2)
	var id: String=app.jobs.note().shelf
	_check(id==browser.results[7] and not browser.visible,"choose specific edition")
	_click(1470,516)
	_click(1092,280)
	_check(browser.visible and browser.state.page==1,"book returns to exact page")
	_key(KEY_ESCAPE)
	_click(909,44)
	var target: String=app.jobs.current().target
	var b: Dictionary=app.jobs.collection.book(target)
	browser.entry.text=b.title
	browser.entry.text_changed.emit(b.title)
	_check(target in browser.results and target in app.jobs.collection.search(b.author) and target in app.jobs.collection.search(b.topic),"integrated title author topic search")
	await _shot("rotation-search")
	var box: Rect2=browser._card(browser.results.find(target))
	_click(int(box.get_center().x),int(box.get_center().y))
	_check(app.jobs.note().shelf==target,"select search match")
	await _shot("rotation-detail")
	if app.jobs.note().place!=target: _click(1470,516)
	_click(1470,636)
	_click(1454,807)
	_click(920,651)
	_check(app.page.reply.result.score==100 and not app.jobs.pending().is_empty(),"new inquiry after solving lookup")
	var available: Array=app.jobs.pending()
	app.save(path)
	app.restore(path)
	app.go(app.progress)
	_check(app.room=="core" and app.jobs.pending()==available and app.jobs.balance_tenths()>0,"save after automatic arrivals")
	for kind in [2,3,4]:
		app.jobs=openings[kind]
		app.go("core")
		_key(KEY_Q)
		await _shot("rotation-queue-"+str(kind))
		_key(KEY_ENTER)
		var task: Dictionary=app.jobs.current()
		_check(app.room=="reading" and app.page.book_rows.size()==4,"four reader entries")
		if kind==2: _key(KEY_D)
		await _shot("rotation-reading-"+str(kind))
		_key(KEY_1)
		_key(KEY_1)
		_key(KEY_R)
		_click(705,703)
		_key(KEY_ENTER)
		_check(app.page.data.revised,"consult on randomized question")
		var solution := preload("res://rotation_checks.gd").answer(task)
		for i in 2:
			_key(KEY_LEFT if i==0 else KEY_RIGHT)
			for j in task.pages.size():
				if app.page.data.page==solution[i]: break
				_key(KEY_DOWN)
			if kind==4: _key(KEY_D)
			_choose(0)
		var draft: Dictionary=app.page.data.duplicate(true)
		app.save(path)
		app.restore(path)
		app.go(app.progress)
		_check(app.page.data==draft and app.page.task==task,"restored full answer and sources")
		_click(877,261)
		_check(app.room=="library" and app.page.data.shelf==Texts.shelf(draft.page),"reader links to selected edition")
		_click(1209,496)
		_check(app.room=="reading" and app.page.data.page==draft.page,"edition links back to same passage")
		_key(KEY_R)
		await _shot("rotation-review-"+str(kind))
		_click(1014,706)
		_check(app.page.result.score==100,"new mission solved through UI")
	if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func run(controller) -> void:
	app=controller
	app.tutorial_order=true
	# Keep screenshots and save comparisons deterministic. Production uses
	# the monotonic system clock, and input and process use the same samples.
	app.ticks=func() -> int: return simulated_ms
	preload("res://rotation_checks.gd").verify(_check)
	_test_patience()
	_test_timeout_policy()
	_test_parameter_budget()
	var args := OS.get_cmdline_user_args()
	var i := args.find("--gallery")
	if i>=0 and i+1<args.size() and DisplayServer.get_name()!="headless":
		gallery=args[i+1]
	await get_tree().process_frame
	_check(app.room=="title","title")
	await _shot("native-title")
	_click(266,537)
	_check(app.room=="title","locked continue")
	_click(218,608)
	_check(app.room=="archive" and not app.page.feed.visible,"prologue")
	await _shot("prologue")
	_key(KEY_ESCAPE)
	_click(270,677)
	_key(KEY_DOWN)
	_key(KEY_RIGHT)
	_check(app.settings.music==29,"settings")
	await _shot("settings")
	_key(KEY_ESCAPE)
	_click(220,470)
	_check(app.room=="boot","start")
	await _boot()
	_until_input()
	_check(app.page.options==["안녕하세요","안녕."],"first greeting")
	_key(KEY_RIGHT)
	_check(app.room=="talk" and app.answers=="","right arrow cannot skip a choice")
	await _shot("greeting")
	_click(520,791)
	_check(app.answers=="2" and app.page.entries[1]==[true,"안녕."],"player speech on right")
	_until_input()
	_check(app.page.options==["무슨 의미인지 잘 모르겠어","네 알겠습니다."],"second choice")
	_check(app.page.feed.bottom==0,"first sender stays visible")
	await _shot("console")
	_key(KEY_ESCAPE)
	_key(KEY_ENTER)
	_check(app.room=="talk" and app.answers=="2","continue")
	_until_input()
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	_until_input()
	_check(app.answers=="22" and app.page.entries[4][1]=="네 알겠습니다." and app.page.entries[5][1].contains("학습이 빠르네요."),"response C")
	app.page._process(.74)
	_check(app.page.next_time>.7,"next affordance animates")
	await _shot("welcome")
	_click(1120,756)
	_check(app.room=="talk","old wide button is gone")
	_point(Vector2(1326,766))
	_check(app.page.next_hot,"arrow hover")
	await _shot("arrow-hover")
	_click(1326,766)
	_check(app.room=="core","core")
	if app.room=="core":
		var dock = app.page.missions
		_check(is_equal_approx(app.page.CUBE_SIZE,399.) and is_equal_approx(dock.RADIUS,34.3),"cube and flag proportions")
		var old: float = app.page.model.rotation.y
		await _shot("core")
		app.page._process(2.4)
		_check(app.page.model.rotation.y>old+.4,"3D rotation")
		await _shot("rotated")
		_point(Vector2(1516,787))
		_check(dock.hot==dock.NONE,"outside mission flag")
		_point(Vector2(1508,787))
		_check(dock.hot==dock.Stage.BAR,"inside mission flag")
		_click(1476,787)
		dock._process(.09)
		_check(dock.panel==dock.Stage.BAR and dock.reveal>0 and dock.reveal<1,"mission bar opens from flag")
		dock._process(.3)
		_point(Vector2(988,738))
		_check(dock.BAR.end.x <= dock.FLAG.x+dock.RADIUS and dock.QUEUE_BUTTON.end.x < dock.INTRO_BUTTON.position.x,"Q, brief and flag order")
		await _shot("missions")
		_click(1308,787)
		dock._process(.3)
		_click(1210,561)
		_check(dock.panel==dock.Stage.INTRO,"brief stays open on body click")
		var guide = dock.briefing
		_check(guide.visible and guide.BOX.get_center()==guide.FRAME.get_center() and not guide.plan.visible,"centered library overview")
		await _shot("mission-intro")
		_key(KEY_Q)
		_click(1102,787)
		_check(dock.panel==dock.Stage.INTRO and app.room=="core","modal blocks underlying Q and queue button")
		_click(1280,762)
		_point(Vector2(1090,321))
		_check(guide.plan.visible and guide.plan.level==0,"preview starts on first floor")
		await _shot("brief-1f")
		_click(1205,550)
		_check(guide.plan.selected==2 and guide.shelf=="","desk has no stacks")
		await _shot("brief-desk")
		_click(1141,290)
		_check(guide.plan.selected==-1,"back to floor directory")
		_click(633,560)
		_point(Vector2(1090,321))
		_check(guide.plan.level==1,"preview lift up")
		await _shot("brief-2f")
		_click(314,250)
		_check(guide.plan.selected==0 and guide.plan.shelf=="A-11","preview shelf coordinates")
		await _shot("brief-shelf")
		_click(1215,625)
		_check(guide.plan.shelf=="A-13","directory selects corresponding stack")
		_click(1334,229)
		_point(Vector2(1090,321))
		_check(guide.plan.level==2 and guide.plan.selected==-1 and guide.shelf=="","floor button clears room preview")
		await _shot("brief-3f")
		_click(672,560)
		_check(guide.plan.level==1,"preview lift down")
		_click(717,132)
		_check(not guide.maps and not guide.plan.visible,"return to overview")
		_click(875,132)
		_check(guide.maps and guide.level==1,"map tab remembers floor")
		_click(1362,132)
		_check(dock.panel==dock.Stage.BAR and not guide.visible and app.jobs.notes.is_empty(),"X closes without starting a job")
		_click(1102,787)
		dock._process(.3)
		_check(dock.panel==dock.Stage.QUEUE and dock.pending.size()==1,"one pending library request")
		await _shot("mission-queue")
		_click(1478,356)
		_check(dock.panel==dock.Stage.BAR,"close detail only")
		_click(1476,787)
		_check(dock.panel==dock.Stage.CLOSED,"close using flag")
		_key(KEY_Q)
		_check(dock.panel==dock.Stage.QUEUE,"Q opens queue")
		_key(KEY_RIGHT)
		_key(KEY_ENTER)
		_check(dock.panel==dock.Stage.INTRO,"keyboard selects brief")
		_key(KEY_TAB)
		_key(KEY_UP)
		_check(guide.maps and guide.level==1,"keyboard selects map and floor")
		_key(KEY_1)
		_key(KEY_2)
		_check(guide.shelf=="A-12","same room and shelf shortcuts as active mission")
		_key(KEY_BACKSPACE)
		_check(guide.area==-1 and guide.shelf=="","keyboard clears preview selection")
		_key(KEY_ESCAPE)
		_check(dock.panel==dock.Stage.BAR,"back to bar")
		_key(KEY_ESCAPE)
		_check(dock.panel==dock.Stage.CLOSED and app.room=="core" and app.answers=="22","back to console preserves dialogue")
		_click(1476,787)
		_click(1375,787)
		_click(80,400)
		_check(dock.panel==dock.Stage.BAR and not guide.visible,"outside click closes modal only")
		_key(KEY_ESCAPE)
		_check(dock.panel==dock.Stage.CLOSED and dock.pending.size()==1,"outside click dismisses without completing")
		_click(1102,787)
		_check(dock.panel==dock.Stage.CLOSED,"hidden Q control cannot intercept a click")
	var scratch := "user://tiamat-test-%d.cfg" % OS.get_process_id()
	app.save(scratch)
	app.answers=""
	app.progress=""
	app.restore(scratch)
	_check(app.answers=="22" and app.progress=="core","file save and restore")
	if FileAccess.file_exists(scratch): DirAccess.remove_absolute(ProjectSettings.globalize_path(scratch))
	_key(KEY_ESCAPE)
	_click(219,608)
	_check(app.room=="archive" and app.page.entries.size()==7,"archive")
	await _shot("archive")
	_key(KEY_ESCAPE)
	_key(KEY_ENTER)
	_check(app.room=="core","core resume")
	_check(app.page.missions.pending[0].id=="Q-001","first request available on resume")
	await _exercise_library()
	_restart()
	_check(app.jobs.pending().size()==1 and app.jobs.done.is_empty() and app.jobs.departed.is_empty() and app.jobs.timed_out.is_empty() and app.jobs.notes.is_empty(),"confirmed restart clears requests")
	_check(app.jobs.warning_count==0 and app.jobs.sent_count==0 and app.jobs.timeout_seconds==120,"new game resets policy and time metrics")
	_check(app.jobs.awards_tenths.is_empty() and app.jobs.balance_tenths()==0,"new game clears parameter budget")
	_key(KEY_1)
	_until_input()
	_check(app.answers=="1" and app.page.entries[3]==[true,"저도 만나서 영광입니다!"] and app.page.options.is_empty(),"automatic reply")
	_check(app.page.entries[4][1].begins_with("당신의 임무는"),"response A")
	await _shot("formal")
	_key(KEY_ENTER)
	_check(app.room=="core","A finished")
	_restart()
	_key(KEY_2)
	_until_input()
	_key(KEY_1)
	_until_input()
	_check(app.answers=="21" and app.page.entries[5][1].contains("나중에"),"response B")
	app.settings.motion=false
	var phase: float = app.page.next_time
	app.page._process(.5)
	_check(app.page.next_time==phase,"reduced motion freezes next arrow")
	_key(KEY_RIGHT)
	_check(app.room=="core","B finished")
	_key(KEY_ENTER)
	_check(app.page.missions.reveal==1,"instant mission bar with motion disabled")
	_key(KEY_ENTER)
	_check(app.page.missions.lift==1 and app.page.missions.panel==app.page.missions.Stage.INTRO,"instant brief with motion disabled")
	_key(KEY_ENTER)
	_check(app.page.missions.briefing.plan.is_visible_in_tree() and app.page.missions.briefing.modulate.a==1,"instant map with motion disabled")
	_click(1260,760)
	_key(KEY_Q)
	_key(KEY_ENTER)
	_key(KEY_UP)
	_check(app.room=="library" and app.page.data.floor==1 and app.page.plan.modulate.a==1,"reduced motion floor change")
	await get_tree().process_frame
	await _rotation_ui(scratch)
	print("RESULT ",passed,"/",passed+failed," failed=",failed)
	get_tree().quit(1 if failed else 0)
