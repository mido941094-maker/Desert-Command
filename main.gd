extends Node3D

const ASSETS = preload("res://desert_assets.glb")
const OLIVE = Color("#b4c78d")
const HOSTILE = Color("#dc8a65")
const TEXT = Color("#dce2d1")
const CELL := 2.0
const MOVE_SPEED := 5.6
const FIRE_RANGE := 12.5
const BUILDINGS := ["Maintenancehangar", "Powerstation", "Supplydepot"]
const BUILDING_SIZES := [Vector2(5.5, 5.3), Vector2(3.7, 4.1), Vector2(4.2, 3.7)]

class Fighter:
	var node: Node3D
	var turret: Node3D
	var model: Node3D
	var ring: MeshInstance3D
	var health_bar: ProgressBar
	var team := 0
	var is_building := false
	var alive := true
	var role := ""
	var health := 100.0
	var max_health := 100.0
	var radius := 1.8
	var goal := Vector3.ZERO
	var path := PackedVector3Array()
	var waypoint := 0
	var attack: Fighter
	var cooldown := 0.0
	var repath := 0.0
	var ordered_move := false

class Projectile:
	var node: MeshInstance3D
	var target: Fighter
	var damage := 0.0
	var ttl := 1.8

var camera: Camera3D
var prototype: Node3D
var units: Array[Fighter] = []
var buildings: Array[Fighter] = []
var selected: Array[Fighter] = []
var projectiles: Array[Projectile] = []
var nav := AStarGrid2D.new()
var destination: MeshInstance3D
var player_command: Fighter
var enemy_command: Fighter
var player_supply: Fighter
var bars_ui: Control
var ui: Control
var status: Label
var money_label: Label
var objective: Label
var train_button: Button
var select_button: Button
var credits := 2400
var focus := Vector3(-9, 0, -7)
var press_position := Vector2.ZERO
var pressing := false
var dragging := false
var elapsed := 0.0
var income_timer := 3.0
var enemy_spawn_timer := 20.0
var spawn_count := 0
var enemy_spawn_count := 0
var battle_ended := false
var shot_mesh := SphereMesh.new()
var puff_mesh := SphereMesh.new()
var shot_mat := StandardMaterial3D.new()
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.seed = 1835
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
	var allied_base := scene.find_child("Base", true, false) as Node3D
	if prototype == null or allied_base == null:
		push_error("Required 3D models missing in desert_assets.glb")
		return
	prototype.hide()

	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 29
	camera.far = 150
	add_child(camera)
	camera.current = true
	update_camera()
	build_hud()

	shot_mesh.radius = 0.12
	shot_mesh.height = 0.24
	shot_mesh.radial_segments = 8
	shot_mesh.rings = 4
	puff_mesh.radius = 0.5
	puff_mesh.height = 1.0
	puff_mesh.radial_segments = 8
	puff_mesh.rings = 5
	shot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shot_mat.albedo_color = Color("#fff0a6")

	var hostile_base := allied_base.duplicate() as Node3D
	add_child(hostile_base)
	hostile_base.rotation.y = PI
	hostile_base.position = Vector3(3, 0, -29)
	tint_hostile(hostile_base, true)
	register_base(allied_base, 0)
	register_base(hostile_base, 1)
	rebuild_navigation()

	spawn_tank(Vector3(-5, 0, 6), 0)
	spawn_tank(Vector3(0, 0, 6), 0)
	spawn_tank(Vector3(5, 0, 6), 0)
	spawn_tank(Vector3(19, 0, -7), 1, PI)
	spawn_tank(Vector3(25, 0, -7), 1, PI)
	spawn_tank(Vector3(31, 0, -7), 1, PI)

	destination = make_ring(0.85, Color("#b8d392"))
	add_child(destination)
	destination.hide()
	update_status("Select tanks. Tap an enemy or the terrain.")
	refresh_hud()

