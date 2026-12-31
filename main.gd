extends Node3D

const ASSETS = preload("res://desert_assets.glb")
const ALLIED = Color("#9edb89")
const HOSTILE = Color("#ee8c72")
const TEXT = Color("#e3e8d9")
const CELL := 2.0
const BOUND := 75.0
const GRID_HALF := 37
const FACTIONS := ["EGYPT", "ISRAEL", "USA"]
const FACTION_COLORS := [Color("#d8bc83"), Color("#91acc5"), Color("#a8c18a")]
const UNIT_ORDER := ["infantry", "apc", "tank", "artillery", "rocket", "mobileaa", "aircraft"]
const BUILD_ORDER := ["barracks", "factory", "airfield", "power", "supply", "defense", "aa"]
const US := {
	"infantry": {"name":"Infantry","cost":260,"hp":75.0,"speed":5.4,"range":9.7,"damage":8.0,"reload":0.70,"radius":1.15,"producer":"BARRACKS","build":3.0,"proto":"InfantryPrototype","air":false,"aa":false,"arc":0.0,"splash":0.0,"muzzle":Vector3(0,1.0,-1.0),"cue":"burst"},
	"apc": {"name":"APC","cost":480,"hp":105.0,"speed":8.5,"range":11.5,"damage":13.0,"reload":0.95,"radius":1.75,"producer":"FACTORY","build":4.0,"proto":"APCPrototype","air":false,"aa":false,"arc":0.0,"splash":0.0,"muzzle":Vector3(0,1.75,-1.6),"cue":"burst"},
	"tank": {"name":"Tank","cost":700,"hp":150.0,"speed":5.8,"range":13.5,"damage":31.0,"reload":1.8,"radius":1.85,"producer":"FACTORY","build":5.0,"proto":"TankPrototype","air":false,"aa":false,"arc":0.0,"splash":0.0,"muzzle":Vector3(0,1.5,-3.15),"cue":"cannon"},
	"artillery": {"name":"Artillery","cost":870,"hp":90.0,"speed":4.6,"range":22.5,"damage":45.0,"reload":3.0,"radius":1.95,"producer":"FACTORY","build":6.0,"proto":"ArtilleryPrototype","air":false,"aa":false,"arc":8.0,"splash":3.2,"muzzle":Vector3(0,2.4,-3.3),"cue":"cannon"},
	"rocket": {"name":"Rocket","cost":810,"hp":95.0,"speed":6.8,"range":18.0,"damage":35.0,"reload":2.65,"radius":1.8,"producer":"FACTORY","build":5.5,"proto":"RocketPrototype","air":false,"aa":true,"arc":3.8,"splash":2.65,"muzzle":Vector3(0,2.0,-1.1),"cue":"burst"},
	"mobileaa": {"name":"Mobile AA","cost":760,"hp":110.0,"speed":7.1,"range":23.5,"damage":43.0,"reload":1.8,"radius":1.8,"producer":"FACTORY","build":5.0,"proto":"MobileAAPrototype","air":false,"aa":true,"arc":1.2,"splash":0.0,"muzzle":Vector3(0,2.25,-1.05),"cue":"burst"},
	"aircraft": {"name":"Aircraft","cost":1100,"hp":125.0,"speed":14.5,"range":15.5,"damage":32.0,"reload":2.2,"radius":1.8,"producer":"AIRFIELD","build":7.0,"proto":"AircraftPrototype","air":true,"aa":true,"arc":0.0,"splash":1.6,"muzzle":Vector3(0,0,-2.2),"cue":"burst"}
}
const BS := {
	"command":{"name":"Command center","role":"COMMAND","cost":0,"hp":750.0,"half":Vector2(5.7,5.4),"time":0.0,"proto":"Maintenancehangar"},
	"power":{"name":"Power plant","role":"POWER","cost":500,"hp":360.0,"half":Vector2(3.9,4.2),"time":4.0,"proto":"Powerstation"},
	"supply":{"name":"Supply depot","role":"SUPPLY","cost":620,"hp":365.0,"half":Vector2(4.25,3.9),"time":4.5,"proto":"Supplydepot"},
	"factory":{"name":"Tank factory","role":"FACTORY","cost":900,"hp":520.0,"half":Vector2(5.4,5.2),"time":5.0,"proto":"FactoryPrototype"},
	"barracks":{"name":"Barracks","role":"BARRACKS","cost":480,"hp":305.0,"half":Vector2(3.9,3.0),"time":3.0,"proto":"BarracksPrototype"},
	"airfield":{"name":"Airfield","role":"AIRFIELD","cost":1200,"hp":530.0,"half":Vector2(6.0,7.8),"time":6.0,"proto":"AirfieldPrototype"},
	"defense":{"name":"Defense turret","role":"DEFENSE","cost":580,"hp":300.0,"half":Vector2(2.8,2.8),"time":3.5,"proto":"DefensePrototype"},
	"aa":{"name":"Air defense","role":"AIRDEF","cost":720,"hp":330.0,"half":Vector2(3.0,3.0),"time":4.0,"proto":"AAPrototype"}
}
class Fighter:
	var node: Node3D
	var model: Node3D
	var turret: Node3D
	var ring: MeshInstance3D
	var health_bar: ProgressBar
	var team := 0
	var kind := ""
	var role := ""
	var is_building := false
	var alive := true
	var aircraft := false
	var can_air := false
	var radius := 1.8
	var health := 100.0
	var max_health := 100.0
	var move_speed := 5.0
	var fire_range := 0.0
	var damage := 0.0
	var reload := 1.8
	var arc := 0.0
	var splash := 0.0
	var goal := Vector3.ZERO
	var path := PackedVector3Array()
	var waypoint := 0
	var attack: Fighter
	var cooldown := 0.0
	var repath := 0.0
	var dust_timer := 0.0
	var construction := 0.0
	var construction_total := 0.0
	var ordered_move := false
	var orbit_angle := 0.0

class Projectile:
	var node: MeshInstance3D
	var target: Fighter
	var team := 0
	var damage := 0.0
	var splash := 0.0
	var start := Vector3.ZERO
	var progress := 0.0
	var duration := 0.5
	var arc := 0.0

class Radar extends Control:
	var game: Node
	func map_point(pos: Vector3) -> Vector2:
		return Vector2((pos.x+80.0)/160.0*size.x,(pos.z+80.0)/160.0*size.y)
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO,size),Color("#202d27"))
		for i in range(1,4):
			draw_line(Vector2(size.x*i/4,0),Vector2(size.x*i/4,size.y),Color("#405345"),1.0)
			draw_line(Vector2(0,size.y*i/4),Vector2(size.x,size.y*i/4),Color("#405345"),1.0)
		if game == null:return
		for b in game.buildings:
			if b.alive:
				var c := Color("#a9ce82") if b.team==0 else Color("#e2866a")
				draw_rect(Rect2(map_point(b.node.global_position)-Vector2(3,3),Vector2(6,6)),c)
		for u in game.units:
			if u.alive:
				var c := Color("#bcf29a") if u.team==0 else Color("#ff9c84")
				draw_circle(map_point(u.node.global_position),2.4 if not u.aircraft else 3.1,c)
		var point := map_point(game.focus)
		var scale_x: float = size.x / 160.0
		var scale_y: float = size.y / 160.0
		var cam_size: float = game.camera.size
		draw_rect(Rect2(point-Vector2(cam_size*scale_x*.82,cam_size*scale_y*.56),Vector2(cam_size*scale_x*1.64,cam_size*scale_y*1.12)),Color("#e7e7bf"),false,1.3)
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			game.focus=Vector3(clampf(event.position.x/size.x*160-80,-68,68),0,clampf(event.position.y/size.y*160-80,-68,68))
			game.update_camera()
			accept_event()

