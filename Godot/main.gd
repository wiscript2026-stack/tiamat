extends Control

const Dialogue = preload("res://dialogue.gd")
const Title = preload("res://title.gd")
const Console = preload("res://console.gd")
const Core = preload("res://core.gd")
const Library = preload("res://library.gd")
const Reader = preload("res://reading.gd")
const ResponseWarning = preload("res://response_warning.gd")
const Timeout = preload("res://timeout.gd")
const Assignments = preload("res://assignments.gd")
const DeveloperPanel = preload("res://developer_panel.gd")
const SAVE := "user://tiamat.cfg"
const PRACTICE := false
const CHECKPOINT_MS := 5_000
var ticks: Callable = Time.get_ticks_msec
var last_tick_ms := 0
var checkpoint_ms := 0
var warning: ResponseWarning
var audio := preload("res://sound.gd").new()
var settings := {"music":24, "effects":55, "muted":false, "motion":true, "fullscreen":false}
var progress := ""
var answers := ""
var jobs := Assignments.new()
var room := ""
var page
var testing := false
var save_error := false
var preserve_save:=false
var save_notice:=Label.new()
var notice_layer:=CanvasLayer.new()
var tutorial_order := false
var developer: DeveloperPanel

func _ready() -> void:
	testing = OS.get_cmdline_user_args().has("--self-test")
	if DisplayServer.get_name() != "headless":
		get_window().min_size = Vector2i(896,504)
	notice_layer.layer=20
	add_child(notice_layer)
	notice_layer.add_child(save_notice)
	save_notice.position=Vector2(480,6)
	save_notice.add_theme_font_override("font",preload("res://art/Korean.ttf"))
	save_notice.add_theme_color_override("font_color",Color("ffbe94"))
	save_notice.add_theme_color_override("font_outline_color",Color("071530"))
	save_notice.add_theme_constant_override("outline_size",6)
	save_notice.hide()
	if not testing:
		restore(SAVE)
		set_fullscreen(settings.fullscreen)
	add_child(audio)
	audio.setup(testing)
	go("title")
	if testing:
		var checks = preload("res://verification.gd").new()
		add_child(checks)
		checks.run(self)

func restore(path: String) -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		if path==SAVE and FileAccess.file_exists(path):
			preserve_save=true
			_notice("저장 파일을 읽지 못했습니다. 원본을 보존합니다.")
		return
	for key in settings:
		var value = cfg.get_value("settings",key,settings[key])
		if typeof(value)==typeof(settings[key]): settings[key]=value
	for key in ["music","effects"]: settings[key] = clampi(settings[key],0,100)
	var where = cfg.get_value("save","stage","")
	var route = cfg.get_value("save","answers","")
	if where not in ["boot","talk","core","library","reading","staff"] or route not in ["","1","2","21","22"] or (where in ["core","library","reading","staff"] and not Dialogue.complete(route)):
		if path==SAVE and where!="":
			preserve_save=true
			_notice("진행 위치를 읽지 못했습니다. 원본을 보존합니다.")
		return
	jobs = Assignments.new()
	jobs.restore(cfg)
	if path==SAVE and jobs.solbit.damaged:
		preserve_save=true
		_notice("일부 기록을 복구하지 못했습니다. 원본을 보존합니다.")
	if where in ["core","library","reading","staff"]:
		if not jobs.notes.has(jobs.current().id) or (where=="reading" and not jobs.is_reading()) or (where=="staff")!=jobs.is_staff(): where="core"
	# Older checkpoints may still be in the non-interactive introduction.
	progress = "talk" if where=="boot" else where
	answers = route if where!="boot" else ""

func _notice(value: String) -> void:
	save_notice.text=value
	save_notice.visible=not value.is_empty()