func register_base(base_node: Node3D, team: int) -> void:
	for i in range(BUILDINGS.size()):
		var model := base_node.find_child(BUILDINGS[i], true, false) as Node3D
		if model == null:
			push_error("Missing destructible building: " + BUILDINGS[i])
			continue
		var f := Fighter.new()
		f.node = model
		f.model = model
		f.team = team
		f.is_building = true
		f.role = ["COMMAND", "POWER", "SUPPLY"][i]
		f.radius = BUILDING_SIZES[i].x
		f.health = 450 if i == 0 else 245
		f.max_health = f.health
		f.health_bar = make_health_bar(f, true)
		buildings.append(f)
		if i == 0:
			if team == 0:
				player_command = f
			else:
				enemy_command = f
		elif i == 2 and team == 0:
			player_supply = f

func tint_hostile(root_node: Node3D, base_model: bool = false) -> void:
	for obj in root_node.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := obj as MeshInstance3D
		if mesh_node.mesh == null:
			continue
		for s in range(mesh_node.mesh.get_surface_count()):
			var src := mesh_node.get_active_material(s) as StandardMaterial3D
			if src == null:
				continue
			var name := src.resource_name.to_lower()
			var paint := ("roof" in name or "amber" in name) if base_model else ("olive" in name or "camo" in name or "marking" in name)
			if paint:
				var replacement := src.duplicate() as StandardMaterial3D
				replacement.albedo_color = src.albedo_color * Color(1.0, 0.58, 0.43, 1.0)
				mesh_node.set_surface_override_material(s, replacement)

func make_ring(radius: float, color: Color) -> MeshInstance3D:
	var ring := MeshInstance3D.new()
	var shape := TorusMesh.new()
	shape.inner_radius = radius - 0.10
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

func spawn_tank(at: Vector3, team: int, heading: float = 0.0) -> Fighter:
	var f := Fighter.new()
	f.team = team
	f.node = Node3D.new()
	f.node.name = ("Allied" if team == 0 else "Hostile") + "Tank" + str(units.size() + 1)
	add_child(f.node)
	f.node.position = open_spawn(at)
	f.node.rotation.y = heading
	f.goal = f.node.position
	f.model = prototype.duplicate() as Node3D
	f.node.add_child(f.model)
	f.model.position = Vector3.ZERO
	f.model.rotation = Vector3.ZERO
	f.model.show()
	f.turret = f.model.find_child("Turret", true, false) as Node3D
	if team == 1:
		tint_hostile(f.model)
	f.ring = make_ring(2.25, OLIVE if team == 0 else HOSTILE)
	f.node.add_child(f.ring)
	f.ring.position.y = 0.08
	f.ring.visible = team == 1
	f.health_bar = make_health_bar(f)
	f.cooldown = rng.randf_range(0.15, 0.6)
	units.append(f)
	return f

func open_spawn(at: Vector3) -> Vector3:
	for r in range(0, 5):
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				var spot := at + Vector3(float(dx) * 4.6, 0, float(dz) * 4.6)
				if absf(spot.x) > 42 or absf(spot.z) > 42 or nav.is_point_solid(grid_id(spot)):
					continue
				var free := true
				for other in units:
					if other.alive and other.node.position.distance_to(spot) < 4.0:
						free = false
						break
				if free:
					return spot
	return at

func make_health_bar(f: Fighter, large: bool = false) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.custom_minimum_size = Vector2(76, 7) if large else Vector2(48, 6)
	b.size = b.custom_minimum_size
	b.max_value = f.max_health
	b.value = f.health
	b.add_theme_stylebox_override("background", panel_style(Color("#171b18e8"), Color("#1f281c"), 0))
	b.add_theme_stylebox_override("fill", panel_style(OLIVE if f.team == 0 else HOSTILE, Color.TRANSPARENT, 0))
	bars_ui.add_child(b)
	return b