var camera: Camera3D
var world_assets: Node3D
var allied_base: Node3D
var hostile_base: Node3D
var unit_prototypes: Dictionary = {}
var build_prototypes: Dictionary = {}
var units: Array[Fighter] = []
var buildings: Array[Fighter] = []
var selected: Array[Fighter] = []
var projectiles: Array[Projectile] = []
var build_orders: Array[Dictionary] = []
var nav := AStarGrid2D.new()
var destination: MeshInstance3D
var player_command: Fighter
var enemy_command: Fighter
var bars_ui: Control
var ui: Control
var menu_layer: CanvasLayer
var menu: Control
var status: Label
var money_label: Label
var enemy_label: Label
var queue_label: Label
var objective: Label
var select_button: Button
var confirm_button: Button
var cancel_button: Button
var army_row: HBoxContainer
var build_row: HBoxContainer
var radar: Radar
var menu_player_buttons: Array[Button] = []
var menu_enemy_buttons: Array[Button] = []
var unlimited_button: Button
var difficulty_button: Button
var unit_buttons: Dictionary = {}
var build_buttons: Dictionary = {}
var flags: Array[Texture2D] = []
var camo: Array[Texture2D] = []
var player_faction := 0
var enemy_faction := 2
var difficulty := 1
var unlimited := false
var credits := 3200
var enemy_credits := 3200
var focus := Vector3(-44,0,35)
var press_position := Vector2.ZERO
var pressing := false
var dragging := false
var elapsed := 0.0
var income_timer := 3.0
var enemy_spawn_timer := 6.0
var ai_build_timer := 25.0
var radar_timer := 0.0
var battle_started := false
var battle_ended := false
var battle_paused := false
var placement_kind := ""
var placement_point := Vector3.ZERO
var placement_valid := false
var preview_node: Node3D
var preview_mat: StandardMaterial3D
var pause_panel: PanelContainer
var shot_mesh := SphereMesh.new()
var puff_mesh := QuadMesh.new()
var shot_mat := StandardMaterial3D.new()
var soft_tex: Texture2D
var smoke_tex: Texture2D
var fx_count := 0
var scorch_marks: Array[MeshInstance3D] = []
var rng := RandomNumberGenerator.new()
var audio_streams: Dictionary = {}
var active_audio := 0

func _ready() -> void:
	rng.seed = 1835
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#89939a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#c0c9d1")
	env.ambient_light_energy = 0.31
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46,-38,0)
	sun.light_color = Color("#fff2db")
	sun.light_energy = 0.88
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 100
	sun.shadow_bias = 0.055
	sun.shadow_normal_bias = 0.65
	add_child(sun)
	world_assets = ASSETS.instantiate()
	add_child(world_assets)
	allied_base=world_assets.find_child("Base",true,false) as Node3D
	if allied_base==null:
		push_error("Base model missing");return
	for kind in UNIT_ORDER:
		var p := world_assets.find_child(str(US[kind]["proto"]),true,false) as Node3D
		if p==null:push_error("Missing unit "+kind);return
		unit_prototypes[kind]=p
		p.hide()
	for kind in BUILD_ORDER:
		var p := world_assets.find_child(str(BS[kind]["proto"]),true,false) as Node3D
		if p==null:push_error("Missing building "+kind);return
		build_prototypes[kind]=p
		if kind!="power" and kind!="supply":p.hide()
	hostile_base=allied_base.duplicate() as Node3D
	add_child(hostile_base)
	allied_base.position=Vector3(-32,0,42)
	hostile_base.position=Vector3(32,0,-42)
	hostile_base.rotation.y=PI
	camera=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=32
	camera.far=200
	add_child(camera)
	camera.current=true
	update_camera()
	make_visual_resources()
	for faction in range(3):
		flags.append(make_flag(faction))
		camo.append(make_camo(faction))
	for cue in ["cannon","impact","burst"]:
		var path: String="res://sfx_"+cue+".wav"
		if ResourceLoader.exists(path):
			audio_streams[cue]=load(path)
	show_main_menu()

func make_visual_resources() -> void:
	shot_mesh.radius=0.115
	shot_mesh.height=0.23
	shot_mesh.radial_segments=8
	shot_mesh.rings=4
	shot_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	shot_mat.albedo_color=Color("#fff1b0")
	puff_mesh.size=Vector2.ONE
	soft_tex=make_cloud(false)
	smoke_tex=make_cloud(true)

