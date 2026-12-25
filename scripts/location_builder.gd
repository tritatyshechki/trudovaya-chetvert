class_name LocationBuilder
extends Node3D

var _root_props: Node3D = null
var _stove_light: OmniLight3D = null
var _cart_sacks_node: Node3D = null
var _crane_root: Node3D = null
var _crane_trolley: Node3D = null
var _crane_cable: MeshInstance3D = null
var _crane_hook: Node3D = null
var _crane_payload: MeshInstance3D = null
var _crane_beacon: OmniLight3D = null
var _flicker_time: float = 0.0
var _mat_cache: Dictionary = {}

func get_stove_light() -> OmniLight3D:
	return _stove_light

func get_crane_parts() -> Dictionary:
	return {
		"root": _crane_root,
		"trolley": _crane_trolley,
		"cable": _crane_cable,
		"hook": _crane_hook,
		"payload": _crane_payload,
		"beacon": _crane_beacon,
	}

func set_cart_sacks_visible(show_sacks: bool) -> void:
	if _cart_sacks_node != null:
		_cart_sacks_node.visible = show_sacks

func set_crane_visible(show_crane: bool) -> void:
	if _crane_root != null:
		_crane_root.visible = show_crane

func _process(delta: float) -> void:
	_flicker_time += delta
	if _stove_light != null:
		_stove_light.light_energy = 1.9 + sin(_flicker_time * 9.0) * 0.25 + cos(_flicker_time * 15.3) * 0.12

func build_location(data: LocationData) -> void:
	if _root_props != null:
		remove_child(_root_props)
		_root_props.queue_free()
		_root_props = null
	_stove_light = null
	_cart_sacks_node = null
	_crane_root = null
	_crane_trolley = null
	_crane_cable = null
	_crane_hook = null
	_crane_payload = null
	_crane_beacon = null

	_root_props = Node3D.new()
	_root_props.name = "LocationProps"
	add_child(_root_props)

	var b: AABB = data.room_bounds
	var w: float = b.size.x
	var h: float = b.size.y
	var d: float = b.size.z

	var floor_mat: StandardMaterial3D
	var wall_mat: StandardMaterial3D
	var ceil_mat: StandardMaterial3D

	if data.prop_set == 0:
		# Спортзал
		floor_mat = _get_textured_mat("gym_parquet", Color(0.55, 0.39, 0.22), Color(0.46, 0.31, 0.16), 0.58, 128, 1)
		wall_mat = _get_textured_mat("gym_wall", Color(0.76, 0.78, 0.74), Color(0.68, 0.71, 0.67), 0.85, 128, 0)
		ceil_mat = _get_flat_mat("gym_ceil", Color(0.84, 0.84, 0.82), 0.9)
	elif data.prop_set == 1:
		# Столовая
		floor_mat = _get_textured_mat("canteen_tile", Color(0.72, 0.73, 0.70), Color(0.55, 0.58, 0.56), 0.48, 128, 2)
		wall_mat = _get_textured_mat("canteen_wall", Color(0.62, 0.77, 0.73), Color(0.82, 0.84, 0.80), 0.55, 128, 3)
		ceil_mat = _get_flat_mat("canteen_ceil", Color(0.86, 0.87, 0.85), 0.9)
	else:
		# Овощехранилище
		floor_mat = _get_textured_mat("cellar_concrete", Color(0.32, 0.33, 0.34), Color(0.24, 0.24, 0.25), 0.95, 128, 0)
		wall_mat = _get_textured_mat("cellar_wall", Color(0.36, 0.34, 0.32), Color(0.26, 0.25, 0.23), 0.95, 128, 0)
		ceil_mat = _get_flat_mat("cellar_ceil", Color(0.25, 0.25, 0.26), 0.95)

	# Room shell (StaticBody3D layer 1)
	_add_static_box("Floor", Vector3(0.0, -0.1, 0.0), Vector3(w, 0.2, d), floor_mat)
	_add_box("Ceiling", Vector3(0.0, h, 0.0), Vector3(w, 0.2, d), ceil_mat)
	_add_static_box("WallBack", Vector3(0.0, h * 0.5, -d * 0.5), Vector3(w, h, 0.25), wall_mat)
	_add_static_box("WallFront", Vector3(0.0, h * 0.5, d * 0.5), Vector3(w, h, 0.25), wall_mat)
	_add_static_box("WallLeft", Vector3(-w * 0.5, h * 0.5, 0.0), Vector3(0.25, h, d), wall_mat)
	_add_static_box("WallRight", Vector3(w * 0.5, h * 0.5, 0.0), Vector3(0.25, h, d), wall_mat)

	if data.prop_set == 0:
		_build_gym_props(w, h, d)
	elif data.prop_set == 1:
		_build_canteen_props(w, h, d)
	else:
		_build_cellar_props(w, h, d)

	_build_common_interactives(w, d)
	_build_cart_sacks()
	_build_crane_rig(h)

