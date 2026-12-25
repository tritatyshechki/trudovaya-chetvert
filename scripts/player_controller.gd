class_name PlayerController
extends CharacterBody3D

signal interactive_triggered(target_id: StringName)
signal held_potato_changed(potato: Potato)
signal throw_requested(potato: Potato)
signal virtual_cursor_moved(pos: Vector2)
signal subtitle_requested(text: String)

const MOVE_SPEED: float = 3.2
const GRAVITY: float = 14.0
const LOOK_SPEED: float = 0.0032
const PITCH_LIMIT: float = 1.32
const HOLD_DIST_MIN: float = 0.38
const HOLD_DIST_MAX: float = 0.72

@onready var camera: Camera3D = $Camera3D
@onready var left_hand: Marker3D = $Camera3D/LeftHandAnchor
@onready var right_hand: Marker3D = $Camera3D/RightHandAnchor
@onready var flashlight: SpotLight3D = $Camera3D/Flashlight
@onready var knife_ray: RayCast3D = $Camera3D/KnifeRayCast
@onready var interact_ray: RayCast3D = $Camera3D/InteractRayCast
@onready var knife_blade: MeshInstance3D = $Camera3D/RightHandAnchor/KnifeBlade

var held_potato: Potato = null
var gameplay_active: bool = false
var menu_open: bool = false
var touch_enabled: bool = false
var touch_peel_mode: bool = true
var virtual_cursor: Vector2 = Vector2(640.0, 360.0)
var mouse_sensitivity: float = 1.0
var tremor_amount: float = 0.35
var knife_radius_px: int = 5
var knife_damage_mult: float = 1.3
var has_muscle_memory: bool = false
var cold_slow_factor: float = 1.0
var room_bounds: AABB = AABB(Vector3(-6.5, 0.0, -5.5), Vector3(13.0, 5.2, 11.0))
var spawn_pos: Vector3 = Vector3(0.0, 1.05, 1.35)

var _yaw: float = 0.0
var _pitch: float = -0.22
var _hold_dist: float = 0.50
var _potato_rot: Quaternion = Quaternion.IDENTITY
var _is_peeling_mouse: bool = false
var _is_rotating_mouse: bool = false
var _touch_move_vec: Vector2 = Vector2.ZERO
var _touch_look_active: bool = false
var _muscle_timer: float = 0.0
var _muscle_cached_local: Vector3 = Vector3.ZERO
var _muscle_active: bool = false
var _tremor_time: float = 0.0
var _warn_cooldown: float = 0.0
var _knife_base_pos: Vector3 = Vector3.ZERO
var _peel_was_down: bool = false
var _interact_label: String = ""

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	knife_ray.collision_mask = 8
	knife_ray.collide_with_areas = false
	interact_ray.collision_mask = 20 # Potato(4) + Interactive(16)
	interact_ray.collide_with_areas = true
	flashlight.shadow_enabled = false
	flashlight.visible = false
	_knife_base_pos = right_hand.position
	_yaw = rotation.y
	_pitch = camera.rotation.x
	var vp: Vector2 = get_viewport().get_visible_rect().size
	virtual_cursor = vp * 0.5

func reset_to_spawn(pos: Vector3, look_yaw: float = 0.0) -> void:
	spawn_pos = pos
	global_position = pos
	velocity = Vector3.ZERO
	_yaw = look_yaw
	_pitch = -0.22
	rotation.y = _yaw
	camera.rotation.x = _pitch
	var vp: Vector2 = get_viewport().get_visible_rect().size
	virtual_cursor = vp * 0.5
	virtual_cursor_moved.emit(virtual_cursor)

func set_touch_move(vec: Vector2) -> void:
	_touch_move_vec = vec

func set_touch_peel_mode(peel_mode: bool) -> void:
	touch_peel_mode = peel_mode
	if not peel_mode and held_potato != null:
		held_potato.reset_stroke()

func set_flashlight_on(on: bool) -> void:
	flashlight.visible = on

func set_tool_stats(radius_px: int, damage_mult: float) -> void:
	knife_radius_px = radius_px
	knife_damage_mult = damage_mult
	# Tint blade/handle slightly for progression feedback
	if knife_blade != null:
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		if radius_px >= 8:
			mat.albedo_color = Color(0.95, 0.80, 0.25)
			mat.metallic = 0.65
		elif radius_px >= 7:
			mat.albedo_color = Color(0.32, 0.72, 0.55)
			mat.metallic = 0.45
		elif radius_px >= 6:
			mat.albedo_color = Color(0.84, 0.87, 0.90)
			mat.metallic = 0.8
		else:
			mat.albedo_color = Color(0.58, 0.58, 0.56)
			mat.metallic = 0.5
		mat.roughness = 0.32
		knife_blade.material_override = mat

func take_potato(p: Potato) -> void:
	if held_potato != null or p == null or p.submitted:
		return
	held_potato = p
	held_potato.set_held(true)
	_potato_rot = Quaternion.from_euler(Vector3(0.15, 0.35, 0.0))
	_hold_dist = 0.50
	left_hand.position = Vector3(0.0, -0.05, -_hold_dist)
	held_potato_changed.emit(held_potato)