func make_cloud(rough: bool) -> Texture2D:
	var img := Image.create(64,64,false,Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed=911 if rough else 87
	noise.frequency=0.10
	for y in range(64):
		for x in range(64):
			var v := Vector2((x-31.5)/31.5,(y-31.5)/31.5)
			var n := noise.get_noise_2d(x,y)
			var a := pow(maxf(0.0,1.0-v.length()),0.75 if rough else 0.42)
			a=clampf(a*(0.73+n*0.65),0,1)
			img.set_pixel(x,y,Color(1,1,1,a))
	return ImageTexture.create_from_image(img)

func make_camo(faction: int) -> Texture2D:
	var palettes := [
		[Color("#a4966d"),Color("#78694e"),Color("#c2b28d")],
		[Color("#808a91"),Color("#515c63"),Color("#a0a29a")],
		[Color("#6b7e58"),Color("#47533d"),Color("#9a9c74")]
	]
	var n := FastNoiseLite.new()
	n.seed=813+faction*97
	n.frequency=0.032
	n.noise_type=FastNoiseLite.TYPE_SIMPLEX
	var img := Image.create(128,128,false,Image.FORMAT_RGBA8)
	for y in range(128):
		for x in range(128):
			var sx := float(x)
			var sy := float(y)
			if faction==1:
				sx=floorf(sx/5)*5;sy=floorf(sy/5)*5
			var v := n.get_noise_2d(sx,sy)
			var idx := 0 if v<0.13 else 2
			if v< -0.17:idx=1
			var grain := 0.93+0.08*sin(float(x)*11.75+float(y)*17.31)
			var c:Color=palettes[faction][idx]
			img.set_pixel(x,y,Color(c.r*grain,c.g*grain,c.b*grain,1))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func make_flag(faction: int) -> Texture2D:
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="150" height="96" viewBox="0 0 150 96">'
	if faction==0:
		svg+='<rect width="150" height="32" fill="#ce1126"/><rect y="32" width="150" height="32" fill="#fff"/><rect y="64" width="150" height="32" fill="#111"/><path d="M65 40 L72 44 L75 38 L78 44 L85 40 L84 55 L78 58 L75 62 L72 58 L66 55 Z" fill="#b68b31"/><path d="M73 46 L77 46 L77 55 L73 55 Z" fill="#fff"/>'
	elif faction==1:
		svg+='<rect width="150" height="96" fill="#fff"/><rect y="10" width="150" height="12" fill="#174aaf"/><rect y="74" width="150" height="12" fill="#174aaf"/><path d="M75 30 L58 58 L92 58 Z M75 66 L58 38 L92 38 Z" stroke="#174aaf" stroke-width="3.5" fill="none"/>'
	else:
		svg+='<rect width="150" height="96" fill="#fff"/>'
		for i in range(0,13,2):
			svg+='<rect y="'+str(float(i)*96.0/13.0)+'" width="150" height="'+str(96.0/13.0)+'" fill="#b22234"/>'
		svg+='<rect width="60" height="51.7" fill="#24447b"/>'
		for row in range(9):
			var count:=6 if row%2==0 else 5
			for col in range(count):
				var cx:=5.0+float(col)*10.0+(5.0 if count==5 else 0.0)
				var cy:=3.5+float(row)*5.55
				var points:=""
				for k in range(10):
					var angle:float=-PI/2+k*PI/5
					var radius:=1.65 if k%2==0 else 0.67
					points+=str(cx+cos(angle)*radius)+","+str(cy+sin(angle)*radius)+" "
				svg+='<polygon points="'+points+'" fill="#fff"/>'
	svg+='</svg>'
	var img := Image.new()
	if img.load_svg_from_string(svg,1.0)!=OK:
		img=Image.create(150,96,false,Image.FORMAT_RGBA8)
		img.fill(FACTION_COLORS[faction])
	return ImageTexture.create_from_image(img)

func paint_faction(root_node: Node3D, team: int, structure: bool=false) -> void:
	var faction := player_faction if team==0 else enemy_faction
	for obj in root_node.find_children("*","MeshInstance3D",true,false):
		var mesh_node := obj as MeshInstance3D
		if mesh_node.mesh==null:continue
		for i in range(mesh_node.mesh.get_surface_count()):
			var src := mesh_node.get_active_material(i) as StandardMaterial3D
			if src==null:continue
			var name := src.resource_name.to_lower()
			var replace := ("roof" in name or "amber" in name) if structure else ("olive" in name or "camo" in name or "aircraft armour" in name or "uniform" in name)
			if replace:
				var m := src.duplicate() as StandardMaterial3D
				if structure:
					m.albedo_color=FACTION_COLORS[faction]*Color(0.65,0.65,0.65)
				else:
					m.albedo_texture=camo[faction]
					m.uv1_scale=Vector3(0.55,0.55,1)
					m.albedo_color=Color.WHITE if "accent" not in name else Color("#c0c0c0")
				mesh_node.set_surface_override_material(i,m)

func add_flag(f: Fighter) -> void:
	var group := Node3D.new()
	f.node.add_child(group)
	group.position=Vector3(3.85,0,3.7)
	var pole := MeshInstance3D.new()
	var cylinder:=CylinderMesh.new()
	cylinder.top_radius=0.035;cylinder.bottom_radius=0.065;cylinder.height=5.5;cylinder.radial_segments=8
	pole.mesh=cylinder
	var pm:=StandardMaterial3D.new();pm.albedo_color=Color("#626761");pm.metallic=0.4
	pole.material_override=pm
	group.add_child(pole);pole.position.y=2.75
	var flag := MeshInstance3D.new()
	var quad:=QuadMesh.new();quad.size=Vector2(2.65,1.52)
	flag.mesh=quad
	var m:=StandardMaterial3D.new();m.albedo_texture=flags[player_faction if f.team==0 else enemy_faction];m.cull_mode=BaseMaterial3D.CULL_DISABLED;m.roughness=0.92
	flag.material_override=m
	group.add_child(flag)
	flag.position=Vector3(1.34,4.63,0);flag.rotation.y=-0.35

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
	b.add_theme_stylebox_override("pressed", panel_style(Color("#67784d"), ALLIED, 3))
	b.add_theme_stylebox_override("disabled", panel_style(Color("#30342d"), Color("#50584b"), 3))
	b.focus_mode = Control.FOCUS_NONE
	parent.add_child(b)
	b.pressed.connect(callback)
	return b

func show_main_menu() -> void:
	menu_layer=CanvasLayer.new()
	add_child(menu_layer)
	menu=Control.new()
	menu_layer.add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var veil:=ColorRect.new()
	veil.color=Color("#101b18bb")
	menu.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var p:=panel(menu)
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.offset_left=-375;p.offset_right=375;p.offset_top=-302;p.offset_bottom=302
	var m:=margin(p,22)
	var col:=VBoxContainer.new()
	col.add_theme_constant_override("separation",10)
	m.add_child(col)
	var h:=label(col,"DESERT COMMAND",38,ALLIED)
	h.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var sub:=label(col,"SKIRMISH  /  OPERATION SANDLINE",18,Color("#b4c4af"))
	sub.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label(col,"YOUR ARMY",17)
	var row:=HBoxContainer.new();row.add_theme_constant_override("separation",8);col.add_child(row)
	for i in range(3):
		var b:=action(row,FACTIONS[i],210,choose_player.bind(i))
		b.icon=flags[i];b.expand_icon=true;b.add_theme_constant_override("icon_max_width",48)
		menu_player_buttons.append(b)
	label(col,"OPPONENT",17)
	var row2:=HBoxContainer.new();row2.add_theme_constant_override("separation",8);col.add_child(row2)
	for i in range(3):
		var b:=action(row2,FACTIONS[i],210,choose_enemy.bind(i))
		b.icon=flags[i];b.expand_icon=true;b.add_theme_constant_override("icon_max_width",48)
		menu_enemy_buttons.append(b)
	var info:=label(col,"EGYPT: logistics  •  ISRAEL: armour  •  USA: air support",16,Color("#c4cab4"))
	info.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var opts:=HBoxContainer.new();opts.add_theme_constant_override("separation",10);col.add_child(opts)
	difficulty_button=action(opts,"DIFFICULTY: NORMAL",300,cycle_difficulty)
	unlimited_button=action(opts,"UNLIMITED FUNDS: OFF",325,toggle_unlimited)
	var note:=label(col,"Unlimited funds affect your army only. AI manages its own budget.",15)
	note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var start:=action(col,"START BATTLE",680,start_match)
	start.custom_minimum_size.y=68
	refresh_menu()

func choose_player(index: int) -> void:
	player_faction=index
	if enemy_faction==index:enemy_faction=(index+1)%3
	refresh_menu()

func choose_enemy(index: int) -> void:
	if index!=player_faction:
		enemy_faction=index
	refresh_menu()

func cycle_difficulty() -> void:
	difficulty=(difficulty+1)%3
	refresh_menu()

func toggle_unlimited() -> void:
	unlimited=not unlimited
	refresh_menu()

func refresh_menu() -> void:
	for i in range(3):
		menu_player_buttons[i].add_theme_stylebox_override("normal",panel_style(Color("#63764e") if i==player_faction else Color("#394336"),ALLIED if i==player_faction else Color("#69745d")))
		menu_enemy_buttons[i].disabled=i==player_faction
		menu_enemy_buttons[i].add_theme_stylebox_override("normal",panel_style(Color("#775449") if i==enemy_faction else Color("#394336"),HOSTILE if i==enemy_faction else Color("#69745d")))
	difficulty_button.text="DIFFICULTY: "+["EASY","NORMAL","HARD"][difficulty]
	unlimited_button.text="UNLIMITED FUNDS: "+("ON" if unlimited else "OFF")

func start_match() -> void:
	if battle_started:return
	battle_started=true
	menu_layer.queue_free()
	credits=3200
	enemy_credits=[2100,3200,4300][difficulty]
	build_hud()
	register_base(allied_base,0)
	register_base(hostile_base,1)
	# Constructible initial facilities; the original command, power and supply remain.
	for team in [0,1]:
		var sign_factor := 1.0 if team==0 else -1.0
		spawn_building("factory",Vector3(-34,0,28)*sign_factor,team,false)
		spawn_building("barracks",Vector3(-42,0,44)*sign_factor,team,false)
		spawn_building("airfield",Vector3(-60,0,52)*sign_factor,team,false)
		add_flag(player_command if team==0 else enemy_command)
	rebuild_navigation()
	for team in [0,1]:
		var s:=1.0 if team==0 else -1.0
		var base_pos:=Vector3(-25,0,32)*s
		for i in range(6):
			spawn_unit(UNIT_ORDER[i],base_pos+Vector3(float(i%3)*5.4,0,float(i/3)*5.1)*s,team)
		spawn_unit("aircraft",Vector3(-50,0,43)*s,team)
	destination=make_ring(0.85,ALLIED)
	add_child(destination);destination.hide()
	focus=Vector3(-44,0,35)
	update_camera()
	update_status("Select a unit or build up your army.")
	refresh_hud()

func build_hud() -> void:
	var hud:=CanvasLayer.new();add_child(hud)
	ui=Control.new();hud.add_child(ui);ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);ui.mouse_filter=Control.MOUSE_FILTER_IGNORE
	bars_ui=Control.new();ui.add_child(bars_ui);bars_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);bars_ui.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var header:=panel(ui);header.position=Vector2(18,26)
	var hm:=margin(header,10);var hc:=VBoxContainer.new();hm.add_child(hc)
	var title_row:=HBoxContainer.new();hc.add_child(title_row)
	var flag:=TextureRect.new();flag.texture=flags[player_faction];flag.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;flag.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;flag.custom_minimum_size=Vector2(53,34);title_row.add_child(flag)
	label(title_row,FACTIONS[player_faction]+"  /  COMMAND",22,ALLIED)
	objective=label(hc,"Destroy the enemy command center",16)
	status=label(hc,"",15);status.custom_minimum_size.x=335
	var res:=panel(ui);res.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	res.offset_left=-240;res.offset_right=-18;res.offset_top=26;res.offset_bottom=112
	var rm:=margin(res,10);var rc:=VBoxContainer.new();rm.add_child(rc)
	money_label=label(rc,"",23,ALLIED)
	enemy_label=label(rc,FACTIONS[enemy_faction]+"  /  AI",15,HOSTILE)
	var radar_panel:=panel(ui);radar_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	radar_panel.offset_left=-198;radar_panel.offset_right=-18;radar_panel.offset_top=122;radar_panel.offset_bottom=265
	var radar_margin:=margin(radar_panel,6)
	radar=Radar.new();radar.game=self;radar.custom_minimum_size=Vector2(165,129);radar.mouse_filter=Control.MOUSE_FILTER_STOP;radar_margin.add_child(radar)
	var bottom:=panel(ui)
	bottom.anchor_left=0;bottom.anchor_right=1;bottom.anchor_top=1;bottom.anchor_bottom=1
	bottom.offset_left=18;bottom.offset_right=-18;bottom.offset_top=-162;bottom.offset_bottom=-18
	var bm:=margin(bottom,9);var col:=VBoxContainer.new();bm.add_child(col);col.add_theme_constant_override("separation",7)
	var top:=HBoxContainer.new();col.add_child(top);top.add_theme_constant_override("separation",7)
	select_button=action(top,"SELECT ALL",123,select_all)
	action(top,"ARMY",84,show_tab.bind(false))
	action(top,"BUILD",86,show_tab.bind(true))
	action(top,"BASE",77,focus_base.bind(0))
	action(top,"ENEMY",91,focus_base.bind(1))
	action(top,"−",49,zoom.bind(5.0))
	action(top,"+",49,zoom.bind(-5.0))
	action(top,"PAUSE",86,toggle_pause)
	queue_label=label(top,"",15);queue_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;queue_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	army_row=HBoxContainer.new();army_row.add_theme_constant_override("separation",6);col.add_child(army_row)
	for kind in UNIT_ORDER:
		var stats:Dictionary=US[kind]
		var b:=action(army_row,str(stats["name"]).to_upper()+"  $"+str(unit_cost(0,kind)),145,queue_unit.bind(kind,0))
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		unit_buttons[kind]=b
	build_row=HBoxContainer.new();build_row.add_theme_constant_override("separation",6);col.add_child(build_row)
	for kind in BUILD_ORDER:
		var st:Dictionary=BS[kind]
		var name:String=["BARRACKS","FACTORY","AIRFIELD","POWER","SUPPLY","DEFENSE","AIR DEF"][BUILD_ORDER.find(kind)]
		var b:=action(build_row,name+" $"+str(st["cost"]),141,choose_build.bind(kind))
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL;build_buttons[kind]=b
	build_row.hide()
	var place_row:=HBoxContainer.new();col.add_child(place_row);place_row.add_theme_constant_override("separation",8)
	confirm_button=action(place_row,"CONFIRM BUILD",175,confirm_build)
	cancel_button=action(place_row,"CANCEL",105,cancel_build)
	confirm_button.hide();cancel_button.hide()
	# The rows above remain compact on a 720p landscape canvas.
	place_row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	refresh_hud()