func _build_gym_props(w: float, h: float, d: float) -> void:
	var wood_mat: StandardMaterial3D = _get_flat_mat("wood_med", Color(0.56, 0.37, 0.19), 0.72)
	var mat_blue: StandardMaterial3D = _get_flat_mat("gym_mat_blue", Color(0.18, 0.32, 0.54), 0.88)
	var curtain_red: StandardMaterial3D = _get_flat_mat("curtain_red", Color(0.58, 0.13, 0.13), 0.92)
	var board_white: StandardMaterial3D = _get_flat_mat("board_white", Color(0.92, 0.92, 0.90), 0.55)
	var sack_mat: StandardMaterial3D = _get_flat_mat("sack_burlap", Color(0.58, 0.47, 0.31), 0.95)
	var metal_mat: StandardMaterial3D = _get_flat_mat("metal_dark", Color(0.24, 0.25, 0.27), 0.45)

	# Swedish wall (шведская стенка)
	for x_off: float in [-4.2, -3.3, -2.4]:
		_add_box("WallBarPost", Vector3(x_off, 1.5, -d * 0.5 + 0.22), Vector3(0.08, 3.0, 0.08), wood_mat)
	for ry: int in range(8):
		_add_box("WallBarRung", Vector3(-3.3, 0.45 + float(ry) * 0.32, -d * 0.5 + 0.24), Vector3(1.9, 0.04, 0.04), wood_mat)

	# Shifted gym mats
	_add_box("GymMat1", Vector3(-4.6, 0.08, -2.1), Vector3(1.8, 0.16, 1.0), mat_blue)
	_add_box("GymMat2", Vector3(-4.6, 0.25, -2.1), Vector3(1.75, 0.16, 0.95), mat_blue)

	# Stage & red curtain on right back
	_add_box("Stage", Vector3(4.3, 0.35, -d * 0.5 + 1.15), Vector3(3.4, 0.7, 2.0), wood_mat)
	_add_box("CurtainL", Vector3(2.8, 2.5, -d * 0.5 + 0.35), Vector3(0.6, 3.6, 0.15), curtain_red)
	_add_box("CurtainR", Vector3(5.6, 2.5, -d * 0.5 + 0.35), Vector3(0.6, 3.6, 0.15), curtain_red)
	_add_box("Piano", Vector3(4.6, 1.15, -d * 0.5 + 1.1), Vector3(1.3, 0.95, 0.55), metal_mat)

	# Basketball backboard
	_add_box("Backboard", Vector3(0.0, 3.45, -d * 0.5 + 0.25), Vector3(1.6, 1.0, 0.08), board_white)
	_add_box("HoopRim", Vector3(0.0, 3.05, -d * 0.5 + 0.55), Vector3(0.55, 0.05, 0.55), curtain_red)

	# High grated windows on left wall
	var win_mat: StandardMaterial3D = _get_flat_mat("window_day", Color(0.76, 0.86, 0.96), 0.2)
	win_mat.emission_enabled = true
	win_mat.emission = Color(0.72, 0.82, 0.95)
	win_mat.emission_energy_multiplier = 0.85
	for wz: float in [-2.6, 0.0, 2.6]:
		_add_box("Window", Vector3(-w * 0.5 + 0.16, h * 0.68, wz), Vector3(0.05, 1.35, 1.6), win_mat)

	# Wall newspaper ("Наша гордость") + announcement
	_add_box("WallPaper", Vector3(w * 0.5 - 0.16, 1.9, -1.0), Vector3(0.04, 1.1, 1.6), board_white)
	_add_box("NoticeBoard", Vector3(w * 0.5 - 0.16, 1.8, 1.8), Vector3(0.04, 0.8, 0.9), _get_flat_mat("paper_yellow", Color(0.92, 0.85, 0.58), 0.8))

	# Potato sacks along left corner near pile
	for i: int in range(4):
		_add_box("Sack", Vector3(-3.8 + float(i % 2) * 0.55, 0.35, 0.9 + float(int(float(i) / 2.0)) * 0.55), Vector3(0.45, 0.7, 0.45), sack_mat)

	# Zavhoz static NPC figure
	_build_npc("Zavhoz", Vector3(2.9, 0.0, -2.5), Color(0.28, 0.34, 0.26), &"npc_zavhoz", "E — Поговорить с завхозом")

