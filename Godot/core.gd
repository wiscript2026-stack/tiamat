extends "res://view.gd"

const GLASS := preload("res://glass.gdshader")
const SPARKS := preload("res://sparks.gdshader")
const CENTER := Vector2(800,426)
const MODEL_SCALE := .50
const STAGE := CENTER+Vector2(0,299.0*MODEL_SCALE)
const CUBE_SIZE := 798.0*MODEL_SCALE
const BUDGET_BOX := Rect2(1266,47,244,46)
const BUDGET_VALUE := Rect2(1415,52,78,36)
const MODEL_NAME := Rect2(64,39,172,58)
const REQUEST := Rect2(71,106,424,76)
const AMBER := Color("ffd395")
var request_shown := false
var contact_hot := ""
var field := SubViewport.new()
var model := Node3D.new()
var sky: ShaderMaterial
var stars := ShaderMaterial.new()
var missions := preload("res://missions.gd").new()
var daily := preload("res://daily_console.gd").new()
var research := preload("res://research_panel.gd").new()

func start(controller) -> void:
	super.start(controller)
	sky = background(false)
	sky.set_shader_parameter("platform_y",STAGE.y/FRAME.size.y)
	sky.set_shader_parameter("model_scale",MODEL_SCALE)
	field.size = Vector2i(768,768)
	field.transparent_bg = true
	field.own_world_3d = true
	field.msaa_3d = Viewport.MSAA_4X
	field.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(field)
	var camera := Camera3D.new()
	field.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 4.85
	camera.position = Vector3(0,4.2,9.3)
	camera.look_at(Vector3.ZERO)
	field.add_child(model)
	# Far glass, live network and near glass draw in that order.
	var shell := BoxMesh.new()
	shell.size = Vector3.ONE*2.0
	for back in [true,false]:
		var glass := ShaderMaterial.new()
		glass.shader = GLASS
		glass.set_shader_parameter("back", back)
		glass.render_priority = -2 if back else 2
		_mesh(shell,glass)
	_network()
	_animate()
	add_child(missions)
	missions.start(controller)
	missions.visible=not game.jobs.exhausted()
	add_child(daily)
	daily.start(controller)
	add_child(research)
	research.start(controller)

func _mesh(mesh: Mesh, mat: Material) -> void:
	var obj := MeshInstance3D.new()
	obj.mesh = mesh
	obj.material_override = mat
	obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(obj)

func _spark(surface: SurfaceTool, p: Vector3, color: Color, diameter: float) -> void:
	surface.set_color(Color(color,diameter))
	for corner in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ONE,Vector2.DOWN,Vector2.ZERO]:
		surface.set_uv(corner)
		surface.add_vertex(p)

func _network() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9142020
	var specks := SurfaceTool.new()
	var threads := SurfaceTool.new()
	specks.begin(Mesh.PRIMITIVE_TRIANGLES)
	threads.begin(Mesh.PRIMITIVE_LINES)
	var points := PackedVector3Array([Vector3.ZERO])
	# Active neurons grow more concentrated toward the luminous center.
	for i in 243:
		var p := Vector3(rng.randf_range(-.93,.93),rng.randf_range(-.93,.93),rng.randf_range(-.93,.93))
		if i<80: p *= rng.randf_range(.20,.69)
		points.append(p)
	for i in points.size():
		var a := points[i]
		var warmth := clampf(1.0 - a.length()*2.15,0.,1.)
		var hue := Color("4ae4ff").lerp(Color("ffae43"),smoothstep(.05,.45,warmth))
		_spark(specks,a,hue,rng.randf_range(.056,.195))
		# Join each neuron to its three nearest neighbours. Use one
		# vertex buffer for all the fibres, including those at the back.
		var neighbours := PackedInt32Array()
		for k in 3:
			var closest := 100.0
			var peer := -1
			for j in points.size():
				if j==i or j in neighbours: continue
				var distance := a.distance_squared_to(points[j])
				if distance<closest:
					closest=distance
					peer=j
			neighbours.append(peer)
			threads.set_color(Color(hue,.28-k*.046))
			threads.add_vertex(a)
			threads.set_color(Color(hue,.13))
			threads.add_vertex(points[peer])
	for i in 1400:
		var p := Vector3(rng.randf_range(-1.,1.),rng.randf_range(-1.,1.),rng.randf_range(-1.,1.))
		_spark(specks,p,Color("519bff"),rng.randf_range(.014,.048))
	for j in 150:
		var p := Vector3(rng.randfn(),rng.randfn(),rng.randfn())*.115
		_spark(specks,p,Color("ff9c37"),rng.randf_range(.016,.075))
	_spark(specks,Vector3.ZERO,Color("ff8b20"),1.)
	var fibre := StandardMaterial3D.new()
	fibre.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	fibre.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	fibre.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	fibre.vertex_color_use_as_albedo=true
	fibre.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
	fibre.render_priority=-1
	_mesh(threads.commit(),fibre)
	stars.shader = SPARKS
	stars.render_priority=1
	_mesh(specks.commit(),stars)