func show_tab(build: bool) -> void:
	cancel_build()
	army_row.visible=not build;build_row.visible=build
	update_status("Choose a structure, tap terrain, then confirm." if build else "Choose a unit to queue production.")

func toggle_pause() -> void:
	if battle_ended:return
	battle_paused=not battle_paused
	if battle_paused:
		pause_panel=panel(ui)
		pause_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		pause_panel.offset_left=-180;pause_panel.offset_right=180;pause_panel.offset_top=-135;pause_panel.offset_bottom=135
		var m:=margin(pause_panel,18);var c:=VBoxContainer.new();m.add_child(c);c.add_theme_constant_override("separation",12)
		var h:=label(c,"PAUSED",30,ALLIED);h.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		action(c,"RESUME",270,toggle_pause)
		action(c,"MAIN MENU",270,restart)
	else:
		pause_panel.queue_free()

func update_status(value: String) -> void:
	if status:status.text=value

func player_can_afford(amount: int) -> bool:
	return unlimited or credits>=amount

func spend(team: int, amount: int) -> bool:
	if team==0:
		if not player_can_afford(amount):return false
		if not unlimited:credits-=amount
	else:
		if enemy_credits<amount:return false
		enemy_credits-=amount
	return true

func unit_cost(team: int, kind: String) -> int:
	var faction:=player_faction if team==0 else enemy_faction
	var cost:int=US[kind]["cost"]
	if faction==0 and kind=="infantry":cost=int(cost*0.90)
	if faction==2 and kind=="aircraft":cost=int(cost*0.91)
	return cost

func alive_building(team: int, role: String) -> Fighter:
	for b in buildings:
		if b.alive and b.team==team and b.role==role and b.construction<=0:return b
	return null

func count_building(team: int, role: String) -> int:
	var n:=0
	for b in buildings:
		if b.alive and b.team==team and b.role==role:n+=1
	return n

func living_units(team: int) -> int:
	var n:=0
	for f in units:
		if f.alive and f.team==team:n+=1
	return n

func queue_count(team: int) -> int:
	var n:=0
	for q in build_orders:
		if q["team"]==team:n+=1
	return n

func refresh_hud() -> void:
	if money_label==null:return
	money_label.text=("$ ∞" if unlimited else "$ "+str(credits))+"   /   "+str(living_units(0))+"/16"
	enemy_label.text=FACTIONS[enemy_faction]+" AI  •  "+str(living_units(1))+" units"
	select_button.disabled=battle_ended or living_units(0)==0
	for kind in unit_buttons:
		var stats:Dictionary=US[kind]
		unit_buttons[kind].disabled=battle_ended or not player_can_afford(unit_cost(0,kind)) or alive_building(0,str(stats["producer"]))==null or queue_count(0)>=5 or living_units(0)+queue_count(0)>=16
	for kind in build_buttons:
		build_buttons[kind].disabled=battle_ended or not player_can_afford(int(BS[kind]["cost"])) or count_building(0,str(BS[kind]["role"]))>=4
	if confirm_button:confirm_button.disabled=not placement_valid or battle_ended
	if queue_label:
		var player_queue: Array[Dictionary]=[]
		for q in build_orders:
			if q["team"]==0:player_queue.append(q)
		queue_label.text=("Queue "+str(player_queue.size())+"  •  "+str(US[player_queue[0]["kind"]]["name"])+" "+str(ceili(player_queue[0]["left"]))+"s") if not player_queue.is_empty() else "Production ready"

func make_ring(radius: float, color: Color) -> MeshInstance3D:
	var ring:=MeshInstance3D.new()
	var shape:=TorusMesh.new()
	shape.inner_radius=maxf(0.1,radius-0.10);shape.outer_radius=radius;shape.rings=32;shape.ring_segments=6
	var m:=StandardMaterial3D.new();m.albedo_color=color;m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.mesh=shape;ring.material_override=m;ring.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return ring

func register_base(base_node: Node3D, team: int) -> void:
	paint_faction(base_node,team,true)
	for kind in ["command","power","supply"]:
		var b:=base_node.find_child(str(BS[kind]["proto"]),true,false) as Node3D
		if b==null:push_error("Missing "+kind);continue
		var f:=register_building(kind,b,team,false)
		if kind=="command":
			if team==0:player_command=f
			else:enemy_command=f

func register_building(kind: String, model: Node3D, team: int, constructing: bool) -> Fighter:
	var f:=Fighter.new()
	var stats:Dictionary=BS[kind]
	f.node=model;f.model=model;f.team=team;f.kind=kind;f.is_building=true;f.role=str(stats["role"])
	f.radius=maxf(stats["half"].x,stats["half"].y)
	f.max_health=float(stats["hp"]);f.health=f.max_health
	if constructing:
		f.construction=float(stats["time"]);f.construction_total=f.construction
		f.health=f.max_health*0.20
		var original:=model.scale
		model.scale=Vector3(original.x,0.08,original.z)
		create_tween().tween_property(model,"scale",original,f.construction)
	if kind=="defense" or kind=="aa":
		f.can_air=kind=="aa";f.fire_range=25.0 if kind=="aa" else 18.0;f.damage=47.0 if kind=="aa" else 25.0;f.reload=1.65
		f.turret=model.find_child("Turret",true,false) as Node3D
	f.health_bar=make_health_bar(f,true)
	buildings.append(f)
	return f

func spawn_building(kind:String, at:Vector3, team:int, constructing:bool=true) -> Fighter:
	var proto:Node3D=build_prototypes[kind]
	var model:=proto.duplicate() as Node3D
	add_child(model)
	model.position=at
	model.rotation=Vector3(0,PI if team==1 else 0,0)
	model.scale=Vector3.ONE
	model.show()
	paint_faction(model,team,true)
	var f:=register_building(kind,model,team,constructing)
	if constructing:
		rebuild_navigation()
		flash(at+Vector3.UP*0.3,0.85,false,false)
	return f

func spawn_unit(kind:String, at:Vector3, team:int) -> Fighter:
	var stats:Dictionary=US[kind]
	var f:=Fighter.new()
	var faction:=player_faction if team==0 else enemy_faction
	f.kind=kind;f.team=team;f.aircraft=bool(stats["air"]);f.can_air=bool(stats["aa"])
	f.radius=float(stats["radius"]);f.max_health=float(stats["hp"])
	if faction==1 and (kind=="tank" or kind=="apc"):f.max_health*=1.12
	f.health=f.max_health;f.fire_range=float(stats["range"]);f.damage=float(stats["damage"])
	if faction==2 and kind=="aircraft":f.damage*=1.10
	f.reload=float(stats["reload"]);f.move_speed=float(stats["speed"]);f.arc=float(stats["arc"]);f.splash=float(stats["splash"])
	f.node=Node3D.new()
	f.node.name=("Allied" if team==0 else "Hostile")+str(stats["name"])+str(units.size()+1)
	add_child(f.node)
	f.node.position=Vector3(at.x,7.5,at.z) if f.aircraft else open_spawn(at,f.radius)
	f.node.rotation.y=-PI*0.5 if team==0 else PI*0.5
	f.goal=f.node.position
	f.orbit_angle=rng.randf_range(0,TAU)
	var proto:Node3D=unit_prototypes[kind]
	f.model=proto.duplicate() as Node3D
	f.node.add_child(f.model);f.model.position=Vector3.ZERO;f.model.rotation=Vector3.ZERO;f.model.show()
	f.turret=f.model.find_child("Turret",true,false) as Node3D
	paint_faction(f.model,team)
	f.ring=make_ring(f.radius+0.55,ALLIED if team==0 else HOSTILE)
	f.node.add_child(f.ring);f.ring.position.y=-7.42 if f.aircraft else 0.08;f.ring.visible=team==1
	f.health_bar=make_health_bar(f)
	f.cooldown=rng.randf_range(0.3,1.0)
	units.append(f)
	return f

