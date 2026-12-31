extends Node3D

const ASSETS = preload("res://desert_assets.glb")
const OLIVE = Color("#a9bb82")
const TEXT = Color("#d8ddce")
var camera: Camera3D
var prototype: Node3D
var tanks: Array[Node3D] = []
var selected: Array[Node3D] = []
var rings: Dictionary = {}
var targets: Dictionary = {}
var destination: MeshInstance3D
var status: Label
var money_label: Label
var train_button: Button
var select_button: Button
var credits := 2400
var focus := Vector3(-9, 0, -7)
var press_position := Vector2.ZERO
var pressing := false
var dragging := false
var spawn_count := 0

func _ready() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#89939a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#b6c2d2")
	env.ambient_light_energy = 0.35
	world.environment = env
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -36, 0)
	sun.light_color = Color("#fff0d8")
	sun.light_energy = 0.86
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 95
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 0.7
	add_child(sun)

	var scene := ASSETS.instantiate()
	add_child(scene)
	prototype = scene.find_child("TankPrototype", true, false) as Node3D
	if prototype == null:
		push_error("Missing TankPrototype in desert_assets.glb")
		return
	prototype.hide()

	spawn_tank(Vector3(0, 0, 5), deg_to_rad(15))
	spawn_tank(Vector3(5, 0, 1.6), deg_to_rad(-20))
	spawn_tank(Vector3(-1, 0, -2.4), deg_to_rad(25))

	destination = make_ring(0.85, Color("#b8d392"))
	add_child(destination)
	destination.hide()

	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 29
	camera.far = 150
	add_child(camera)
	camera.current = true
	update_camera()
	build_hud()
	update_status("Select a vehicle or tap SELECT ALL")

func make_ring(radius: float, color: Color) -> MeshInstance3D:
	var ring := MeshInstance3D.new()
	var shape := TorusMesh.new()
	shape.inner_radius = radius - 0.08
	shape.outer_radius = radius
	shape.rings = 32
	shape.ring_segments = 6
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.mesh = shape
	ring.material_override = material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return ring

func spawn_tank(at: Vector3, heading: float = 0.0) -> Node3D:
	var unit := Node3D.new()
	unit.name = "ArmouredUnit" + str(tanks.size() + 1)
	add_child(unit)
	unit.position = at
	unit.rotation.y = heading
	var model := prototype.duplicate() as Node3D
	unit.add_child(model)
	model.position = Vector3.ZERO
	model.rotation = Vector3.ZERO
	model.show()

	var ring := make_ring(2.25, OLIVE)
	unit.add_child(ring)
	ring.position.y = 0.075
	ring.hide()
	rings[unit] = ring
	tanks.append(unit)
	targets[unit] = at
	return unit

func panel_style(color: Color, edge: Color, radius: int = 5) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.border_color = edge
	s.border_width_left = 1
	s.border_width_top = 1
	s.border_width_right = 1
	s.border_width_bottom = 1
	s.corner_radius_top_left = radius
	s.corner_radius_top_right = radius
	s.corner_radius_bottom_left = radius
	s.corner_radius_bottom_right = radius
	return s

func panel(parent: Control) -> PanelContainer:
	var p := PanelContainer.new()
	parent.add_child(p)
	p.add_theme_stylebox_override("panel", panel_style(Color("#202820f2"), Color("#788163")))
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	return p

func margin(parent: Control, amount: int = 12) -> MarginContainer:
	var m := MarginContainer.new()
	parent.add_child(m)
	for edge in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + edge, amount)
	return m