func save(path := SAVE) -> void:
	if path==SAVE: checkpoint_ms=last_tick_ms+CHECKPOINT_MS
	if developer or (testing and path==SAVE): return
	var cfg := ConfigFile.new()
	for key in settings: cfg.set_value("settings",key,settings[key])
	cfg.set_value("save","stage",progress)
	cfg.set_value("save","answers",answers)
	jobs.store(cfg)
	var file:=ProjectSettings.globalize_path(path)
	var temp:=file+".new"
	save_error=not DirAccess.dir_exists_absolute(file.get_base_dir()) or cfg.save(temp)!=OK
	if not save_error and path==SAVE and preserve_save:
		save_error=DirAccess.copy_absolute(file,file+".backup-"+str(Time.get_unix_time_from_system()))!=OK
		preserve_save=save_error
	if not save_error: save_error=DirAccess.rename_absolute(temp,file)!=OK
	_notice("미저장    ·    F6 키로 저장 재시도" if save_error else "")

# Keep the live page and its turn clock. Leaving developer mode resumes
# autosaves with the current run, including any progress made while testing.
func toggle_developer() -> void:
	if not developer:
		developer=DeveloperPanel.new()
		add_child(developer)
		developer.start(self)
		developer.refresh()
	else:
		remove_child(developer)
		developer.queue_free()
		developer=null
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)
		save()
	page.queue_redraw()

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST and (room in ["library","reading","staff"] or jobs.exhausted()):
		_sync_response()
		save()

func _process(_delta: float) -> void:
	_sync_response()

func active_turn() -> bool:
	return room in ["library","reading","staff"] and progress==room and not jobs.is_closed(jobs.active)

# Use a monotonic clock. Check input too so a send arriving after the deadline
# cannot beat the next frame. Entering the console suspends the active note.
func _sync_response() -> bool:
	if not active_turn(): return false
	var now: int = ticks.call()
	var ms := now-last_tick_ms
	last_tick_ms=now
	if _advance_response(ms): return true
	if now>=checkpoint_ms: save()
	return false

func _advance_response(ms: int) -> bool:
	var before: int = jobs.note().remaining_ms
	if jobs.advance_response(ms):
		go("timeout")
		return true
	var left: int = jobs.note().remaining_ms
	warning.display(left)
	if before>ResponseWarning.URGENT_MS and left<=ResponseWarning.URGENT_MS:
		audio.play("warning")
	return false

func set_test_time(ms: int) -> void:
	if not developer or not active_turn(): return
	var data := jobs.note()
	var target := clampi(ms,0,data.budget_ms)
	# Rewinding does not rearm the per-turn warning counter. Moving forward,
	# including a jump to zero, always runs the real deadline and settlement.
	if target>data.remaining_ms: data.remaining_ms=target
	_advance_response(data.remaining_ms-target)

func review_test_answer(draft: Dictionary) -> void:
	if not developer or not active_turn() or draft.is_empty(): return
	jobs.note().merge(draft,true)
	if jobs.is_reading() and room=="library": go("reading")
	page.review_draft()

func send_reply() -> Dictionary:
	var result := jobs.submit()
	warning.hide()
	if result.ended:
		progress="core"
	if developer: developer.refresh(false)
	return result

func set_fullscreen(enabled: bool) -> void:
	settings.fullscreen = enabled
	if DisplayServer.get_name() != "headless":
		get_window().mode = Window.MODE_FULLSCREEN if enabled else Window.MODE_WINDOWED

func adjust(key: String, by := 0) -> void:
	if key=="fullscreen": set_fullscreen(not settings.fullscreen)
	elif key in ["muted","motion"]: settings[key] = not settings[key]
	else: settings[key] = clampi(settings[key]+by,0,100)
	audio.update(settings,room)
	audio.play("move")
	save()

func start_new() -> void:
	var prior := jobs
	jobs=Assignments.new()
	if not tutorial_order:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		jobs.new_run(prior,rng.seed)
		jobs.solbit.campaign=true
	answers=""
	go("talk")

func return_to_queue() -> void:
	go("core")
	if room=="core" and not jobs.exhausted(): page.missions.show_queue()

func advance_shift() -> void:
	if room=="transfer":
		if jobs.solbit.connect_site(): go("core")
		return
	if room!="core" or page.research.opened or not jobs.solbit.night(jobs): return
	if jobs.solbit.closed_days(jobs)>=10:
		if jobs.solbit.advance(jobs): go("core")
	elif jobs.next_day():
		return_to_queue()
		if room=="core": audio.play("receive")