func _build_canteen_props(w: float, h: float, d: float) -> void:
	var steel_mat: StandardMaterial3D = _get_flat_mat("steel_canteen", Color(0.68, 0.70, 0.72), 0.38)
	var red_mat: StandardMaterial3D = _get_flat_mat("lamp_red_off", Color(0.85, 0.22, 0.18), 0.5)
	var green_mat: StandardMaterial3D = _get_flat_mat("lamp_green_off", Color(0.20, 0.78, 0.34), 0.5)
	var fridge_mat: StandardMaterial3D = _get_flat_mat("fridge", Color(0.86, 0.88, 0.87), 0.4)

	# Serving counter & window at back wall
	_add_box("ServingCounter", Vector3(0.0, 0.55, -d * 0.5 + 0.9), Vector3(5.6, 1.1, 0.85), steel_mat)
	_add_box("ServingWindow", Vector3(0.0, 2.0, -d * 0.5 + 0.18), Vector3(4.2, 1.2, 0.08), _get_flat_mat("pass_dark", Color(0.18, 0.20, 0.21), 0.8))
	_add_box("PassLampR", Vector3(-1.4, 2.75, -d * 0.5 + 0.28), Vector3(0.18, 0.18, 0.18), red_mat)
	_add_box("PassLampG", Vector3(1.4, 2.75, -d * 0.5 + 0.28), Vector3(0.18, 0.18, 0.18), green_mat)

	# Stoves & huge fridge
	_add_box("Stove1", Vector3(-3.8, 0.5, -d * 0.5 + 0.9), Vector3(1.2, 1.0, 1.0), steel_mat)
	_add_box("Stove2", Vector3(-3.8, 0.5, -d * 0.5 + 2.2), Vector3(1.2, 1.0, 1.0), steel_mat)
	_add_box("Fridge", Vector3(w * 0.5 - 0.8, 1.15, -1.5), Vector3(1.1, 2.3, 1.1), fridge_mat)
	_add_box("CeilingBeam", Vector3(0.0, h - 0.25, 0.0), Vector3(w, 0.18, 0.24), _get_flat_mat("beam", Color(0.76, 0.78, 0.76), 0.7))

	# Aunt Valya static NPC
	_build_npc("AuntValya", Vector3(0.9, 0.0, -d * 0.5 + 1.55), Color(0.88, 0.90, 0.92), &"npc_valya", "E — Спросить тётю Валю")