func update_bars() -> void:
	if camera == null:
		return
	var view_size := get_viewport().get_visible_rect().size
	var list: Array[Fighter] = []
	list.append_array(units)
	list.append_array(buildings)
	for f in list:
		var bar := f.health_bar
		if not f.alive:
			bar.hide()
			continue
		var at := f.node.global_position + Vector3(0, 4.3 if f.is_building else 2.5, 0)
		var pixel := camera.unproject_position(at)
		bar.visible = not camera.is_position_behind(at) and pixel.x > 5 and pixel.x < view_size.x - 5 and pixel.y > 95 and pixel.y < view_size.y - 95
		bar.position = pixel - Vector2(bar.size.x * 0.5, 0)
		bar.value = f.health

func rebuild_navigation() -> void:
	nav.clear()
	nav.region = Rect2i(-22, -22, 45, 45)
	nav.cell_size = Vector2(CELL, CELL)
	nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	nav.update()
	for building in buildings:
		if not building.alive:
			continue
		var pos := building.node.global_position
		var half := Vector2(4.5, 4.5)
		if building.role == "COMMAND":
			half = BUILDING_SIZES[0]
		elif building.role == "POWER":
			half = BUILDING_SIZES[1]
		elif building.role == "SUPPLY":
			half = BUILDING_SIZES[2]
		for x in range(-22, 23):
			for z in range(-22, 23):
				if absf(float(x) * CELL - pos.x) < half.x and absf(float(z) * CELL - pos.z) < half.y:
					nav.set_point_solid(Vector2i(x, z), true)

func grid_id(at: Vector3) -> Vector2i:
	return Vector2i(clampi(roundi(at.x / CELL), -22, 22), clampi(roundi(at.z / CELL), -22, 22))

func free_cell(at: Vector3) -> Vector2i:
	var id := grid_id(at)
	if not nav.is_point_solid(id):
		return id
	var best := id
	var best_distance := INF
	for dx in range(-5, 6):
		for dz in range(-5, 6):
			var cell := id + Vector2i(dx, dz)
			if nav.region.has_point(cell) and not nav.is_point_solid(cell):
				var distance := Vector2(dx, dz).length_squared()
				if distance < best_distance:
					best = cell
					best_distance = distance
	return best

func set_goal(f: Fighter, at: Vector3) -> void:
	var destination_cell := free_cell(at)
	var start_cell := free_cell(f.node.global_position)
	f.goal = Vector3(destination_cell.x * CELL, 0, destination_cell.y * CELL)
	f.path.clear()
	f.waypoint = 0
	if nav.is_point_solid(start_cell) or nav.is_point_solid(destination_cell):
		return
	var cells := nav.get_id_path(start_cell, destination_cell)
	for i in range(1, cells.size()):
		var cell := cells[i]
		f.path.append(Vector3(cell.x * CELL, 0, cell.y * CELL))
	if f.path.is_empty():
		f.path.append(f.goal)

func move_unit(f: Fighter, delta: float) -> void:
	if f.waypoint >= f.path.size():
		return
	var at := f.path[f.waypoint]
	var dir := at - f.node.position
	if dir.length() < 0.22:
		f.waypoint += 1
		return
	var desired := dir.normalized()
	# Local steering keeps formations apart without expensive physics bodies.
	var separation := Vector3.ZERO
	for other in units:
		if other == f or not other.alive:
			continue
		var apart := f.node.position - other.node.position
		var distance := apart.length()
		if distance > 0.01 and distance < 3.65:
			separation += apart.normalized() * (3.65 - distance) * 0.65
	var steer := (desired + separation).normalized()
	if steer.length_squared() < 0.001:
		steer = desired
	var step := minf(MOVE_SPEED * delta, dir.length())
	var next := f.node.position + steer * step
	if nav.is_point_solid(grid_id(next)):
		next = f.node.position + desired * step
	if not nav.is_point_solid(grid_id(next)):
		f.node.position = next
	var angle := atan2(-steer.x, -steer.z)
	f.node.rotation.y = lerp_angle(f.node.rotation.y, angle, minf(delta * 6.5, 1.0))
	if f.node.position.distance_to(at) < 0.24:
		f.waypoint += 1