func release_potato_for_submit() -> void:
	if held_potato == null:
		return
	var p: Potato = held_potato
	held_potato = null
	p.reset_stroke()
	held_potato_changed.emit(null)

func drop_held_potato() -> void:
	if held_potato == null:
		return
	var p: Potato = held_potato
	held_potato = null
	p.set_held(false)
	var fwd: Vector3 = -camera.global_basis.z.normalized()
	p.global_position = camera.global_position + fwd * 0.45 + Vector3(0.0, -0.04, 0.0)
	p.apply_central_impulse(fwd * 2.1 + Vector3(0.0, 0.35, 0.0))
	held_potato_changed.emit(null)
	throw_requested.emit(p)

func try_interact() -> void:
	if not gameplay_active or menu_open:
		return
	if held_potato != null:
		drop_held_potato()
		return
	interact_ray.force_raycast_update()
	if not interact_ray.is_colliding():
		return
	var col: Object = interact_ray.get_collider()
	if col is Potato:
		take_potato(col as Potato)
		return
	var node: Node = col as Node
	if node != null and node.has_meta("interactive_id"):
		var iid: StringName = StringName(str(node.get_meta("interactive_id")))
		interactive_triggered.emit(iid)

func get_interact_prompt() -> String:
	return _interact_label

func handle_touch_look_start(pos: Vector2) -> void:
	_touch_look_active = true
	if held_potato != null and touch_peel_mode:
		virtual_cursor = pos
		virtual_cursor_moved.emit(virtual_cursor)
		held_potato.reset_stroke()

func handle_touch_look_drag(pos: Vector2, rel: Vector2) -> void:
	if not gameplay_active or menu_open:
		return
	if held_potato == null:
		_yaw -= rel.x * LOOK_SPEED * mouse_sensitivity * 1.15
		_pitch = clampf(_pitch - rel.y * LOOK_SPEED * mouse_sensitivity * 1.15, -PITCH_LIMIT, PITCH_LIMIT)
		rotation.y = _yaw
		camera.rotation.x = _pitch
	elif touch_peel_mode:
		virtual_cursor = pos
		virtual_cursor_moved.emit(virtual_cursor)
		_perform_peel_at_cursor(true)
	else:
		_rotate_held_potato(rel * 1.35)

func handle_touch_look_end() -> void:
	_touch_look_active = false
	_peel_was_down = false
	if held_potato != null:
		held_potato.reset_stroke()

func _unhandled_input(event: InputEvent) -> void:
	if not gameplay_active or menu_open:
		return

	# Ignore touch-emulated mouse events during gameplay to avoid double look/peel
	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if mm.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			if held_potato != null and _is_rotating_mouse:
				_rotate_held_potato(mm.relative)
			elif held_potato != null and _is_peeling_mouse:
				var vp_size: Vector2 = get_viewport().get_visible_rect().size
				virtual_cursor.x = clampf(virtual_cursor.x + mm.relative.x * mouse_sensitivity, 0.0, vp_size.x)
				virtual_cursor.y = clampf(virtual_cursor.y + mm.relative.y * mouse_sensitivity, 0.0, vp_size.y)
				virtual_cursor_moved.emit(virtual_cursor)
			elif held_potato == null:
				_yaw -= mm.relative.x * LOOK_SPEED * mouse_sensitivity
				_pitch = clampf(_pitch - mm.relative.y * LOOK_SPEED * mouse_sensitivity, -PITCH_LIMIT, PITCH_LIMIT)
				rotation.y = _yaw
				camera.rotation.x = _pitch
			else:
				var vp_s: Vector2 = get_viewport().get_visible_rect().size
				virtual_cursor.x = clampf(virtual_cursor.x + mm.relative.x * mouse_sensitivity, 0.0, vp_s.x)
				virtual_cursor.y = clampf(virtual_cursor.y + mm.relative.y * mouse_sensitivity, 0.0, vp_s.y)
				virtual_cursor_moved.emit(virtual_cursor)
		return

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_is_peeling_mouse = mb.pressed
			if not mb.pressed and held_potato != null:
				held_potato.reset_stroke()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_is_rotating_mouse = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed and held_potato != null:
			_hold_dist = clampf(_hold_dist - 0.035, HOLD_DIST_MIN, HOLD_DIST_MAX)
			left_hand.position = Vector3(0.0, -0.05, -_hold_dist)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed and held_potato != null:
			_hold_dist = clampf(_hold_dist + 0.035, HOLD_DIST_MIN, HOLD_DIST_MAX)
			left_hand.position = Vector3(0.0, -0.05, -_hold_dist)
		return

	if event.is_action_pressed("interact"):
		try_interact()
	elif event.is_action_pressed("drop"):
		drop_held_potato()

func _rotate_held_potato(rel: Vector2) -> void:
	if held_potato == null:
		return
	var rot_y: Quaternion = Quaternion(camera.global_basis.y, rel.x * 0.008)
	var rot_x: Quaternion = Quaternion(camera.global_basis.x, rel.y * 0.008)
	_potato_rot = (rot_y * rot_x * _potato_rot).normalized()