func _build_cellar_props(w: float, _h: float, d: float) -> void:
	var crate_mat: StandardMaterial3D = _get_flat_mat("crate_wood", Color(0.42, 0.30, 0.18), 0.92)
	var iron_mat: StandardMaterial3D = _get_flat_mat("iron_dark", Color(0.19, 0.19, 0.20), 0.65)
	var ember_mat: StandardMaterial3D = _get_flat_mat("ember", Color(0.95, 0.42, 0.10), 0.4)
	ember_mat.emission_enabled = true
	ember_mat.emission = Color(1.0, 0.38, 0.08)
	ember_mat.emission_energy_multiplier = 2.6

	# Wooden crates along walls
	for i: int in range(5):
		_add_box("Crate", Vector3(-w * 0.5 + 0.95, 0.45, -3.0 + float(i) * 1.35), Vector3(0.95, 0.9, 1.0), crate_mat)
	for j: int in range(4):
		_add_box("CrateR", Vector3(w * 0.5 - 0.95, 0.45, -2.5 + float(j) * 1.4), Vector3(0.95, 0.9, 1.0), crate_mat)

	# Burzhuyka stove with flickering OmniLight3D (strictly NO shadows!)
	_add_box("Burzhuyka", Vector3(3.1, 0.55, -d * 0.5 + 1.15), Vector3(0.75, 1.1, 0.75), iron_mat)
	_add_box("StovePipe", Vector3(3.1, 2.25, -d * 0.5 + 1.15), Vector3(0.16, 2.4, 0.16), iron_mat)
	_add_box("StoveFire", Vector3(3.1, 0.48, -d * 0.5 + 1.54), Vector3(0.32, 0.22, 0.04), ember_mat)

	_stove_light = OmniLight3D.new()
	_stove_light.position = Vector3(3.1, 0.85, -d * 0.5 + 1.85)
	_stove_light.light_color = Color(1.0, 0.48, 0.18)
	_stove_light.light_energy = 1.9
	_stove_light.omni_range = 6.5
	_stove_light.shadow_enabled = false
	_root_props.add_child(_stove_light)

	_build_npc("ZavhozCellar", Vector3(2.2, 0.0, -d * 0.5 + 1.9), Color(0.28, 0.34, 0.26), &"npc_zavhoz", "E — Поговорить с завхозом")

func _build_common_interactives(_w: float, d: float) -> void:
	# Dog bowl (Барбос)
	var bowl_mat: StandardMaterial3D = _get_flat_mat("bowl_red", Color(0.68, 0.18, 0.16), 0.5)
	var bowl_body: StaticBody3D = _add_interactive_box("BarbosBowl", Vector3(2.2, 0.10, 1.35), Vector3(0.45, 0.20, 0.45), bowl_mat, &"barbos_bowl", "E — Покормить Барбоса")
	# Simple low-poly dog sitting near bowl
	var dog_mat: StandardMaterial3D = _get_flat_mat("dog_fur", Color(0.64, 0.46, 0.26), 0.9)
	_add_box("BarbosBody", Vector3(2.75, 0.28, 1.35), Vector3(0.55, 0.32, 0.28), dog_mat)
	_add_box("BarbosHead", Vector3(2.45, 0.52, 1.35), Vector3(0.24, 0.22, 0.22), dog_mat)
	bowl_body.name = "BarbosBowl"

	# Tea break station near door
	var tea_mat: StandardMaterial3D = _get_flat_mat("tea_cup", Color(0.92, 0.88, 0.78), 0.35)
	_add_box("TeaStand", Vector3(0.0, 0.45, d * 0.5 - 0.8), Vector3(0.9, 0.9, 0.5), _get_flat_mat("tea_stand", Color(0.48, 0.34, 0.20), 0.75))
	_add_interactive_box("TeaMug", Vector3(0.0, 1.02, d * 0.5 - 0.8), Vector3(0.32, 0.28, 0.32), tea_mat, &"tea_break", "E — Перерыв на чай (−тремор)")

func _build_cart_sacks() -> void:
	_cart_sacks_node = Node3D.new()
	_cart_sacks_node.name = "CartSacks"
	_cart_sacks_node.visible = false
	_root_props.add_child(_cart_sacks_node)

	var cart_mat: StandardMaterial3D = _get_flat_mat("cart_blue", Color(0.19, 0.36, 0.56), 0.55)
	var sack_mat: StandardMaterial3D = _get_flat_mat("sack_burlap", Color(0.58, 0.47, 0.31), 0.95)
	var base: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(1.15, 0.12, 0.75)
	base.mesh = bm
	base.material_override = cart_mat
	base.position = Vector3(-1.85, 0.22, 0.65)
	_cart_sacks_node.add_child(base)

	for i: int in range(6):
		var sack: MeshInstance3D = MeshInstance3D.new()
		var sm: BoxMesh = BoxMesh.new()
		sm.size = Vector3(0.32, 0.46, 0.30)
		sack.mesh = sm
		sack.material_override = sack_mat
		var row: int = int(float(i) / 3.0)
		var col: int = i % 3
		sack.position = Vector3(-2.2 + float(col) * 0.35, 0.50 + float(row) * 0.40, 0.65)
		_cart_sacks_node.add_child(sack)