func closest_foe(f: Fighter, limit: float = INF, include_buildings: bool = true) -> Fighter:
	var best: Fighter
	var distance := limit
	for other in units:
		if other.team == f.team or not other.alive:
			continue
		var d := f.node.global_position.distance_to(other.node.global_position)
		if d < distance:
			best = other
			distance = d
	if include_buildings:
		for other in buildings:
			if other.team == f.team or not other.alive:
				continue
			var d := f.node.global_position.distance_to(other.node.global_position) - other.radius * 0.5
			if d < distance:
				best = other
				distance = d
	return best

func fight_unit(f: Fighter, delta: float) -> void:
	f.cooldown -= delta
	f.repath -= delta
	if f.attack != null and not f.attack.alive:
		f.attack = null
	if f.team == 1 and elapsed > 10.0 and f.repath <= 0:
		# Enemy armour switches from defence to a raid, prioritising nearby units.
		f.attack = closest_foe(f, 23.0, false)
		if f.attack == null and player_command != null and player_command.alive:
			f.attack = player_command
	var victim := f.attack
	if victim == null:
		victim = closest_foe(f, FIRE_RANGE)
	if victim != null:
		var to := victim.node.global_position - f.node.global_position
		to.y = 0.0
		var range_limit := FIRE_RANGE + (victim.radius * 0.3 if victim.is_building else 0.0)
		if to.length() > range_limit and f.attack == victim:
			if f.repath <= 0:
				var stand := victim.node.global_position - to.normalized() * (range_limit - 2.0)
				set_goal(f, stand)
				f.repath = 1.0
			move_unit(f, delta)
		else:
			if f.attack != null:
				f.path.clear()
				f.waypoint = 0
			elif f.ordered_move:
				move_unit(f, delta)
			var desired := atan2(-to.x, -to.z) - f.node.rotation.y
			if f.turret != null:
				f.turret.rotation.y = lerp_angle(f.turret.rotation.y, desired, minf(delta * 9.0, 1.0))
				var error := absf(angle_difference(f.turret.rotation.y, desired))
				if f.cooldown <= 0 and error < 0.26:
					fire(f, victim)
			elif f.cooldown <= 0:
				fire(f, victim)
	else:
		move_unit(f, delta)
		if f.turret != null:
			f.turret.rotation.y = lerp_angle(f.turret.rotation.y, 0.0, minf(delta * 3.0, 1.0))

func fire(f: Fighter, victim: Fighter) -> void:
	f.cooldown = 1.65 if f.team == 0 else 2.10
	var start := f.node.global_position + Vector3(0, 1.5, 0)
	if f.turret != null:
		start = f.turret.global_transform * Vector3(0, 1.5, -3.15)
	var p := Projectile.new()
	p.target = victim
	p.damage = 25.0 if f.team == 0 else 19.0
	p.node = MeshInstance3D.new()
	p.node.mesh = shot_mesh
	p.node.material_override = shot_mat
	p.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p.node)
	p.node.global_position = start
	projectiles.append(p)
	flash(start, 0.6, false)

func update_projectiles(delta: float) -> void:
	for i in range(projectiles.size() - 1, -1, -1):
		var p := projectiles[i]
		p.ttl -= delta
		if p.target == null or not p.target.alive or p.ttl < 0:
			p.node.queue_free()
			projectiles.remove_at(i)
			continue
		var at := p.target.node.global_position + Vector3(0, 1.5 if p.target.is_building else 0.9, 0)
		p.node.position = p.node.position.move_toward(at, 37.0 * delta)
		if p.node.position.distance_to(at) < 0.16:
			flash(at, 0.8, false)
			damage(p.target, p.damage)
			p.node.queue_free()
			projectiles.remove_at(i)