func make_health_bar(f:Fighter,large:bool=false) -> ProgressBar:
	var b:=ProgressBar.new();b.show_percentage=false;b.mouse_filter=Control.MOUSE_FILTER_IGNORE
	b.custom_minimum_size=Vector2(76,7) if large else Vector2(43,5)
	b.size=b.custom_minimum_size;b.max_value=f.max_health;b.value=f.health
	b.add_theme_stylebox_override("background",panel_style(Color("#171b18e8"),Color("#1f281c"),0))
	b.add_theme_stylebox_override("fill",panel_style(ALLIED if f.team==0 else HOSTILE,Color.TRANSPARENT,0))
	bars_ui.add_child(b)
	return b

func update_bars() -> void:
	var view_size:=get_viewport().get_visible_rect().size
	var list:Array[Fighter]=[];list.append_array(units);list.append_array(buildings)
	for f in list:
		var bar:=f.health_bar
		if not f.alive:bar.hide();continue
		var height:=4.4 if f.is_building else (1.2 if f.aircraft else (1.9 if f.kind=="infantry" else 2.5))
		if f.role=="COMMAND":height=6.3
		if f.role=="AIRFIELD":height=2.5
		var at:=f.node.global_position+Vector3(0,height,0)
		var p:=camera.unproject_position(at)
		bar.visible=not camera.is_position_behind(at) and p.x>5 and p.x<view_size.x-5 and p.y>68 and p.y<view_size.y-150
		bar.position=p-Vector2(bar.size.x*0.5,0)
		bar.value=f.health

func grid_id(at:Vector3) -> Vector2i:
	return Vector2i(clampi(roundi(at.x/CELL),-GRID_HALF,GRID_HALF),clampi(roundi(at.z/CELL),-GRID_HALF,GRID_HALF))

func rebuild_navigation() -> void:
	nav.clear();nav.region=Rect2i(-GRID_HALF,-GRID_HALF,GRID_HALF*2+1,GRID_HALF*2+1);nav.cell_size=Vector2(CELL,CELL)
	nav.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES;nav.update()
	for b in buildings:
		if not b.alive:continue
		var pos:=b.node.global_position
		var half:Vector2=BS[b.kind]["half"]
		var lo:=grid_id(pos-Vector3(half.x+CELL,0,half.y+CELL))
		var hi:=grid_id(pos+Vector3(half.x+CELL,0,half.y+CELL))
		for x in range(lo.x,hi.x+1):
			for z in range(lo.y,hi.y+1):
				if absf(float(x)*CELL-pos.x)<half.x and absf(float(z)*CELL-pos.z)<half.y:
					nav.set_point_solid(Vector2i(x,z),true)

func free_cell(at:Vector3) -> Vector2i:
	var id:=grid_id(at)
	if not nav.is_point_solid(id):return id
	var best:=id;var best_distance:=INF
	for dx in range(-6,7):
		for dz in range(-6,7):
			var cell:=id+Vector2i(dx,dz)
			if nav.region.has_point(cell) and not nav.is_point_solid(cell):
				var d:=Vector2(dx,dz).length_squared()
				if d<best_distance:best=cell;best_distance=d
	return best

func open_spawn(at:Vector3, radius:float) -> Vector3:
	for r in range(0,7):
		for dx in range(-r,r+1):
			for dz in range(-r,r+1):
				if maxi(absi(dx),absi(dz))!=r:continue
				var spot:=at+Vector3(float(dx)*4.2,0,float(dz)*4.2)
				if absf(spot.x)>BOUND or absf(spot.z)>BOUND or nav.is_point_solid(grid_id(spot)):continue
				var free:=true
				for f in units:
					if f.alive and not f.aircraft and flat_distance(f.node.position,spot)<f.radius+radius+0.5:
						free=false;break
				if free:return spot
	var id:=free_cell(at)
	return Vector3(id.x*CELL,0,id.y*CELL)

func set_goal(f:Fighter, at:Vector3) -> void:
	if f.is_building:return
	if f.aircraft:
		f.goal=Vector3(clampf(at.x,-BOUND,BOUND),7.5,clampf(at.z,-BOUND,BOUND));f.path.clear();f.waypoint=0
		return
	var target:=free_cell(at);var start:=free_cell(f.node.position)
	f.goal=Vector3(target.x*CELL,0,target.y*CELL);f.path.clear();f.waypoint=0
	if nav.is_point_solid(start) or nav.is_point_solid(target):return
	var cells:=nav.get_id_path(start,target)
	for i in range(1,cells.size()):
		f.path.append(Vector3(cells[i].x*CELL,0,cells[i].y*CELL))
	if f.path.is_empty():f.path.append(f.goal)

func flat_distance(a:Vector3,b:Vector3) -> float:
	return Vector2(a.x-b.x,a.z-b.z).length()

func move_unit(f:Fighter,delta:float) -> void:
	if f.is_building:return
	if f.aircraft:
		var at:=f.goal
		if flat_distance(f.node.position,at)<8.0:
			f.orbit_angle+=delta*1.15
			at=f.goal+Vector3(cos(f.orbit_angle)*5.8,0,sin(f.orbit_angle)*5.8)
		var dir:=at-f.node.position;dir.y=0
		if dir.length()>0.15:
			f.node.position=f.node.position.move_toward(at,f.move_speed*delta)
			f.node.rotation.y=lerp_angle(f.node.rotation.y,atan2(-dir.x,-dir.z),minf(delta*4.6,1.0))
			f.model.rotation.z=lerpf(f.model.rotation.z,0.12*sin(f.orbit_angle),minf(delta*4,1))
			f.dust_timer-=delta
			if f.dust_timer<=0 and fx_count<60:
				f.dust_timer=0.24
				puff(f.node.global_transform*Vector3(0,0,2.38),Color("#d5d3c94b"),0.35,0.8,Vector3(0,0.3,0),0.95,true)
		return
	if f.waypoint>=f.path.size():return
	var at:=f.path[f.waypoint];var dir:=at-f.node.position
	if dir.length()<0.23:f.waypoint+=1;return
	var direction:=dir.normalized();var separation:=Vector3.ZERO
	for other in units:
		if other==f or not other.alive or other.aircraft:continue
		var apart:=f.node.position-other.node.position;var d:=apart.length()
		var minimum:=f.radius+other.radius+0.28
		if d>0.01 and d<minimum:separation+=apart.normalized()*(minimum-d)*0.8
	var steer:=(direction+separation).normalized()
	if steer.length_squared()<0.001:steer=direction
	var step:=minf(f.move_speed*delta,dir.length())
	var next:=f.node.position+steer*step
	if nav.is_point_solid(grid_id(next)):next=f.node.position+direction*step
	if not nav.is_point_solid(grid_id(next)):f.node.position=next
	f.node.rotation.y=lerp_angle(f.node.rotation.y,atan2(-steer.x,-steer.z),minf(delta*6.5,1))
	if f.kind=="infantry":
		f.model.position.y=sin(elapsed*17.0)*0.045
	else:
		f.dust_timer-=delta
		if f.dust_timer<=0 and fx_count<65:
			f.dust_timer=0.34
			var behind:=f.node.global_transform*Vector3(0,0.17,1.3)
			puff(behind,Color("#c4af8a66"),0.8,0.95,Vector3(0.1,0.7,0.15),1.9,true)
	if f.node.position.distance_to(at)<0.25:f.waypoint+=1

func queue_unit(kind:String,team:int) -> void:
	if battle_ended or not battle_started:return
	var stats:Dictionary=US[kind]
	var building:=alive_building(team,str(stats["producer"]))
	var limit:int=16 if team==0 else ([9,13,16][difficulty])
	if building==null or queue_count(team)>=(5 if team==0 else 3) or living_units(team)+queue_count(team)>=limit:return
	if not spend(team,unit_cost(team,kind)):return
	var duration:float=stats["build"]
	if alive_building(team,"POWER")==null:duration*=1.75
	build_orders.append({"kind":kind,"team":team,"producer":building,"left":duration})
	if team==0:update_status(str(stats["name"])+" queued for production")
	refresh_hud()