func _build_crane_rig(room_h: float) -> void:
	# Purchasable Overhead Gantry Crane ("Кран-балка «Завхоз-М»")
	_crane_root = Node3D.new()
	_crane_root.name = "CraneRig"
	_crane_root.visible = false
	_root_props.add_child(_crane_root)

	var rail_y: float = minf(room_h - 0.55, 3.25)
	var yellow_mat: StandardMaterial3D = _get_flat_mat("crane_yellow", Color(0.92, 0.69, 0.11), 0.42)
	var dark_mat: StandardMaterial3D = _get_flat_mat("crane_dark", Color(0.18, 0.19, 0.21), 0.5)
	var steel_mat: StandardMaterial3D = _get_flat_mat("crane_steel", Color(0.68, 0.71, 0.74), 0.35)
	var sack_mat: StandardMaterial3D = _get_flat_mat("sack_burlap", Color(0.58, 0.47, 0.31), 0.95)

	# Support legs at pile side (x=-2.7) and bucket side (x=+2.1)
	for lx: float in [-2.7, 2.1]:
		var leg: MeshInstance3D = MeshInstance3D.new()
		var lm: BoxMesh = BoxMesh.new()
		lm.size = Vector3(0.14, rail_y, 0.14)
		leg.mesh = lm
		leg.material_override = dark_mat
		leg.position = Vector3(lx, rail_y * 0.5, -0.75)
		_crane_root.add_child(leg)

	# Horizontal yellow I-beam rail spanning potato pile -> table -> bucket
	var beam: MeshInstance3D = MeshInstance3D.new()
	var bmm: BoxMesh = BoxMesh.new()
	bmm.size = Vector3(5.2, 0.20, 0.22)
	beam.mesh = bmm
	beam.material_override = yellow_mat
	beam.position = Vector3(-0.3, rail_y, -0.75)
	_crane_root.add_child(beam)

	# Moving trolley carriage
	_crane_trolley = Node3D.new()
	_crane_trolley.name = "CraneTrolley"
	_crane_trolley.position = Vector3(-2.1, rail_y - 0.16, -0.75)
	_crane_root.add_child(_crane_trolley)

	var carriage: MeshInstance3D = MeshInstance3D.new()
	var cm: BoxMesh = BoxMesh.new()
	cm.size = Vector3(0.46, 0.22, 0.38)
	carriage.mesh = cm
	carriage.material_override = dark_mat
	_crane_trolley.add_child(carriage)

	# Warning amber beacon on trolley (shadow_enabled = false!)
	var beacon_mesh: MeshInstance3D = MeshInstance3D.new()
	var bcm: CylinderMesh = CylinderMesh.new()
	bcm.top_radius = 0.06
	bcm.bottom_radius = 0.07
	bcm.height = 0.12
	beacon_mesh.mesh = bcm
	var bmat: StandardMaterial3D = StandardMaterial3D.new()
	bmat.albedo_color = Color(1.0, 0.65, 0.1)
	bmat.emission_enabled = true
	bmat.emission = Color(1.0, 0.58, 0.08)
	bmat.emission_energy_multiplier = 2.0
	beacon_mesh.material_override = bmat
	beacon_mesh.position = Vector3(0.0, 0.16, 0.0)
	_crane_trolley.add_child(beacon_mesh)

	_crane_beacon = OmniLight3D.new()
	_crane_beacon.light_color = Color(1.0, 0.62, 0.12)
	_crane_beacon.light_energy = 1.4
	_crane_beacon.omni_range = 4.5
	_crane_beacon.shadow_enabled = false
	_crane_beacon.position = Vector3(0.0, 0.24, 0.0)
	_crane_trolley.add_child(_crane_beacon)

	# Vertical steel cable (scaled/positioned dynamically in Main)
	_crane_cable = MeshInstance3D.new()
	var cab_m: CylinderMesh = CylinderMesh.new()
	cab_m.top_radius = 0.018
	cab_m.bottom_radius = 0.018
	cab_m.height = 1.0
	_crane_cable.mesh = cab_m
	_crane_cable.material_override = steel_mat
	_crane_cable.position = Vector3(0.0, -0.5, 0.0)
	_crane_trolley.add_child(_crane_cable)

	# Hook assembly + potato sack payload
	_crane_hook = Node3D.new()
	_crane_hook.position = Vector3(0.0, -1.0, 0.0)
	_crane_trolley.add_child(_crane_hook)

	var hook_blk: MeshInstance3D = MeshInstance3D.new()
	var hbm: BoxMesh = BoxMesh.new()
	hbm.size = Vector3(0.22, 0.14, 0.16)
	hook_blk.mesh = hbm
	hook_blk.material_override = yellow_mat
	_crane_hook.add_child(hook_blk)

	_crane_payload = MeshInstance3D.new()
	var pm: BoxMesh = BoxMesh.new()
	pm.size = Vector3(0.28, 0.30, 0.28)
	_crane_payload.mesh = pm
	_crane_payload.material_override = sack_mat
	_crane_payload.position = Vector3(0.0, -0.22, 0.0)
	_crane_payload.visible = false
	_crane_hook.add_child(_crane_payload)