func puff(at: Vector3, color: Color, size: float, duration: float, drift: Vector3, final_size: float) -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = puff_mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	mesh.position = at
	mesh.scale = Vector3.ONE * size
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(mesh, "position", at + drift, duration)
	tween.tween_property(mesh, "scale", Vector3.ONE * final_size, duration)
	tween.tween_property(mat, "albedo_color", Color(color.r, color.g, color.b, 0.0), duration)
	tween.chain().tween_callback(mesh.queue_free)

func flash(at: Vector3, size: float, destroyed: bool) -> void:
	puff(at, Color(1.0, 0.80, 0.30, 0.94), size * 0.55, 0.22, Vector3.UP * 0.2, size * 1.7)
	puff(at, Color(0.95, 0.33, 0.06, 0.85), size * 0.7, 0.45, Vector3.UP * 0.5, size * 2.2)
	var count := 7 if destroyed else 2
	for i in range(count):
		var drift := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(1.2, 2.8), rng.randf_range(-1.0, 1.0))
		puff(at + drift * 0.15, Color(0.22, 0.20, 0.18, 0.74), size * 0.6, 2.3 if destroyed else 0.8, drift, size * 1.5)

func damage(f: Fighter, amount: float) -> void:
	if not f.alive:
		return
	f.health = maxf(f.health - amount, 0)
	f.health_bar.value = f.health
	if f.health <= 0:
		destroy(f)

func destroy(f: Fighter) -> void:
	f.alive = false
	f.health_bar.hide()
	selected.erase(f)
	flash(f.node.global_position + Vector3.UP, 2.65 if f.is_building else 1.65, true)
	if f.ring != null:
		f.ring.hide()
	# Leave a dark wreck instead of making the destroyed vehicle vanish.
	if f.is_building:
		f.node.hide()
		make_debris(f.node.global_position, 5.0)
		rebuild_navigation()
	else:
		for obj in f.model.find_children("*", "MeshInstance3D", true, false):
			var mesh_node := obj as MeshInstance3D
			for s in range(mesh_node.mesh.get_surface_count()):
				var src := mesh_node.get_active_material(s) as StandardMaterial3D
				if src:
					var wreck := src.duplicate() as StandardMaterial3D
					wreck.albedo_color = src.albedo_color * Color(0.22, 0.20, 0.18, 1)
					mesh_node.set_surface_override_material(s, wreck)
		f.model.rotation.z = 0.10
		get_tree().create_timer(14.0).timeout.connect(cleanup_wreck.bind(f))
	if f.team == 1:
		credits += 160 if not f.is_building else 300
	refresh_hud()
	if enemy_command != null and not enemy_command.alive:
		end_battle(true)
	elif player_command != null and not player_command.alive:
		end_battle(false)

func cleanup_wreck(f: Fighter) -> void:
	if not f.alive:
		units.erase(f)
		f.health_bar.queue_free()
		f.node.queue_free()

func make_debris(at: Vector3, radius: float) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#6c6452")
	mat.roughness = 0.98
	for i in range(14):
		var mesh := MeshInstance3D.new()
		var cube := BoxMesh.new()
		cube.size = Vector3(rng.randf_range(0.7, 1.6), rng.randf_range(0.25, 0.6), rng.randf_range(0.7, 1.6))
		mesh.mesh = cube
		mesh.material_override = mat
		add_child(mesh)
		mesh.position = at + Vector3(rng.randf_range(-radius, radius), 0.25, rng.randf_range(-radius, radius))
		mesh.rotation = Vector3(0.2, rng.randf_range(-PI, PI), 0.15)