func update_production(delta:float) -> void:
	var busy:Dictionary={}
	var completed:Array[Dictionary]=[]
	for q in build_orders:
		var producer:Fighter=q["producer"]
		if not producer.alive:
			completed.append(q);continue
		# Each factory, barracks or airfield works through its own queue.
		if busy.has(producer):continue
		busy[producer]=true
		q["left"]=float(q["left"])-delta
		if q["left"]<=0:
			var team:int=q["team"]
			var pos:=producer.node.global_position+Vector3(0,0,8.6 if team==0 else -8.6)
			var f:=spawn_unit(str(q["kind"]),pos,team)
			if team==0:update_status(str(US[f.kind]["name"])+" ready")
			completed.append(q)
	if not completed.is_empty():
		for q in completed:build_orders.erase(q)
		refresh_hud()

func valid_construction(kind:String,at:Vector3,team:int) -> bool:
	var c:=player_command if team==0 else enemy_command
	if c==null or not c.alive or flat_distance(c.node.global_position,at)>31 or absf(at.x)>BOUND-7 or absf(at.z)>BOUND-7:return false
	var half:Vector2=BS[kind]["half"]
	for b in buildings:
		if not b.alive:continue
		var other:Vector2=BS[b.kind]["half"]
		var p:=b.node.global_position
		if absf(p.x-at.x)<half.x+other.x+0.55 and absf(p.z-at.z)<half.y+other.y+0.55:return false
	for u in units:
		if u.alive and not u.aircraft and absf(u.node.position.x-at.x)<half.x+u.radius and absf(u.node.position.z-at.z)<half.y+u.radius:return false
	return true

func choose_build(kind:String) -> void:
	if battle_ended or battle_paused:return
	cancel_build()
	placement_kind=kind
	var p:Node3D=build_prototypes[kind]
	preview_node=p.duplicate() as Node3D;add_child(preview_node);preview_node.show();preview_node.scale=Vector3.ONE
	preview_mat=StandardMaterial3D.new();preview_mat.albedo_color=Color("#88d99b77")
	preview_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;preview_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	for obj in preview_node.find_children("*","MeshInstance3D",true,false):
		var m:=obj as MeshInstance3D
		m.material_override=preview_mat;m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	army_row.hide();build_row.hide();confirm_button.show();cancel_button.show()
	update_placement(focus)
	update_status("Place "+str(BS[kind]["name"])+": tap terrain, then CONFIRM")

func update_placement(at:Vector3) -> void:
	if placement_kind.is_empty() or not is_instance_valid(preview_node):return
	placement_point=Vector3(roundf(at.x/CELL)*CELL,0,roundf(at.z/CELL)*CELL)
	preview_node.position=placement_point
	placement_valid=valid_construction(placement_kind,placement_point,0) and player_can_afford(int(BS[placement_kind]["cost"]))
	preview_mat.albedo_color=Color("#77e8a388") if placement_valid else Color("#f16c6088")
	confirm_button.disabled=not placement_valid

func confirm_build() -> void:
	if placement_kind.is_empty() or not valid_construction(placement_kind,placement_point,0):return
	var kind:=placement_kind
	if not spend(0,int(BS[kind]["cost"])):return
	spawn_building(kind,placement_point,0,true)
	cancel_build()
	update_status("Constructing "+str(BS[kind]["name"]))
	refresh_hud()

func cancel_build() -> void:
	var had_placement:=not placement_kind.is_empty()
	if is_instance_valid(preview_node):preview_node.queue_free()
	preview_node=null;placement_kind="";placement_valid=false
	if confirm_button:confirm_button.hide();cancel_button.hide()
	if had_placement and build_row:build_row.show()

func update_construction(delta:float) -> void:
	for f in buildings:
		if not f.alive or f.construction<=0:continue
		f.construction=maxf(f.construction-delta,0)
		f.health=minf(f.max_health,f.health+f.max_health*0.80*delta/f.construction_total)
		if f.construction==0:
			if f.team==0:update_status(str(BS[f.kind]["name"])+" complete")
			refresh_hud()

func can_target(f:Fighter,other:Fighter) -> bool:
	return other.alive and other.team!=f.team and (not other.aircraft or f.can_air) and (other.aircraft or (f.kind!="aa" and f.kind!="mobileaa"))

func closest_foe(f:Fighter,limit:float=INF,include_buildings:bool=true) -> Fighter:
	var best:Fighter
	var distance:=limit
	for other in units:
		if not can_target(f,other):continue
		var d:=flat_distance(f.node.global_position,other.node.global_position)
		if d<distance:best=other;distance=d
	if include_buildings:
		for other in buildings:
			if not can_target(f,other):continue
			var d:=flat_distance(f.node.global_position,other.node.global_position)-other.radius*0.25
			if d<distance:best=other;distance=d
	return best

func fight_unit(f:Fighter,delta:float) -> void:
	f.cooldown-=delta;f.repath-=delta
	if f.attack!=null and not can_target(f,f.attack):f.attack=null
	if f.team==1 and elapsed>float([30,20,12][difficulty]) and f.repath<=0:
		f.attack=closest_foe(f,70.0 if f.kind=="mobileaa" else 26.0,false)
		if f.attack==null and player_command!=null and player_command.alive:
			if f.kind=="mobileaa":
				set_goal(f,player_command.node.global_position+Vector3(14,0,-5));f.repath=2.0
			else:f.attack=player_command
	var victim:=f.attack
	if victim==null:victim=closest_foe(f,f.fire_range)
	if victim==null:
		move_unit(f,delta)
		if f.turret:f.turret.rotation.y=lerp_angle(f.turret.rotation.y,0,minf(delta*3.0,1))
		return
	var to:=victim.node.global_position-f.node.global_position;to.y=0
	var range_limit:float=f.fire_range+(victim.radius*0.22 if victim.is_building else 0)
	if to.length()>range_limit and f.attack==victim:
		if f.repath<=0:
			var stand:Vector3=victim.node.global_position-to.normalized()*(range_limit-2.4)
			set_goal(f,stand);f.repath=1.05
		move_unit(f,delta)
		return
	if f.aircraft:
		if f.attack!=null and f.repath<=0:
			set_goal(f,victim.node.global_position)
			f.repath=1.1
		move_unit(f,delta)
	elif f.attack!=null:
		f.path.clear();f.waypoint=0
	elif f.ordered_move:
		move_unit(f,delta)
	var desired:=atan2(-to.x,-to.z)-f.node.global_rotation.y
	if f.turret!=null:
		f.turret.rotation.y=lerp_angle(f.turret.rotation.y,desired,minf(delta*9.0,1.0))
		if f.cooldown<=0 and absf(angle_difference(f.turret.rotation.y,desired))<0.36:
			fire(f,victim)
	elif f.aircraft:
		if f.cooldown<=0:fire(f,victim)
	else:
		if f.attack!=null or not f.ordered_move:
			f.node.rotation.y=lerp_angle(f.node.rotation.y,atan2(-to.x,-to.z),minf(delta*8.0,1))
		if f.cooldown<=0:fire(f,victim)

func fight_defense(f:Fighter,delta:float) -> void:
	if (f.kind!="defense" and f.kind!="aa") or not f.alive or f.construction>0:return
	f.cooldown-=delta
	var victim:=closest_foe(f,f.fire_range)
	if victim==null:return
	var d:=victim.node.global_position-f.node.global_position
	var desired:=atan2(-d.x,-d.z)-f.node.global_rotation.y
	if f.turret:
		f.turret.rotation.y=lerp_angle(f.turret.rotation.y,desired,minf(delta*7,1))
	if f.cooldown<=0:fire(f,victim)