func _physics_process(delta: float) -> void:
	if not gameplay_active or menu_open:
		return

	_tremor_time += delta
	if _warn_cooldown > 0.0:
		_warn_cooldown = maxf(0.0, _warn_cooldown - delta)

	# Movement
	var input_vec: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	if _touch_move_vec.length_squared() > 0.01:
		input_vec = _touch_move_vec
	var dir: Vector3 = (transform.basis * Vector3(input_vec.x, 0.0, input_vec.y)).normalized()
	velocity.x = dir.x * MOVE_SPEED
	velocity.z = dir.z * MOVE_SPEED
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = 0.0
	move_and_slide()

	# Keep player inside corridor/room bounds
	var gp: Vector3 = global_position
	var clamped_x: float = clampf(gp.x, room_bounds.position.x + 0.65, room_bounds.end.x - 0.65)
	var clamped_z: float = clampf(gp.z, room_bounds.position.z + 0.65, room_bounds.end.z - 0.65)
	if absf(clamped_x - gp.x) > 0.005 or absf(clamped_z - gp.z) > 0.005:
		global_position = Vector3(clamped_x, gp.y, clamped_z)
		if _warn_cooldown <= 0.0:
			subtitle_requested.emit("Радиоузел: «Дежурный, вернитесь на пост!»")
			_warn_cooldown = 4.5

	# Update held potato transform
	if held_potato != null:
		held_potato.global_position = left_hand.global_position
		held_potato.global_basis = Basis(_potato_rot)
		held_potato.force_update_transform()

		if _is_peeling_mouse and not _is_rotating_mouse:
			_perform_peel_at_cursor(_peel_was_down)
			_peel_was_down = true
		elif not _touch_look_active:
			_peel_was_down = false
	else:
		_peel_was_down = false
		right_hand.position = right_hand.position.lerp(_knife_base_pos, 0.18)

	_update_interact_prompt()

func _update_interact_prompt() -> void:
	if held_potato != null:
		_interact_label = "ЛКМ: чистить • ПКМ: крутить • G: бросить"
		return
	interact_ray.force_raycast_update()
	if not interact_ray.is_colliding():
		_interact_label = ""
		return
	var col: Object = interact_ray.get_collider()
	if col is Potato:
		var p: Potato = col as Potato
		_interact_label = "E — Взять картошку (%.0f г, %.0f%%)" % [p.weight_grams, p.get_peeled_percentage()]
		return
	var node: Node = col as Node
	if node != null and node.has_meta("interactive_prompt"):
		_interact_label = str(node.get_meta("interactive_prompt"))
	else:
		_interact_label = ""

func _perform_peel_at_cursor(is_continuous: bool) -> void:
	if held_potato == null:
		return
	# Cold slows knife stroke slightly
	if cold_slow_factor < 1.0 and fmod(_tremor_time, 1.0) > cold_slow_factor:
		return

	var jitter: Vector2 = Vector2(
		sin(_tremor_time * 27.3) + cos(_tremor_time * 19.7),
		cos(_tremor_time * 23.1) - sin(_tremor_time * 31.4)
	) * (tremor_amount * 7.5)

	var screen_pt: Vector2 = virtual_cursor + jitter
	var ray_orig: Vector3 = camera.project_ray_origin(screen_pt)
	var ray_dir: Vector3 = camera.project_ray_normal(screen_pt)

	# "Мышечная память": gently nudge ray toward nearest dirty 16x16 cell every 0.1s
	if has_muscle_memory:
		_muscle_timer -= get_physics_process_delta_time()
		if _muscle_timer <= 0.0:
			_muscle_timer = 0.1
			var approx_local: Vector3 = held_potato.to_local(ray_orig + ray_dir * _hold_dist)
			_muscle_cached_local = held_potato.get_nearest_dirty_local_point(approx_local)
			_muscle_active = true
		if _muscle_active:
			var target_world: Vector3 = held_potato.to_global(_muscle_cached_local)
			var auto_dir: Vector3 = (target_world - ray_orig).normalized()
			ray_dir = ray_dir.lerp(auto_dir, 0.35).normalized()

	var local_orig: Vector3 = camera.to_local(ray_orig)
	var local_dir: Vector3 = (camera.global_basis.inverse() * ray_dir).normalized()
	knife_ray.position = local_orig
	knife_ray.target_position = local_dir * 1.4
	knife_ray.force_raycast_update()

	if knife_ray.is_colliding():
		var col: Object = knife_ray.get_collider()
		if col == held_potato.peel_target:
			var hit_pt: Vector3 = knife_ray.get_collision_point()
			var face_idx: int = knife_ray.get_collision_face_index()
			held_potato.peel_at_global(hit_pt, face_idx, knife_radius_px, knife_damage_mult, is_continuous)
			var local_hit: Vector3 = camera.to_local(hit_pt)
			right_hand.position = right_hand.position.lerp(local_hit + Vector3(0.08, -0.05, 0.06), 0.45)
			return
	held_potato.reset_stroke()
