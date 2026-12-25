extends "res://view.gd"

const GLASS := preload("res://glass.gdshader")
const SPARKS := preload("res://sparks.gdshader")
const CENTER := Vector2(800,426)
const MODEL_SCALE := .50
const STAGE := CENTER+Vector2(0,299.0*MODEL_SCALE)
const CUBE_SIZE := 798.0*MODEL_SCALE
const BUDGET_BOX := Rect2(1266,47,244,46)
const BUDGET_VALUE := Rect2(1415,52,78,36)
const MODEL_NAME := Rect2(60,44,321,52)
var contact_hot := false
var conversations := preload("res://conversation_history.gd").new()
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
	add_child(conversations)
	conversations.start(controller)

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
	if conversations.visible:
		conversations.handle(e)
		return
	if missions.panel!=missions.Stage.INTRO:
		if not research.opened and _contact_input(e): return
		if research.input_event(e): return
	if game.jobs.exhausted(): daily.handle(e)
	else: missions.handle(e)

func _contact_input(e: InputEvent) -> bool:
	if e is InputEventMouse:
		contact_hot=MODEL_NAME.has_point(e.position)
		if not contact_hot: return false
		hover(true)
		if not e is InputEventMouseButton or not e.pressed or e.button_index!=MOUSE_BUTTON_LEFT: return true
	elif not (e is InputEventKey and e.pressed and e.keycode==KEY_E):
		return false
	contact_hot=false
	conversations.open()
	return true

func back() -> bool:
	if conversations.visible:
		conversations.close()
		return true
	return research.back() or missions.back()

func _process(delta: float) -> void:
	research.visible=missions.panel!=missions.Stage.INTRO
	daily.visible=research.visible and not research.opened
	if research.opened:
		field.render_target_update_mode=SubViewport.UPDATE_DISABLED
		return
	field.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	if game.settings.motion: elapsed += delta
	_animate()
	queue_redraw()

func _animate() -> void:
	model.rotation.y = .70 + elapsed*.235
	model.position.y = .06*sin(elapsed*1.1)
	stars.set_shader_parameter("t",elapsed)
	sky.set_shader_parameter("t",elapsed)

func _draw() -> void:
	if contact_hot: strip(MODEL_NAME,Color("0c233fee"),12,Color("529fba"))
	mark(Vector2(86,70),.66,MINT)
	label("TM-0978",118,70,22,MINT if contact_hot else WHITE,mono)
	draw_line(Vector2(222,58),Vector2(222,82),Color("405b77"))
	keycap("E","대화 내역",240,70,MINT if contact_hot else Color("a4c4e0"))
	strip(BUDGET_BOX,Color("0a213ed9"),12,Color("76cfda66"))
	budget_icon(Vector2(1292,70),MINT)
	label("파라미터 예산",1313,70,BODY,PALE)
	label("%.2f P" % (game.jobs.balance_hundredths()/100.0),BUDGET_VALUE.position.x,70,19,MINT,mono,HORIZONTAL_ALIGNMENT_RIGHT,BUDGET_VALUE.size.x)
	draw_set_transform(STAGE,0,Vector2.ONE*MODEL_SCALE)
	_platform()
	draw_set_transform(Vector2.ZERO)
	var area := Vector2.ONE*CUBE_SIZE
	draw_texture_rect(field.get_texture(),Rect2(CENTER-area*.5,area),false)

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