func fire(f:Fighter,victim:Fighter) -> void:
	f.cooldown=f.reload
	var muzzle:=Vector3(0,2.15,-1.45) if f.kind=="aa" else Vector3(0,1.35,-1.65)
	var cue:="burst"
	if not f.is_building:
		muzzle=US[f.kind]["muzzle"]
		cue=str(US[f.kind]["cue"])
	var start:Vector3=f.node.global_transform*muzzle
	if f.turret!=null:start=f.turret.global_transform*muzzle
	var p:=Projectile.new()
	p.target=victim;p.team=f.team;p.damage=f.damage;p.splash=f.splash;p.start=start;p.arc=f.arc
	if victim.aircraft:p.arc=0
	var dist:=start.distance_to(victim.node.global_position)
	p.duration=clampf(dist/(24.0 if f.arc>0 else 43.0),0.16,1.25)
	p.node=MeshInstance3D.new();p.node.mesh=shot_mesh;p.node.material_override=shot_mat
	p.node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p.node);p.node.global_position=start
	p.node.scale=Vector3(0.9,0.9,2.5) if f.kind=="infantry" or f.kind=="apc" else Vector3(1.3,1.3,3.4)
	projectiles.append(p)
	var scale_factor:=0.52 if f.kind=="infantry" else 0.76
	puff(start,Color("#fff2a6ee"),scale_factor,0.13,Vector3.ZERO,scale_factor*2.4,false)
	puff(start,Color("#db8230b0"),scale_factor,0.22,Vector3.UP*0.14,scale_factor*2.0,false)
	if f.arc>0 or f.kind=="tank":
		puff(start,Color("#a29885a0"),0.65,0.7,Vector3.UP*0.7,1.6,true)
	play_sound(cue,start,-6.0 if f.kind=="infantry" else -2.0)

func update_projectiles(delta:float) -> void:
	for i in range(projectiles.size()-1,-1,-1):
		var p:=projectiles[i]
		if p.target==null or not p.target.alive:
			p.node.queue_free();projectiles.remove_at(i);continue
		p.progress=minf(p.progress+delta/p.duration,1.0)
		var aim:=p.target.node.global_position+Vector3(0,1.5 if p.target.is_building else (0 if p.target.aircraft else 0.85),0)
		var pos:=p.start.lerp(aim,p.progress)+Vector3.UP*sin(p.progress*PI)*p.arc
		var diff:=pos-p.node.position
		if diff.length()>0.05 and absf(diff.normalized().dot(Vector3.UP))<0.98:
			p.node.look_at(pos,Vector3.UP)
		p.node.position=pos
		if p.arc>0 and fx_count<80 and rng.randf()<delta*15:
			puff(pos,Color("#c4bbaa99"),0.35,0.6,Vector3.UP*0.32,0.9,true)
		if p.progress>=1:
			var amount:=p.damage
			if p.target.is_building and p.arc>4:amount*=1.25
			flash(aim,1.05 if p.splash>0 else 0.65,false,true)
			damage(p.target,amount)
			if p.splash>0:
				for other in units:
					if other!=p.target and other.alive and other.team!=p.team and not other.aircraft and flat_distance(other.node.position,aim)<p.splash:
						damage(other,amount*0.45)
			p.node.queue_free();projectiles.remove_at(i)

func play_sound(cue:String, at:Vector3, volume:float=0.0) -> void:
	if not audio_streams.has(cue) or active_audio>=14 or flat_distance(at,focus)>65:return
	var player:=AudioStreamPlayer3D.new()
	player.stream=audio_streams[cue];player.unit_size=66.0;player.max_distance=180.0
	player.volume_db=volume-5.0
	player.pitch_scale=rng.randf_range(0.90,1.08)
	add_child(player);player.position=at
	active_audio+=1
	player.finished.connect(clean_sound.bind(player));player.play()

func clean_sound(player:AudioStreamPlayer3D)->void:
	active_audio=maxi(0,active_audio-1)
	player.queue_free()

func puff(at:Vector3,color:Color,size:float,duration:float,drift:Vector3,final_size:float,rough:bool=true)->void:
	if fx_count>=110:return
	fx_count+=1
	var mesh:=MeshInstance3D.new();mesh.mesh=puff_mesh
	var m:=StandardMaterial3D.new();m.albedo_color=color;m.albedo_texture=smoke_tex if rough else soft_tex
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;m.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED;m.cull_mode=BaseMaterial3D.CULL_DISABLED
	mesh.material_override=m;mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh);mesh.position=at;mesh.scale=Vector3.ONE*size
	var tween:=create_tween();tween.set_parallel(true)
	tween.tween_property(mesh,"position",at+drift,duration)
	tween.tween_property(mesh,"scale",Vector3.ONE*final_size,duration)
	tween.tween_property(m,"albedo_color",Color(color.r,color.g,color.b,0),duration)
	tween.chain().tween_callback(clean_puff.bind(mesh))

func clean_puff(mesh:MeshInstance3D)->void:
	fx_count=maxi(fx_count-1,0);mesh.queue_free()

func flash(at:Vector3,size:float,destroyed:bool,sound:bool=true)->void:
	puff(at,Color("#fff3b8ff"),size*0.75,0.20,Vector3.UP*0.24,size*2.2,false)
	puff(at,Color("#f47d20db"),size*1.1,0.43,Vector3.UP*0.65,size*3.2,false)
	var count:=9 if destroyed else 3
	for i in range(count):
		var drift:=Vector3(rng.randf_range(-1.5,1.5),rng.randf_range(1.3,3.5),rng.randf_range(-1.5,1.5))
		puff(at+drift*0.15,Color("#39342dc5"),size*0.82,2.9 if destroyed else 1.25,drift,size*3.0,true)
	for i in range(4 if destroyed else 2):
		var drift:=Vector3(rng.randf_range(-3.0,3.0),0.35,rng.randf_range(-3.0,3.0))
		puff(Vector3(at.x,0.28,at.z),Color("#ad977477"),size,1.5,drift,size*3.4,true)
	if sound:play_sound("impact",at,-1.0 if destroyed else -9.0)

func scorch(at:Vector3,radius:float) -> void:
	var mesh:=MeshInstance3D.new();var q:=QuadMesh.new();q.size=Vector2(radius*2,radius*2);mesh.mesh=q
	var m:=StandardMaterial3D.new();m.albedo_texture=smoke_tex;m.albedo_color=Color("#292316ad");m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;m.cull_mode=BaseMaterial3D.CULL_DISABLED
	mesh.material_override=m;mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh);mesh.position=Vector3(at.x,0.065,at.z);mesh.rotation.x=-PI/2
	scorch_marks.append(mesh)
	if scorch_marks.size()>22:
		scorch_marks[0].queue_free();scorch_marks.remove_at(0)

func damage(f:Fighter,amount:float)->void:
	if not f.alive:return
	f.health=maxf(f.health-amount,0);f.health_bar.value=f.health
	if f.health<=0:destroy(f)

func destroy(f:Fighter)->void:
	f.alive=false;f.health_bar.hide();selected.erase(f)
	var at:=f.node.global_position
	flash(at+Vector3.UP,2.65 if f.is_building else 1.45,true,true)
	scorch(at,3.4 if f.is_building else 1.75)
	if f.ring:f.ring.hide()
	if f.is_building:
		f.node.hide();make_debris(at,f.radius);rebuild_navigation()
	else:
		if f.aircraft:
			create_tween().tween_property(f.node,"position",Vector3(at.x+2,0.4,at.z+1),0.7)
		for obj in f.model.find_children("*","MeshInstance3D",true,false):
			var mesh_node:=obj as MeshInstance3D
			for i in range(mesh_node.mesh.get_surface_count()):
				var src:=mesh_node.get_active_material(i) as StandardMaterial3D
				if src:
					var wreck:=src.duplicate() as StandardMaterial3D
					wreck.albedo_color=src.albedo_color*Color(0.25,0.22,0.20)
					mesh_node.set_surface_override_material(i,wreck)
		f.model.rotation.z=0.12
		get_tree().create_timer(12.0).timeout.connect(cleanup_wreck.bind(f))
	if f.team==1 and not unlimited:credits+=220 if f.is_building else 85
	elif f.team==0:enemy_credits+=220 if f.is_building else 85
	refresh_hud()
	if enemy_command!=null and not enemy_command.alive:end_battle(true)
	elif player_command!=null and not player_command.alive:end_battle(false)

func cleanup_wreck(f:Fighter)->void:
	if not f.alive:
		units.erase(f);f.health_bar.queue_free();f.node.queue_free()

func make_debris(at:Vector3,radius:float)->void:
	var mat:=StandardMaterial3D.new();mat.albedo_color=Color("#5c594c");mat.roughness=0.98
	for i in range(13):
		var mesh:=MeshInstance3D.new();var cube:=BoxMesh.new()
		cube.size=Vector3(rng.randf_range(0.5,1.5),rng.randf_range(0.25,0.6),rng.randf_range(0.5,1.5))
		mesh.mesh=cube;mesh.material_override=mat
		add_child(mesh);mesh.position=at+Vector3(rng.randf_range(-radius,radius),0.24,rng.randf_range(-radius,radius))
		mesh.rotation=Vector3(0.2,rng.randf_range(-PI,PI),0.15)
		get_tree().create_timer(30.0).timeout.connect(mesh.queue_free)