func living_units(team: int) -> int:
	var count := 0
	for f in units:
		if f.team == team and f.alive:
			count += 1
	return count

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
	ui = Control.new()
	hud.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bars_ui = Control.new()
	ui.add_child(bars_ui)
	bars_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bars_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var header := panel(ui)
	header.position = Vector2(20, 30)
	var head_margin := margin(header, 12)
	var column := VBoxContainer.new()
	head_margin.add_child(column)
	column.add_theme_constant_override("separation", 2)
	label(column, "DESERT COMMAND", 24, OLIVE)
	objective = label(column, "Destroy the hostile command depot", 16)
	status = label(column, "", 16)
	status.custom_minimum_size.x = 350

	var resources := panel(ui)
	resources.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	resources.offset_left = -214
	resources.offset_right = -20
	resources.offset_top = 30
	resources.offset_bottom = 105
	var resources_margin := margin(resources, 10)
	var resource_column := VBoxContainer.new()
	resources_margin.add_child(resource_column)
	label(resource_column, "OPERATIONS FUNDS", 14)
	money_label = label(resource_column, "$ 2400", 24, OLIVE)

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
	label(command, "Tap enemy to attack  •  Drag to pan", 15)
	select_button = action(row, "SELECT ALL", 137, select_all)
	train_button = action(row, "DEPLOY  $700", 145, train)
	action(row, "BASE", 79, focus_base.bind(0))
	action(row, "ENEMY", 91, focus_base.bind(1))
	action(row, "−", 55, zoom.bind(5.0))
	action(row, "+", 55, zoom.bind(-5.0))
	refresh_hud()

func refresh_hud() -> void:
	if money_label:
		money_label.text = "$ " + str(credits)
	if train_button:
		train_button.disabled = credits < 700 or battle_ended or living_units(0) >= 8 or (player_command != null and not player_command.alive)
	if select_button:
		select_button.disabled = battle_ended or living_units(0) == 0

func update_status(value: String) -> void:
	if status:
		status.text = value

func select_units(list: Array[Fighter]) -> void:
	selected.clear()
	for f in list:
		if f.alive and f.team == 0:
			selected.append(f)
	for f in units:
		if f.team == 0 and f.alive:
			f.ring.visible = selected.has(f)
	update_status(str(selected.size()) + " selected  /  " + str(living_units(0)) + " available")
	if destination:
		destination.hide()

func select_all() -> void:
	select_units(units)

func train() -> void:
	if battle_ended or credits < 700 or living_units(0) >= 8 or player_command == null or not player_command.alive:
		return
	credits -= 700
	var at := Vector3(-11 + float(spawn_count % 3) * 4.8, 0, 7 + float(spawn_count / 3) * 1.9)
	spawn_count += 1
	var f := spawn_tank(at, 0)
	var one: Array[Fighter] = [f]
	select_units(one)
	refresh_hud()

func focus_base(team: int) -> void:
	var command := player_command if team == 0 else enemy_command
	if command != null:
		focus = command.node.global_position + Vector3(0, 0, 3)
		update_camera()

func update_camera() -> void:
	camera.position = focus + Vector3(39, 42, 49)
	camera.look_at(focus, Vector3.UP)

func zoom(amount: float) -> void:
	camera.size = clampf(camera.size + amount, 12, 42)

func ground_at(pixel: Vector2) -> Vector3:
	var origin := camera.project_ray_origin(pixel)
	var direction := camera.project_ray_normal(pixel)
	return origin + direction * (-origin.y / direction.y)

func _unhandled_input(event: InputEvent) -> void:
	if camera == null:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			pressing = true
			dragging = false
			press_position = event.position
		else:
			if pressing and not dragging and not battle_ended:
				tap(event.position)
			pressing = false
	elif event is InputEventMouseMotion and pressing:
		if event.position.distance_to(press_position) > 12:
			dragging = true
		if dragging:
			focus += ground_at(event.position - event.relative) - ground_at(event.position)
			focus.x = clampf(focus.x, -35, 35)
			focus.z = clampf(focus.z, -35, 35)
			update_camera()