func handle(e: InputEvent) -> void:
	if daily.reviewing:
		daily.handle(e)
		return
	if missions.panel!=missions.Stage.INTRO:
		if not research.opened and _contact_input(e): return
		if research.input_event(e): return
	if game.jobs.exhausted(): daily.handle(e)
	else: missions.handle(e)

func _contact_input(e: InputEvent) -> bool:
	if game.jobs.lab.events.pending.is_empty(): return false
	if e is InputEventKey and e.pressed:
		if e.keycode==KEY_E or (request_shown and e.keycode in [KEY_ENTER,KEY_KP_ENTER]):
			if request_shown: game.go("event")
			else:
				request_shown=true
				game.audio.play("receive")
			return true
		request_shown=false
	if not (e is InputEventMouseMotion or e is InputEventMouseButton): return false
	contact_hot="name" if MODEL_NAME.has_point(e.position) else "toast" if request_shown and REQUEST.has_point(e.position) else ""
	if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
		match contact_hot:
			"toast":
				game.go("event")
				return true
			"name":
				request_shown=not request_shown
				game.audio.play("receive" if request_shown else "move")
			_: request_shown=false
	if contact_hot=="": return false
	hover(true)
	return true

func back() -> bool:
	if request_shown:
		request_shown=false
		contact_hot=""
		hover(false)
		return true
	return daily.back() or research.back() or missions.back()

func _process(delta: float) -> void:
	daily.visible=missions.panel!=missions.Stage.INTRO
	research.visible=daily.visible and not daily.reviewing
	if game.settings.motion: elapsed += delta
	_animate()
	queue_redraw()

func _animate() -> void:
	model.rotation.y = .70 + elapsed*.235
	model.position.y = .06*sin(elapsed*1.1)
	stars.set_shader_parameter("t",elapsed)
	sky.set_shader_parameter("t",elapsed)

func _draw() -> void:
	mark(Vector2(86,70),.66,MINT)
	label("TM-0000",118,70,22,AMBER if contact_hot=="name" else WHITE,mono)
	if not game.jobs.lab.events.pending.is_empty(): _draw_contact()
	strip(BUDGET_BOX,Color("0a213ed9"),12,Color("76cfda66"))
	budget_icon(Vector2(1292,70),MINT)
	label("파라미터 예산",1313,70,BODY,PALE)
	label("%.1f P" % (game.jobs.balance_tenths()/10.0),BUDGET_VALUE.position.x,70,19,MINT,mono,HORIZONTAL_ALIGNMENT_RIGHT,BUDGET_VALUE.size.x)
	draw_set_transform(STAGE,0,Vector2.ONE*MODEL_SCALE)
	_platform()
	draw_set_transform(Vector2.ZERO)
	var area := Vector2.ONE*CUBE_SIZE
	draw_texture_rect(field.get_texture(),Rect2(CENTER-area*.5,area),false)

func _draw_contact() -> void:
	var p := Vector2(215,53)
	draw_circle(p,15+sin(elapsed*3)*1.5,Color(AMBER,.15),true,-1,true)
	draw_circle(p,11,AMBER,true,-1,true)
	label("!",p.x-11,p.y-1,17,Color("182847"),bold,HORIZONTAL_ALIGNMENT_CENTER,22)
	if not request_shown: return
	strip(REQUEST,Color("0c233ff7"),12,AMBER if contact_hot=="toast" else Color("647084"))
	strip(Rect2(72,125,3,38),AMBER,1)
	label("TIAMAT   /   tm_god",94,128,15,AMBER,mono)
	label("엔지니어로부터 대화 요청이 들어왔습니다",94,155,17,WHITE,bold)
	arrow(Vector2(468,144),AMBER)

func _platform() -> void:
	var p := Vector2.ZERO
	for i in 4:
		var r: float = [165.,222.,232.,306.][i]
		var c := Color("66d7ff",.28 if i==1 else .13)
		_ellipse(p,r,0,TAU,c)
		if i!=2:
			var a := elapsed*(.38 if i==1 else -.2)+i*1.5
			_ellipse(p,r,a,a+.68,Color("83faff",.75))
			_ellipse(p,r,a+PI,a+3.6,Color("53c5ff",.50))
	for i in 96:
		var a := TAU*i/96
		var dir := Vector2(cos(a),.15*sin(a))
		draw_line(p+dir*248,p+dir*(261 if i%8==0 else 253),Color("90dfff6a"),1.4,true)

func _ellipse(p: Vector2, r: float, start_angle: float, end_angle: float, color: Color) -> void:
	var path := PackedVector2Array()
	var n := ceili((end_angle-start_angle)*30)
	for i in n+1:
		var a := lerpf(start_angle,end_angle,float(i)/n)
		path.append(p+Vector2(cos(a),sin(a)*.15)*r)
	draw_polyline(path,color,1.3,true)