func label(parent: Control, value: String, size: int, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = value
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func action(parent: Control, value: String, width: float, callback: Callable) -> Button:
	var b := Button.new()
	b.text = value
	b.custom_minimum_size = Vector2(width, 52)
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_stylebox_override("normal", panel_style(Color("#394336"), Color("#69745d"), 3))
	b.add_theme_stylebox_override("hover", panel_style(Color("#526147"), Color("#a9bb82"), 3))
	b.add_theme_stylebox_override("pressed", panel_style(Color("#67784d"), OLIVE, 3))
	b.add_theme_stylebox_override("disabled", panel_style(Color("#30342d"), Color("#50584b"), 3))
	b.focus_mode = Control.FOCUS_NONE
	parent.add_child(b)
	b.pressed.connect(callback)
	return b

func build_hud() -> void:
	var hud := CanvasLayer.new()
	add_child(hud)
	var ui := Control.new()
	hud.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var header := panel(ui)
	header.position = Vector2(20, 16)
	var head_margin := margin(header, 12)
	var column := VBoxContainer.new()
	head_margin.add_child(column)
	column.add_theme_constant_override("separation", 2)
	label(column, "DESERT COMMAND", 24, OLIVE)
	status = label(column, "", 17)
	status.custom_minimum_size.x = 280

	var resources := panel(ui)
	resources.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	resources.offset_left = -214
	resources.offset_right = -20
	resources.offset_top = 16
	resources.offset_bottom = 75
	var resources_margin := margin(resources, 10)
	var resource_column := VBoxContainer.new()
	resources_margin.add_child(resource_column)
	label(resource_column, "OPERATIONS FUNDS", 14)
	money_label = label(resource_column, "$ 2,400", 24, OLIVE)

	var bottom := panel(ui)
	bottom.anchor_left = 0
	bottom.anchor_right = 1
	bottom.anchor_top = 1
	bottom.anchor_bottom = 1
	bottom.offset_left = 20
	bottom.offset_right = -20
	bottom.offset_top = -94
	bottom.offset_bottom = -20
	var bottom_margin := margin(bottom, 10)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	bottom_margin.add_child(row)
	var command := VBoxContainer.new()
	command.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(command)
	label(command, "ARMOURED DIVISION", 19, OLIVE)
	label(command, "Drag map to pan  •  Tap to move", 15)
	select_button = action(row, "SELECT ALL", 137, select_all)
	train_button = action(row, "DEPLOY  $700", 145, train)
	action(row, "−", 55, zoom.bind(5.0))
	action(row, "+", 55, zoom.bind(-5.0))
	refresh_hud()

func refresh_hud() -> void:
	if money_label:
		money_label.text = "$ " + str(credits)
	if train_button:
		train_button.disabled = credits < 700

func update_status(value: String) -> void:
	if status:
		status.text = value

func select_units(units: Array[Node3D]) -> void:
	selected = units.duplicate()
	for unit in tanks:
		rings[unit].visible = selected.has(unit)
	update_status(str(selected.size()) + " selected  /  " + str(tanks.size()) + " available")
	destination.hide()

func select_all() -> void:
	select_units(tanks)

func train() -> void:
	if credits < 700:
		return
	credits -= 700
	var at := Vector3(-5.5, 0, 8.5 + float(spawn_count) * 4.5)
	spawn_count += 1
	var unit := spawn_tank(at)
	var one: Array[Node3D] = [unit]
	select_units(one)
	refresh_hud()

func update_camera() -> void:
	camera.position = focus + Vector3(39, 42, 49)
	camera.look_at(focus, Vector3.UP)

func zoom(amount: float) -> void:
	camera.size = clampf(camera.size + amount, 12, 40)

func ground_at(pixel: Vector2) -> Vector3:
	var origin := camera.project_ray_origin(pixel)
	var direction := camera.project_ray_normal(pixel)
	return origin + direction * (-origin.y / direction.y)

func _unhandled_input(event: InputEvent) -> void:
	if not camera:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			pressing = true
			dragging = false
			press_position = event.position
		else:
			if pressing and not dragging:
				tap(event.position)
			pressing = false
	elif event is InputEventMouseMotion and pressing:
		if event.position.distance_to(press_position) > 12:
			dragging = true
		if dragging:
			focus += ground_at(event.position - event.relative) - ground_at(event.position)
			focus.x = clampf(focus.x, -30, 30)
			focus.z = clampf(focus.z, -30, 30)
			update_camera()

func tap(pixel: Vector2) -> void:
	var nearest: Node3D = null
	var nearest_distance := 52.0
	for unit in tanks:
		var screen := camera.unproject_position(unit.position + Vector3(0, 0.8, 0))
		var distance := pixel.distance_to(screen)
		if distance < nearest_distance:
			nearest = unit
			nearest_distance = distance
	if nearest:
		var one: Array[Node3D] = [nearest]
		select_units(one)
		return
	if selected.is_empty():
		update_status("Select a vehicle first")
		return
	var point := ground_at(pixel)
	point.x = clampf(point.x, -5.5, 38)
	point.z = clampf(point.z, -38, 38)
	for i in range(selected.size()):
		var offset := float(i) - float(selected.size() - 1) / 2.0
		var at := point + Vector3(offset * 3.7, 0, 0)
		at.x = clampf(at.x, -5.5, 38)
		targets[selected[i]] = at
	destination.position = point + Vector3(0, 0.10, 0)
	destination.show()
	update_status("Moving  /  " + str(selected.size()) + " units")

func _process(delta: float) -> void:
	var still_moving := false
	for unit in tanks:
		var at: Vector3 = targets[unit]
		var direction := at - unit.position
		if direction.length() > 0.08:
			var desired := atan2(-direction.x, -direction.z)
			unit.rotation.y = lerp_angle(unit.rotation.y, desired, minf(delta * 6.0, 1.0))
			unit.position = unit.position.move_toward(at, 5.0 * delta)
			if selected.has(unit):
				still_moving = true
	if destination and destination.visible and not still_moving:
		destination.hide()
		update_status(str(selected.size()) + " ready for orders")