func _build_npc(n_name: String, pos: Vector3, tunic_color: Color, iid: StringName, prompt_txt: String) -> void:
	var body_mat: StandardMaterial3D = _get_flat_mat("npc_" + n_name, tunic_color, 0.8)
	var skin_mat: StandardMaterial3D = _get_flat_mat("npc_skin", Color(0.91, 0.76, 0.64), 0.7)
	_add_interactive_box(n_name, pos + Vector3(0.0, 0.75, 0.0), Vector3(0.55, 1.5, 0.38), body_mat, iid, prompt_txt)
	_add_box(n_name + "_Head", pos + Vector3(0.0, 1.68, 0.0), Vector3(0.32, 0.34, 0.32), skin_mat)

func _add_box(b_name: String, pos: Vector3, sz: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = b_name
	var bm: BoxMesh = BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	_root_props.add_child(mi)
	return mi

func _add_static_box(b_name: String, pos: Vector3, sz: Vector3, mat: Material) -> StaticBody3D:
	var sb: StaticBody3D = StaticBody3D.new()
	sb.name = b_name
	sb.collision_layer = 1
	sb.collision_mask = 1
	sb.position = pos
	var col: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = sz
	col.shape = bs
	sb.add_child(col)
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	sb.add_child(mi)
	_root_props.add_child(sb)
	return sb

func _add_interactive_box(b_name: String, pos: Vector3, sz: Vector3, mat: Material, iid: StringName, prompt_txt: String) -> StaticBody3D:
	var sb: StaticBody3D = StaticBody3D.new()
	sb.name = b_name
	sb.collision_layer = 16 # Interactive layer #5
	sb.collision_mask = 0
	sb.position = pos
	sb.set_meta("interactive_id", str(iid))
	sb.set_meta("interactive_prompt", prompt_txt)
	var col: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = sz
	col.shape = bs
	sb.add_child(col)
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	sb.add_child(mi)
	_root_props.add_child(sb)
	return sb

func _get_flat_mat(key: String, color: Color, rough: float) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rough
	_mat_cache[key] = mat
	return mat

func _get_textured_mat(key: String, c1: Color, c2: Color, rough: float, tex_sz: int, pattern: int) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var img: Image = Image.create_empty(tex_sz, tex_sz, false, Image.FORMAT_RGB8)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = key.hash()
	for y: int in range(tex_sz):
		for x: int in range(tex_sz):
			var col: Color = c1
			if pattern == 1:
				# Parquet planks
				var plank: int = int(float(y) / 16.0)
				var edge: bool = (y % 16 == 0) or ((x + plank * 24) % 64 == 0)
				col = c2 if edge else c1.lerp(c2, rng.randf_range(0.0, 0.28))
			elif pattern == 2:
				# Checker tile
				var tx: int = int(float(x) / 32.0)
				var ty: int = int(float(y) / 32.0)
				col = c1 if ((tx + ty) % 2 == 0) else c2
			elif pattern == 3:
				# Half-wall tile (green lower, cream upper)
				if y > int(float(tex_sz) * 0.5):
					var grout: bool = (x % 16 == 0) or (y % 16 == 0)
					col = c1.darkened(0.22) if grout else c1
				else:
					col = c2
			else:
				col = c1.lerp(c2, rng.randf_range(0.0, 0.45))
			img.set_pixel(x, y, col)
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.roughness = rough
	mat.uv1_scale = Vector3(3.0, 2.0, 1.0)
	_mat_cache[key] = mat
	return mat
