extends Control

const Dialogue = preload("res://dialogue.gd")
const Title = preload("res://title.gd")
const Terminal = preload("res://terminal.gd")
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
var tutorial_order := false
var developer: DeveloperPanel

func _ready() -> void:
	testing = OS.get_cmdline_user_args().has("--self-test")
	if DisplayServer.get_name() != "headless":
		get_window().min_size = Vector2i(896,504)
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
	if cfg.load(path) != OK: return
	for key in settings:
		var value = cfg.get_value("settings",key)
		if typeof(value)==typeof(settings[key]): settings[key]=value
	for key in ["music","effects"]: settings[key] = clampi(settings[key],0,100)
	var where = cfg.get_value("save","stage","")
	var route = cfg.get_value("save","answers","")
	if where not in ["boot","talk","core","library","reading","staff"] or route not in ["","1","2","21","22"]: return
	if where in ["core","library","reading","staff"] and not Dialogue.complete(route): return
	jobs = Assignments.new()
	jobs.restore(cfg)
	if where in ["core","library","reading","staff"]:
		if not jobs.notes.has(jobs.current().id) or (where=="reading" and not jobs.is_reading()) or (where=="staff")!=jobs.is_staff(): where="core"
	progress = where
	answers = route if where!="boot" else ""

func save(path := SAVE) -> void:
	if path==SAVE: checkpoint_ms=last_tick_ms+CHECKPOINT_MS
	if developer or (testing and path==SAVE): return
	var cfg := ConfigFile.new()
	for key in settings: cfg.set_value("settings",key,settings[key])
	cfg.set_value("save","stage",progress)
	cfg.set_value("save","answers",answers)
	jobs.store(cfg)
	save_error = cfg.save(path) != OK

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
	answers=""
	go("boot")

func return_to_queue() -> void:
	go("core")
	if room=="core" and not jobs.exhausted(): page.missions.show_queue()

func go(next: String) -> void:
	# The same boundary is used for a new day, the final receipt and Continue.
	# Returning to the queue between requests must never interrupt the shift.
	if next=="core" and not jobs.lab.events.pending.is_empty():
		if jobs.exhausted() or (jobs.closed_count()==0 and jobs.notes.is_empty()):
			next="event"
	var switching_views := developer and active_turn() and room!=next and next in ["library","reading"]
	if is_instance_valid(page):
		remove_child(page)
		page.queue_free()
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	room = next
	match room:
		"title": page = Title.new()
		"boot": page = Terminal.new()
		"talk","archive","event": page = Console.new()
		"core": page = Core.new()
		"library": page = Library.new()
		"reading": page = Reader.new()
		"staff": page = preload("res://staff_terminal.gd").new()
		"timeout": page = Timeout.new()
	if room in ["library","reading","staff"]: last_tick_ms=ticks.call()
	if room in ["boot","talk","core","library","reading","staff","timeout","event"]:
		progress = "core" if room in ["timeout","event"] else room
		save()
	audio.update(settings,room)
	add_child(page)
	page.start(self)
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
				if room=="core" and page.back(): return
				if room != "title":
					go("title")
					return
	page.handle(e)
