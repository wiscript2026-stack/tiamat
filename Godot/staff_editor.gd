extends TextEdit

const SQL := preload("res://staff_sql.gd")
const Staff := preload("res://staff_cases.gd")
signal execute
signal changed
signal suggestion_changed
var task: Dictionary
var draft: Dictionary
var suggestion := ""
var prefix := ""
var options := []

func setup(t: Dictionary,d: Dictionary,face: Font) -> void:
	task=t
	draft=d
	position=Vector2(314,278)
	size=Vector2(765,108)
	wrap_mode=TextEdit.LINE_WRAPPING_BOUNDARY
	placeholder_text="SELECT * FROM "+d.table
	add_theme_font_override("font",face)
	add_theme_font_size_override("font_size",17)
	add_theme_color_override("font_color",Color("e5f4ff"))
	add_theme_color_override("caret_color",Color("80fadb"))
	add_theme_color_override("selection_color",Color("365880"))
	var box := StyleBoxFlat.new()
	box.bg_color=Color("051528")
	box.set_corner_radius_all(8)
	box.set_content_margin_all(10)
	box.set_border_width_all(1)
	box.border_color=Color("375576")
	add_theme_stylebox_override("normal",box)
	var focus_box := box.duplicate()
	focus_box.bg_color=Color.TRANSPARENT
	focus_box.border_color=Color("60bfbf")
	add_theme_stylebox_override("focus",focus_box)
	var colors := CodeHighlighter.new()
	for skill in SQL.FEATURES:
		if skill not in d.skills: continue
		for word in SQL.FEATURES[skill].split(" "):
			options.append(word.to_upper())
			for s in [word,word.to_upper()]: colors.add_keyword_color(s,Color("83edd5"))
	colors.add_color_region("'","'",Color("ffd294"))
	colors.number_color=Color("ffd294")
	colors.member_variable_color=Color("c3dbff")
	colors.function_color=Color("83edd5")
	colors.symbol_color=Color("96bfdc")
	syntax_highlighter=colors
	text=d.query
	text_changed.connect(_update)
	caret_changed.connect(_suggest)
	_end()

func _end() -> void:
	set_caret_line(get_line_count()-1)
	set_caret_column(get_line(get_caret_line()).length())
	_suggest()

func _update() -> void:
	# TextEdit may emit text_changed at frame end after a programmatic
	# replacement. Do not discard a result just run against the same text.
	if draft.query==text: return
	draft.query=text.left(Staff.MAX_QUERY)
	_suggest()
	changed.emit()

func _suggest() -> void:
	if "complete" not in draft.skills: return
	suggestion=""
	var before := get_line(get_caret_line()).left(get_caret_column())
	var match_word := RegEx.create_from_string("[a-zA-Z_][a-zA-Z0-9_]*$").search(before)
	if match_word:
		prefix=match_word.get_string()
		var possible: Array=task.list.duplicate()
		var rest := before.left(-prefix.length()).strip_edges().to_lower()
		if not (rest.ends_with("from") or rest.ends_with("join")):
			possible=options.duplicate()
			possible.append_array(task.ledgers[draft.table].cols)
			for key in task.list: possible.append_array(task.ledgers[key].cols)
			possible.append_array(task.list)
		for word in possible:
			if word.length()>prefix.length() and word.to_lower().begins_with(prefix.to_lower()):
				suggestion=word
				break
	suggestion_changed.emit()

func complete() -> void:
	if suggestion.is_empty(): return
	select(get_caret_line(),get_caret_column()-prefix.length(),get_caret_line(),get_caret_column())
	put(suggestion+" ")

func put(value: String) -> void:
	grab_focus()
	insert_text_at_caret(value)
	_update()

func replace_query(value: String) -> void:
	text=value
	_end()
	_update()

func _gui_input(e: InputEvent) -> void:
	if not e is InputEventKey or not e.pressed: return
	if e.keycode==KEY_TAB and "complete" in draft.skills:
		accept_event()
		if not has_ime_text(): complete()
	elif e.keycode in [KEY_ENTER,KEY_KP_ENTER] and e.ctrl_pressed:
		accept_event()
		if has_ime_text(): apply_ime()
		elif not e.echo: execute.emit()