func enemy_strategy()->void:
	if enemy_command==null or not enemy_command.alive:return
	# Rebuild production that the player destroyed, or invest in power and reserves.
	var choices:Array[String]=["factory","barracks","airfield","power","supply"]
	if count_building(1,"AIRDEF")<1:choices.append("aa")
	if count_building(1,"DEFENSE")<2:choices.append("defense")
	for kind in choices:
		if kind!="defense" and count_building(1,str(BS[kind]["role"]))>0:continue
		if enemy_credits<int(BS[kind]["cost"]):continue
		for i in range(16):
			var angle:=rng.randf_range(0,TAU)
			var distance:=rng.randf_range(12,26)
			var point:=enemy_command.node.global_position+Vector3(cos(angle)*distance,0,sin(angle)*distance)
			point=Vector3(roundf(point.x/CELL)*CELL,0,roundf(point.z/CELL)*CELL)
			if valid_construction(kind,point,1) and spend(1,int(BS[kind]["cost"])):
				spawn_building(kind,point,1,true);return

func enemy_production()->void:
	if enemy_command==null or not enemy_command.alive:return
	var choices:=UNIT_ORDER.duplicate()
	# Infantry and APCs refill the army cheaply; artillery and air support appear as cash permits.
	if elapsed<44:choices.erase("aircraft")
	var first:=rng.randi_range(0,choices.size()-1)
	for i in range(choices.size()):
		var kind:String=choices[(first+i)%choices.size()]
		if enemy_credits>=unit_cost(1,kind) and alive_building(1,str(US[kind]["producer"]))!=null:
			queue_unit(kind,1);return

func collect_income()->void:
	var p:=count_building(0,"SUPPLY")
	var e:=count_building(1,"SUPPLY")
	if not unlimited:credits+=int(p*(150 if player_faction==0 else 130))
	enemy_credits+=int(e*([100,130,175][difficulty]+(20 if enemy_faction==0 else 0)))
	refresh_hud()

func focus_base(team:int) -> void:
	var c:=player_command if team==0 else enemy_command
	if c!=null:
		focus=c.node.global_position+Vector3(0,0,3)
		update_camera()

func update_camera()->void:
	camera.position=focus+Vector3(39,42,49)
	camera.look_at(focus,Vector3.UP)

func zoom(amount:float)->void:
	camera.size=clampf(camera.size+amount,14,55)

func ground_at(pixel:Vector2)->Vector3:
	var origin:=camera.project_ray_origin(pixel)
	var direction:=camera.project_ray_normal(pixel)
	return origin+direction*(-origin.y/direction.y)

func _unhandled_input(event:InputEvent)->void:
	if not battle_started or battle_paused or battle_ended or camera==null:return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed:
			pressing=true;dragging=false;press_position=event.position
		else:
			if pressing and not dragging:tap(event.position)
			pressing=false
	elif event is InputEventMouseMotion and pressing:
		if event.position.distance_to(press_position)>12:dragging=true
		if dragging:
			focus+=ground_at(event.position-event.relative)-ground_at(event.position)
			focus.x=clampf(focus.x,-68,68);focus.z=clampf(focus.z,-68,68);update_camera()

func select_units(list:Array[Fighter])->void:
	selected.clear()
	for f in list:
		if f.alive and f.team==0:selected.append(f)
	for f in units:
		if f.team==0 and f.alive:f.ring.visible=selected.has(f)
	if destination:destination.hide()
	update_status(str(selected.size())+" units selected  •  tap terrain or enemy")

func select_all()->void:
	if battle_paused:return
	select_units(units)

func tap(pixel:Vector2)->void:
	if not placement_kind.is_empty():
		update_placement(ground_at(pixel));return
	var nearest:Fighter
	var distance:=INF
	var scale_factor:=get_viewport().get_visible_rect().size.y/camera.size
	for f in units:
		if not f.alive:continue
		var offset:=0.0 if f.aircraft else 0.8
		var screen:=camera.unproject_position(f.node.global_position+Vector3(0,offset,0))
		var d:=pixel.distance_to(screen)
		if d<maxf(24.0,f.radius*scale_factor+8) and d<distance:
			nearest=f;distance=d
	if nearest!=null:
		if nearest.team==0:
			var one:Array[Fighter]=[nearest];select_units(one)
		else:order_attack(nearest)
		return
	var picked:Fighter;distance=INF
	for f in buildings:
		if not f.alive:continue
		var screen:=camera.unproject_position(f.node.global_position+Vector3(0,1.5,0))
		var d:=pixel.distance_to(screen)
		if d<f.radius*scale_factor and d<distance:picked=f;distance=d
	if picked!=null:
		if picked.team==1:order_attack(picked)
		else:update_status(str(BS[picked.kind]["name"])+"  •  "+str(roundi(picked.health))+"/"+str(roundi(picked.max_health))+" HP")
		return
	if selected.is_empty():update_status("Select your army first");return
	order_move(ground_at(pixel))

func order_attack(victim:Fighter)->void:
	if selected.is_empty():update_status("Select your army first");return
	var count:=0
	for f in selected:
		if can_target(f,victim):
			f.attack=victim;f.ordered_move=false;f.repath=0;count+=1
		elif f.kind=="mobileaa" and not victim.aircraft:
			f.attack=null;f.ordered_move=true
			var offset:=victim.node.global_position-f.node.position
			offset.y=0
			set_goal(f,victim.node.global_position-offset.normalized()*12.0)
	if destination:destination.hide()
	update_status("Attack ordered  •  "+str(count)+" units" if count>0 else "Use mobile AA, rockets or aircraft against planes")

func order_move(point:Vector3)->void:
	if selected.is_empty():return
	var cols:=mini(4,selected.size());var rows:=ceili(float(selected.size())/float(cols))
	var width:=float(cols-1)*4.8;var depth:=float(rows-1)*4.8
	point.x=clampf(point.x,-BOUND+width*0.5,BOUND-width*0.5)
	point.z=clampf(point.z,-BOUND+depth*0.5,BOUND-depth*0.5)
	for i in range(selected.size()):
		var offset:=Vector3(float(i%cols)*4.8-width*0.5,0,floorf(float(i)/float(cols))*4.8-depth*0.5)
		var f:=selected[i]
		f.attack=null;f.ordered_move=true;set_goal(f,point+offset)
	destination.position=point+Vector3(0,0.12,0);destination.show()
	update_status("Moving formation  •  "+str(selected.size())+" units")

func end_battle(won:bool)->void:
	if battle_ended:return
	battle_ended=true;cancel_build();refresh_hud()
	objective.text="VICTORY" if won else "COMMAND LOST";update_status("Mission complete" if won else "Mission failed")
	var result:=panel(ui);result.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	result.offset_left=-244;result.offset_right=244;result.offset_top=-126;result.offset_bottom=126
	var m:=margin(result,20);var col:=VBoxContainer.new();m.add_child(col);col.add_theme_constant_override("separation",10)
	var h:=label(col,"VICTORY" if won else "DEFEAT",38,ALLIED if won else HOSTILE);h.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var l:=label(col,"Enemy command center destroyed" if won else "Your command center was destroyed",18);l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var summary:=label(col,FACTIONS[player_faction]+"  •  "+str(int(elapsed/60))+"m "+str(int(elapsed)%60)+"s",17);summary.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	action(col,"RETURN TO MAIN MENU",410,restart)

func restart()->void:
	get_tree().reload_current_scene()

func _process(delta:float)->void:
	if not battle_started or camera==null:return
	update_bars()
	if battle_ended or battle_paused:return
	elapsed+=delta;income_timer-=delta;enemy_spawn_timer-=delta;ai_build_timer-=delta;radar_timer-=delta
	if income_timer<=0:
		income_timer=3.0;collect_income()
	if enemy_spawn_timer<=0:
		enemy_spawn_timer=[9.0,6.0,4.6][difficulty];enemy_production()
	if ai_build_timer<=0:
		ai_build_timer=20.0;enemy_strategy()
	update_production(delta);update_construction(delta)
	for f in units:
		if f.alive:fight_unit(f,delta)
	for f in buildings:
		if f.alive:fight_defense(f,delta)
	update_projectiles(delta)
	if radar_timer<=0:
		radar_timer=0.18
		if radar:radar.queue_redraw()
		refresh_hud()
	if destination!=null and destination.visible:
		var moving:=false
		for f in selected:
			if f.aircraft:
				if flat_distance(f.node.position,f.goal)>8.0:moving=true
			elif f.waypoint<f.path.size():moving=true
		if not moving:
			destination.hide();update_status(str(selected.size())+" ready for orders")