func open_research(key := "") -> void:
	jobs.solbit.resume_tab=false
	go("core")
	if room=="core": page.research.open_tree(key)

func go(next: String) -> void:
	var resume_research := false
	# The same boundary is used for a new day, the final receipt and Continue.
	# Returning to the queue between requests must never interrupt the shift.
	if next=="core" and jobs.solbit.phase in ["invoice_pending","next_open","connected"]: next="transfer"
	if next=="core" and jobs.solbit.phase in ["night","daily"] and not jobs.lab.events.pending.is_empty():
		if jobs.exhausted() or (jobs.closed_count()==0 and jobs.notes.is_empty()):
			next="event"
	if next=="core":
		jobs.solbit.Story.at_night(jobs)
		if jobs.solbit.phase in ["period","story"]: next=jobs.solbit.phase
		elif jobs.solbit.resume_tab and jobs.solbit.night(jobs):
			# The previous version could save an unpurchased automation tab.
			if jobs.solbit.tab in jobs.solbit.paid_auto:
				next="automation"
			else:
				jobs.solbit.resume_tab=false
				resume_research=true
	if next=="automation": jobs.solbit.resume_tab=true
	if next=="transfer": jobs.solbit.resume_tab=false
	var switching_views := developer and active_turn() and room!=next and next in ["library","reading"]
	if is_instance_valid(page):
		remove_child(page)
		page.queue_free()
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	room = next
	match room:
		"title": page = Title.new()
		"talk","archive","event": page = Console.new()
		"core": page = Core.new()
		"transfer": page = preload("res://transfer.gd").new()
		"story": page = preload("res://story_screen.gd").new()
		"period": page = preload("res://period_screen.gd").new()
		"automation": page = preload("res://automation.gd").new()
		"library": page = Library.new()
		"reading": page = Reader.new()
		"staff": page = preload("res://staff_terminal.gd").new()
		"timeout": page = Timeout.new()
	if room in ["library","reading","staff"]: last_tick_ms=ticks.call()
	if room in ["talk","core","library","reading","staff","timeout","event","period","story","automation","transfer"]:
		progress = "core" if room in ["timeout","event","period","story","automation","transfer"] else room
		save()
	audio.update(settings,room)
	add_child(page)
	page.start(self)
	if resume_research: page.research.open_tree(jobs.solbit.tab if jobs.solbit.tab!="" else "auto_lookup")
	if room in ["talk","event","core","library","reading","staff"]: audio.play("open")
	if settings.motion and not testing:
		page.modulate.a = 0
		page.create_tween().tween_property(page,"modulate:a",1.0,.68 if room in ["talk","core"] else .26)
	if room in ["library","reading","staff"]:
		warning=ResponseWarning.new()
		page.add_child(warning)
		warning.start(self)
		if _sync_response(): return
	if developer:
		move_child(developer,-1)
		developer.refresh(not switching_views)

func _input(e: InputEvent) -> void:
	if not is_instance_valid(page): return
	if _sync_response(): return
	if e is InputEventKey and e.pressed and e.keycode==KEY_F6 and save_error:
		save()
		return
	if e is InputEventKey and e.pressed and e.keycode==KEY_F8:
		if not e.echo: toggle_developer()
		get_viewport().set_input_as_handled()
		return
	if developer and developer.consume(e):
		get_viewport().set_input_as_handled()
		return
	if e is InputEventKey and e.pressed:
		var focus := get_viewport().gui_get_focus_owner()
		if (focus is LineEdit or focus is TextEdit) and e.keycode!=KEY_ESCAPE:
			return
		if e.echo and e.keycode not in [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]: return
		match e.keycode:
			KEY_F,KEY_F11:
				adjust("fullscreen")
				return
			KEY_M:
				adjust("muted")
				return
			KEY_ESCAPE:
				if room in ["library","reading","staff","timeout"]:
					page.back()
					return
				if room in ["core","automation","period","story","transfer"] and page.back(): return
				if room != "title":
					go("title")
					return
	page.handle(e)