func tap(pixel: Vector2) -> void:
	var nearest: Fighter
	var nearest_distance := 54.0
	for f in units:
		if not f.alive:
			continue
		var screen := camera.unproject_position(f.node.global_position + Vector3(0, 0.9, 0))
		var distance := pixel.distance_to(screen)
		if distance < nearest_distance:
			nearest = f
			nearest_distance = distance
	if nearest != null:
		if nearest.team == 0:
			var one: Array[Fighter] = [nearest]
			select_units(one)
		else:
			order_attack(nearest)
		return
	var point := ground_at(pixel)
	var clicked_building: Fighter
	var building_distance := INF
	var pixels_per_unit := get_viewport().get_visible_rect().size.y / camera.size
	for f in buildings:
		if f.alive and f.team == 1:
			var centre := camera.unproject_position(f.node.global_position + Vector3(0, 1.8, 0))
			var d := pixel.distance_to(centre)
			if d < f.radius * pixels_per_unit and d < building_distance:
				building_distance = d
				clicked_building = f
	if clicked_building != null:
		order_attack(clicked_building)
		return
	if selected.is_empty():
		update_status("Select a friendly vehicle first")
		return
	order_move(point)

func order_attack(victim: Fighter) -> void:
	if selected.is_empty():
		update_status("Select your armour first")
		return
	for f in selected:
		f.attack = victim
		f.ordered_move = false
		f.repath = 0.0
	destination.hide()
	update_status("Attack ordered  /  " + str(selected.size()) + " tanks")

func order_move(point: Vector3) -> void:
	var columns := mini(3, selected.size())
	var rows := ceili(float(selected.size()) / float(columns))
	var width := float(columns - 1) * 4.6
	var depth := float(rows - 1) * 4.6
	point.x = clampf(point.x, -42 + width * 0.5, 42 - width * 0.5)
	point.z = clampf(point.z, -42 + depth * 0.5, 42 - depth * 0.5)
	for i in range(selected.size()):
		var offset := Vector3(float(i % columns) * 4.6 - width * 0.5, 0, floorf(float(i) / float(columns)) * 4.6 - depth * 0.5)
		selected[i].attack = null
		selected[i].ordered_move = true
		set_goal(selected[i], point + offset)
	destination.position = point + Vector3(0, 0.10, 0)
	destination.show()
	update_status("Moving formation  /  " + str(selected.size()) + " tanks")

func end_battle(won: bool) -> void:
	if battle_ended:
		return
	battle_ended = true
	refresh_hud()
	objective.text = "Victory" if won else "Command depot lost"
	update_status("Mission complete" if won else "Mission failed")
	var result := panel(ui)
	result.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	result.offset_left = -210
	result.offset_right = 210
	result.offset_top = -100
	result.offset_bottom = 100
	var m := margin(result, 20)
	var column := VBoxContainer.new()
	m.add_child(column)
	var headline := label(column, "VICTORY" if won else "DEFEAT", 32, OLIVE if won else HOSTILE)
	headline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var desc := label(column, "Hostile command destroyed" if won else "Your command depot was destroyed", 18)
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	action(column, "PLAY AGAIN", 180, restart)

func restart() -> void:
	get_tree().reload_current_scene()

func _process(delta: float) -> void:
	if camera == null:
		return
	update_bars()
	if battle_ended:
		return
	elapsed += delta
	income_timer -= delta
	enemy_spawn_timer -= delta
	if income_timer <= 0.0:
		income_timer = 3.0
		if player_supply != null and player_supply.alive:
			credits += 110
			refresh_hud()
	if enemy_spawn_timer <= 0:
		enemy_spawn_timer = 17.0
		if enemy_command != null and enemy_command.alive and living_units(1) < 5:
			var at := Vector3(15 + float(enemy_spawn_count % 3) * 5.0, 0, -5.0)
			enemy_spawn_count += 1
			spawn_tank(at, 1, PI)
	for f in units:
		if f.alive:
			fight_unit(f, delta)
	update_projectiles(delta)
	if destination != null and destination.visible:
		var moving := false
		for f in selected:
			if f.waypoint < f.path.size():
				moving = true
		if not moving:
			destination.hide()
			update_status(str(selected.size()) + " ready for orders")
