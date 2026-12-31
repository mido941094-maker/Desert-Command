extends Node3D

var camera: Camera3D
var tank: Node3D
var selection: MeshInstance3D
var marker: MeshInstance3D
var status: Label
var target := Vector3.ZERO
var focus := Vector3.ZERO
var selected := false
var pressing := false
var dragging := false
var press_position := Vector2.ZERO

func _ready() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#b8c7cd")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#f8e4c3")
	env.ambient_light_energy = 0.9
	world.environment = env
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	add_child(sun)

	box(self, Vector3(80, 0.4, 80), Vector3(0, -0.2, 0), Color("#b99a68"))
	box(self, Vector3(14, 0.02, 80), Vector3(0, 0.015, 0), Color("#ad8f60"))
	for i in range(9):
		box(self, Vector3(1.4, 0.03, 0.7), Vector3(-5, 0.035, -32 + i * 8), Color("#c9ad7c"))
		box(self, Vector3(1.4, 0.03, 0.7), Vector3(5, 0.035, -32 + i * 8), Color("#c9ad7c"))

	var rng := RandomNumberGenerator.new()
	rng.seed = 845
	for i in range(36):
		var side := -1.0 if i % 2 == 0 else 1.0
		var x := side * rng.randf_range(14, 36)
		var z := rng.randf_range(-36, 36)
		var rock := box(self, Vector3(1.6, 0.6, 1.3), Vector3(x, 0.3, z), Color("#967c55"))
		rock.rotation.y = rng.randf_range(0, TAU)

	tank = Node3D.new()
	add_child(tank)
	tank.position = Vector3(0, 0, 5)
	target = tank.position

	var olive := Color("#5b6948")
	var dark := Color("#292b28")
	box(tank, Vector3(2.5, 0.65, 3.5), Vector3(0, 0.63, 0), olive)
	box(tank, Vector3(0.65, 0.7, 3.7), Vector3(-1.35, 0.4, 0), dark)
	box(tank, Vector3(0.65, 0.7, 3.7), Vector3(1.35, 0.4, 0), dark)
	box(tank, Vector3(1.55, 0.55, 1.8), Vector3(0, 1.17, -0.15), Color("#71815b"))
	box(tank, Vector3(0.24, 0.24, 2.2), Vector3(0, 1.22, -1.65), olive)
	for i in range(6):
		for side in [-1, 1]:
			box(tank, Vector3(0.08, 0.4, 0.45), Vector3(side * 1.69, 0.38, -1.42 + i * 0.56), Color("#555851"))

	selection = ring(tank, 2.35, Color("#80ff9b"))
	selection.hide()
	marker = ring(self, 0.65, Color("#80ff9b"))
	marker.hide()

	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 31
	add_child(camera)
	camera.current = true
	update_camera()

	var hud := CanvasLayer.new()
	add_child(hud)
	var heading := Label.new()
	heading.text = "DESERT COMMAND"
	heading.position = Vector2(22, 13)
	heading.add_theme_font_size_override("font_size", 29)
	heading.add_theme_constant_override("outline_size", 7)
	hud.add_child(heading)

	status = Label.new()
	status.text = "Tap the tank to select it"
	status.position = Vector2(22, 52)
	status.add_theme_font_size_override("font_size", 23)
	status.add_theme_constant_override("outline_size", 5)
	hud.add_child(status)

	for i in range(2):
		var button := Button.new()
		button.text = "+" if i == 0 else "-"
		button.position = Vector2(22 + i * 76, 95)
		button.size = Vector2(68, 54)
		button.add_theme_font_size_override("font_size", 30)
		var amount := -5.0 if i == 0 else 5.0
		button.pressed.connect(zoom.bind(amount))
		hud.add_child(button)

func box(parent: Node3D, dimensions: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var model := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = dimensions
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	model.mesh = shape
	model.material_override = mat
	parent.add_child(model)
	model.position = at
	return model

func ring(parent: Node3D, radius: float, color: Color) -> MeshInstance3D:
	var model := MeshInstance3D.new()
	var shape := TorusMesh.new()
	shape.inner_radius = radius - 0.12
	shape.outer_radius = radius
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	model.mesh = shape
	model.material_override = mat
	parent.add_child(model)
	model.position.y = 0.12
	return model

func update_camera() -> void:
	camera.position = focus + Vector3(15, 29, 27)
	camera.look_at(focus, Vector3.UP)

func zoom(amount: float) -> void:
	camera.size = clampf(camera.size + amount, 14.0, 48.0)

func ground_at(pixel: Vector2) -> Vector3:
	var origin := camera.project_ray_origin(pixel)
	var direction := camera.project_ray_normal(pixel)
	return origin + direction * (-origin.y / direction.y)

func _unhandled_input(event: InputEvent) -> void:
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
			focus.x = clampf(focus.x, -25, 25)
			focus.z = clampf(focus.z, -25, 25)
			update_camera()

func tap(pixel: Vector2) -> void:
	var point := ground_at(pixel)
	if point.distance_to(tank.position) < 2.7:
		selected = true
		selection.show()
		status.text = "Tank selected: tap the ground to move"
	elif selected:
		target = Vector3(clampf(point.x, -36, 36), 0, clampf(point.z, -36, 36))
		marker.position = target + Vector3(0, 0.12, 0)
		marker.show()
		status.text = "Moving..."

func _process(delta: float) -> void:
	var direction := target - tank.position
	if direction.length() > 0.05:
		tank.rotation.y = atan2(-direction.x, -direction.z)
		tank.position = tank.position.move_toward(target, 6.0 * delta)
	elif marker.visible:
		marker.hide()
		status.text = "Tank selected: tap the ground to move"
