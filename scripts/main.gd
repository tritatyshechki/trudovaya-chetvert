extends Node3D

const POTATO_SCENE: PackedScene = preload("res://scenes/Potato.tscn")
const PILE_MAX_INSTANCES: int = 1200

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var sun_light: DirectionalLight3D = $DirectionalLight3D
@onready var desk_lamp: OmniLight3D = $DeskLamp
@onready var location_builder: LocationBuilder = $LocationBuilder
@onready var bucket: WaterBucket = $Bucket
@onready var potato_pile: MultiMeshInstance3D = $PotatoPile
@onready var spawn_marker: Marker3D = $SpawnMarker
@onready var player: PlayerController = $Player
@onready var game_manager: GameManager = $GameManager
@onready var shop_manager: ShopManager = $ShopManager
@onready var audio_synth: AudioSynth = $AudioSynth

@onready var start_screen: Control = $UI/StartScreen
@onready var hud: Control = $UI/HUD
@onready var touch_ui: Control = $UI/TouchUI
@onready var journal_ui: Control = $UI/JournalUI
@onready var shop_ui: Control = $UI/ShopUI
@onready var settings_ui: Control = $UI/SettingsUI

var _active_potatoes: Array[Potato] = []
var _potato_seed_counter: int = 100
var _highlight_active: bool = false
var _lamp_base_energy: float = 2.8
var _crane_phase: int = 0 # 0=to_pile,1=lower_pile,2=lift_pile,3=to_bucket,4=drop_bucket,5=lift_empty
var _crane_timer: float = 0.0
var _crane_sack_timer: float = 0.0
var _vacuum_timer: float = 0.0
var _auto_queue_pending: int = 0
var _lamp_flicker_t: float = 0.0

func _ready() -> void:
	_setup_potato_pile()

	game_manager.initialize_with_shop(shop_manager)
	game_manager.location_changed.connect(_on_location_changed)
	game_manager.stats_updated.connect(_on_stats_updated)
	game_manager.state_changed.connect(_on_state_changed)
	game_manager.shift_finished.connect(_on_shift_finished)
	game_manager.subtitle_message.connect(_on_subtitle)
	game_manager.storm_state_changed.connect(_on_storm_changed)
	game_manager.upgrade_applied.connect(_on_upgrade_applied)

	bucket.potato_entered.connect(_on_bucket_potato_entered)
	player.interactive_triggered.connect(_on_interactive_triggered)
	player.held_potato_changed.connect(_on_held_potato_changed)
	player.virtual_cursor_moved.connect(_on_virtual_cursor_moved)
	player.subtitle_requested.connect(_on_subtitle)

	_connect_ui()
	_apply_settings_to_world()
	_apply_location_visuals(game_manager.current_location)
	_ensure_potato_pool()

	start_screen.visible = true
	hud.visible = false
	journal_ui.visible = false
	shop_ui.visible = false
	settings_ui.visible = false
	player.gameplay_active = false
	player.reset_to_spawn(spawn_marker.global_position, 0.0)
	_update_touch_visibility()

func _connect_ui() -> void:
	start_screen.call("setup", Callable(self, "_on_start_pressed"))
	journal_ui.call("setup", game_manager, Callable(self, "_close_overlays"), Callable(self, "_on_finish_shift_clicked"), Callable(self, "_on_select_location_clicked"))
	shop_ui.call("setup", shop_manager, game_manager, Callable(self, "_close_overlays"), Callable(self, "_on_toggle_crane"))
	settings_ui.call("setup", game_manager, Callable(self, "_close_overlays"), Callable(self, "_on_settings_changed"), Callable(self, "_on_reset_progress"))
	touch_ui.call("setup", player, Callable(self, "_open_journal"), Callable(self, "_open_shop"), Callable(self, "_open_settings"), Callable(self, "_toggle_highlight"))

func _process(delta: float) -> void:
	_lamp_flicker_t += delta
	# Subtle cellar lamp flicker unless "Лампа поярче" bought
	if game_manager.current_location != null and not game_manager.storm_active:
		var has_bright: bool = shop_manager.has_upgrade(&"bright_lamp")
		var target_e: float = _lamp_base_energy * (1.55 if has_bright else 1.0)
		if game_manager.current_location.has_storms and not has_bright:
			target_e += sin(_lamp_flicker_t * 6.5) * 0.25
		desk_lamp.light_energy = target_e

	if game_manager.state != GameManager.State.SHIFT or _any_overlay_open():
		return

	_update_hud()
	_update_good_table(delta)
	_update_vacuum(delta)
	_update_crane(delta)

func _unhandled_input(event: InputEvent) -> void:
	if start_screen.visible:
		return
	if event.is_action_pressed("journal"):
		get_viewport().set_input_as_handled()
		if journal_ui.visible:
			_close_overlays()
		else:
			_open_journal()
	elif event.is_action_pressed("shop"):
		get_viewport().set_input_as_handled()
		if shop_ui.visible:
			_close_overlays()
		else:
			_open_shop()
	elif event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo and ke.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			if _any_overlay_open():
				_close_overlays()
			else:
				_open_settings()
		elif ke.pressed and not ke.echo and ke.keycode == KEY_F and shop_manager.has_upgrade(&"flashlight"):
			game_manager.flashlight_enabled = not game_manager.flashlight_enabled
			player.set_flashlight_on(game_manager.flashlight_enabled)
		elif ke.pressed and not ke.echo and ke.keycode == KEY_H and shop_manager.has_upgrade(&"eye_metric"):
			_toggle_highlight()
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and not _any_overlay_open() and not _is_touch_active():
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _on_start_pressed() -> void:
	audio_synth.unlock_audio()
	start_screen.visible = false
	hud.visible = true
	player.gameplay_active = true
	player.menu_open = false
	game_manager.start_shift()
	_sync_radio()
	if not _is_touch_active():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_on_subtitle("Смена началась! Берите клубень (E), чистите ЛКМ, бросайте в зелёный бак.")
	_update_touch_visibility()

func _any_overlay_open() -> bool:
	return journal_ui.visible or shop_ui.visible or settings_ui.visible or start_screen.visible

func _open_journal() -> void:
	journal_ui.call("refresh")
	journal_ui.visible = true
	shop_ui.visible = false
	settings_ui.visible = false
	player.menu_open = true
	if not _is_touch_active():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _open_shop() -> void:
	shop_ui.call("refresh")
	shop_ui.visible = true
	journal_ui.visible = false
	settings_ui.visible = false
	player.menu_open = true
	if not _is_touch_active():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _open_settings() -> void:
	settings_ui.call("refresh")
	settings_ui.visible = true
	journal_ui.visible = false
	shop_ui.visible = false
	player.menu_open = true
	if not _is_touch_active():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _close_overlays() -> void:
	journal_ui.visible = false
	shop_ui.visible = false
	settings_ui.visible = false
	player.menu_open = false
	if game_manager.state == GameManager.State.RESULTS:
		game_manager.start_shift()
	if not _is_touch_active() and not start_screen.visible:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _on_finish_shift_clicked() -> void:
	game_manager.finish_shift()

func _on_select_location_clicked(loc_id: StringName) -> void:
	game_manager.load_location(loc_id)
	_close_overlays()

func _on_toggle_crane() -> void:
	game_manager.crane_enabled = not game_manager.crane_enabled
	game_manager.save_now()
	shop_ui.call("refresh")
	_on_subtitle("Кран-балка %s." % ("включена" if game_manager.crane_enabled else "остановлена"))

func _toggle_highlight() -> void:
	if not shop_manager.has_upgrade(&"eye_metric"):
		_on_subtitle("Нужно купить «Глазомер» в Хозблоке.")
		return
	_highlight_active = not _highlight_active
	if player.held_potato != null:
		player.held_potato.set_highlight_remaining(_highlight_active)

func _on_location_changed(data: LocationData) -> void:
	_apply_location_visuals(data)
	player.reset_to_spawn(spawn_marker.global_position, 0.0)
	_sync_radio()

func _apply_location_visuals(data: LocationData) -> void:
	if data == null:
		return
	location_builder.build_location(data)
	location_builder.set_cart_sacks_visible(shop_manager.has_upgrade(&"cart"))
	location_builder.set_crane_visible(shop_manager.has_upgrade(&"crane_loader"))
	bucket.set_wide(shop_manager.has_upgrade(&"wide_bucket"))
	player.room_bounds = data.room_bounds
	player.cold_slow_factor = 0.65 if (data.has_cold and not shop_manager.has_upgrade(&"jacket")) else 1.0
	_lamp_base_energy = data.lamp_energy
	desk_lamp.light_energy = data.lamp_energy
	sun_light.light_color = data.sun_color

	var env: Environment = world_env.environment
	if env != null:
		env.ambient_light_color = data.ambient_color
		env.fog_light_color = data.fog_color
		env.fog_density = data.fog_density
	_update_pile_visual()

func _on_storm_changed(active: bool) -> void:
	if active:
		desk_lamp.light_energy = 0.15
		sun_light.light_energy = 0.12
		if shop_manager.has_upgrade(&"flashlight"):
			player.set_flashlight_on(true)
	else:
		desk_lamp.light_energy = _lamp_base_energy * (1.55 if shop_manager.has_upgrade(&"bright_lamp") else 1.0)
		sun_light.light_energy = 1.05
		player.set_flashlight_on(game_manager.flashlight_enabled and shop_manager.has_upgrade(&"flashlight"))

func _on_upgrade_applied(upgrade: UpgradeData) -> void:
	audio_synth.play_buy()
	_apply_settings_to_world()
	if upgrade.effect_id == &"cart":
		location_builder.set_cart_sacks_visible(true)
	elif upgrade.effect_id == &"crane":
		location_builder.set_crane_visible(true)
		_on_subtitle("Кран-балка «Завхоз-М» смонтирована! Автоподача запущена.")
	elif upgrade.effect_id == &"wide_bucket":
		bucket.set_wide(true)
	elif upgrade.effect_id == &"radio":
		_sync_radio()
	elif upgrade.effect_id == &"flashlight":
		player.set_flashlight_on(true)
	elif upgrade.effect_id == &"jacket" and game_manager.current_location != null:
		player.cold_slow_factor = 1.0

func _on_stats_updated() -> void:
	_update_pile_visual()
	_update_hud()
	if shop_ui.visible:
		shop_ui.call("refresh")
	if journal_ui.visible:
		journal_ui.call("refresh")

func _on_state_changed(_new_state: int) -> void:
	_update_hud()

func _on_shift_finished(report: Dictionary) -> void:
	journal_ui.call("show_report", report)
	journal_ui.visible = true
	player.menu_open = true
	if not _is_touch_active():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _on_subtitle(text: String) -> void:
	hud.call("show_subtitle", text)

func _on_settings_changed() -> void:
	_apply_settings_to_world()
	_update_touch_visibility()
	game_manager.save_now()

func _on_reset_progress() -> void:
	game_manager.reset_all_progress()
	_apply_settings_to_world()
	location_builder.set_cart_sacks_visible(false)
	location_builder.set_crane_visible(false)
	bucket.set_wide(false)
	_close_overlays()
	_on_subtitle("Прогресс сброшен. Снова первый день дежурства.")

func _apply_settings_to_world() -> void:
	var s: Dictionary = game_manager.saved_settings
	player.mouse_sensitivity = float(s.get("sensitivity", 1.0))
	player.tremor_amount = game_manager.get_effective_tremor()
	player.has_muscle_memory = shop_manager.has_upgrade(&"muscle_memory")
	var tstats: Vector2 = game_manager.get_tool_stats()
	player.set_tool_stats(int(tstats.x), tstats.y)
	audio_synth.apply_volumes(float(s.get("sfx_volume", 0.8)), float(s.get("music_volume", 0.45)))
	var q: int = clampi(int(s.get("quality", 1)), 0, 2)
	sun_light.shadow_enabled = (q >= 1) and (not game_manager.storm_active)
	if get_viewport() != null:
		get_viewport().scaling_3d_scale = 0.75 if q == 0 else (0.9 if q == 1 else 1.0)
	_sync_radio()

func _sync_radio() -> void:
	var can_play: bool = shop_manager.has_upgrade(&"radio") and game_manager.radio_enabled
	audio_synth.set_radio_playing(can_play)

func _setup_potato_pile() -> void:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = PILE_MAX_INSTANCES

	# Ultra-low-poly potato mesh (~32 triangles) for fast mobile rendering
	var sm: SphereMesh = SphereMesh.new()
	sm.radial_segments = 6
	sm.rings = 3
	sm.radius = 0.095
	sm.height = 0.14
	var pm: StandardMaterial3D = StandardMaterial3D.new()
	pm.albedo_color = Color(0.55, 0.39, 0.22)
	pm.roughness = 0.92
	sm.material = pm
	mm.mesh = sm

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 2026
	for i: int in range(PILE_MAX_INSTANCES):
		var layer_t: float = pow(float(i) / float(PILE_MAX_INSTANCES), 0.55)
		var r: float = (1.0 - layer_t) * 1.15 * sqrt(rng.randf())
		var ang: float = rng.randf_range(0.0, TAU)
		var px: float = cos(ang) * r
		var pz: float = sin(ang) * r
		var py: float = layer_t * 0.92 + rng.randf_range(0.0, 0.08)
		var basis: Basis = Basis.from_euler(Vector3(rng.randf_range(0.0, PI), rng.randf_range(0.0, TAU), rng.randf_range(0.0, PI)))
		basis = basis.scaled(Vector3(rng.randf_range(0.85, 1.25), rng.randf_range(0.75, 1.05), rng.randf_range(0.95, 1.35)))
		mm.set_instance_transform(i, Transform3D(basis, Vector3(px, py, pz)))

	potato_pile.multimesh = mm

func _update_pile_visual() -> void:
	if potato_pile.multimesh == null or game_manager.current_location == null:
		return
	var loc_key: String = str(game_manager.current_location.id)
	var done: int = int(game_manager.location_progress.get(loc_key, 0))
	var quota: int = maxi(1, game_manager.current_location.quota)
	var rem_frac: float = clampf(1.0 - float(done) / float(quota), 0.05, 1.0)
	potato_pile.multimesh.visible_instance_count = int(float(PILE_MAX_INSTANCES) * rem_frac)

func _ensure_potato_pool() -> void:
	# Clean dead entries
	var alive: Array[Potato] = []
	for p: Potato in _active_potatoes:
		if is_instance_valid(p) and not p.submitted:
			alive.append(p)
	_active_potatoes = alive

	while _active_potatoes.size() < GameManager.MAX_ACTIVE_POTATOES:
		_spawn_potato_on_table()

func _spawn_potato_on_table() -> void:
	var p: Potato = POTATO_SCENE.instantiate() as Potato
	_potato_seed_counter += 1
	var w: float = randf_range(140.0, 260.0)
	var use_echo: bool = game_manager.current_location != null and game_manager.current_location.has_room_echo
	p.configure(w, _potato_seed_counter, audio_synth.get_scrape_streams(use_echo))
	add_child(p)
	var idx: int = _active_potatoes.size()
	var tx: float = -0.65 + float(idx % 3) * 0.42 + randf_range(-0.08, 0.08)
	var tz: float = -0.78 + float(int(float(idx) / 3.0)) * 0.34 + randf_range(-0.06, 0.06)
	p.global_position = Vector3(tx, 1.02 + randf_range(0.0, 0.08), tz)
	_active_potatoes.append(p)

func _on_bucket_potato_entered(p: Potato) -> void:
	if p == null or p.submitted or p.freeze:
		return
	var accepted: bool = game_manager.submit_potato(p)
	bucket.flash_result(accepted)
	if accepted:
		audio_synth.play_accept()
		_on_subtitle("Принято! +оплата за %.0f г (%.0f%%)." % [p.weight_grams, p.get_peeled_percentage()])
	else:
		audio_synth.play_reject()
		_on_subtitle("Брак! Штраф −5 ₽ (чистка %.0f%%)." % p.get_peeled_percentage())
	_active_potatoes.erase(p)
	p.queue_free()
	if accepted and shop_manager.has_upgrade(&"bucket_carry"):
		var extras: Array[Potato] = []
		for cand: Potato in _active_potatoes:
			if is_instance_valid(cand) and not cand.submitted and not cand.freeze and cand.get_peeled_percentage() >= 85.0 and not cand.is_defect:
				extras.append(cand)
				if extras.size() >= 4:
					break
		for ex: Potato in extras:
			if game_manager.submit_potato(ex):
				_active_potatoes.erase(ex)
				ex.queue_free()
		if extras.size() > 0:
			_on_subtitle("Ведро! Массово сдано ещё %d клубн." % extras.size())
	call_deferred("_ensure_potato_pool")

func _on_held_potato_changed(p: Potato) -> void:
	if p != null:
		p.set_highlight_remaining(_highlight_active and shop_manager.has_upgrade(&"eye_metric"))
	else:
		# Auto-pickup queue for "Руки I / II"
		var q_max: int = 0
		if shop_manager.has_upgrade(&"hands_2"):
			q_max = 3
		elif shop_manager.has_upgrade(&"hands_1"):
			q_max = 2
		if q_max > 0 and _auto_queue_pending < q_max:
			_auto_queue_pending += 1
			for cand: Potato in _active_potatoes:
				if is_instance_valid(cand) and not cand.submitted and cand.get_peeled_percentage() < 15.0:
					call_deferred("_deferred_take", cand)
					break
		else:
			_auto_queue_pending = 0

func _deferred_take(p: Potato) -> void:
	if is_instance_valid(p) and not p.submitted and player.held_potato == null:
		player.take_potato(p)

func _on_interactive_triggered(target_id: StringName) -> void:
	if target_id == &"barbos_bowl":
		if game_manager.dog_feed_cooldown <= 0.0:
			game_manager.dog_feed_cooldown = 90.0
			if shop_manager.has_upgrade(&"streak_bonus"):
				game_manager.streak_timer = minf(25.0, game_manager.streak_timer + 12.0)
			_on_subtitle("Барбос радостно схрумкал корку. Мораль +100%!")
		else:
			_on_subtitle("Барбос уже сыт (ещё %.0f с)." % game_manager.dog_feed_cooldown)
	elif target_id == &"tea_break":
		game_manager.tea_calm_timer = 60.0
		player.tremor_amount = game_manager.get_effective_tremor()
		_on_subtitle("Чай с мятой! Тремор рук снижен на 60 с.")
	elif target_id == &"npc_zavhoz":
		_on_subtitle("Завхоз: «Картошку чисти ровно. План сам себя не закроет!»")
	elif target_id == &"npc_valya":
		_on_subtitle("Тётя Валя: «Бери экономку в Хозблоке, а то с тупым ножом до мая простоим.»")

func _on_virtual_cursor_moved(pos: Vector2) -> void:
	hud.call("set_cursor_pos", pos)

func _update_good_table(delta: float) -> void:
	if not shop_manager.has_upgrade(&"good_table"):
		return
	for p: Potato in _active_potatoes:
		if not is_instance_valid(p) or p.freeze or p.submitted:
			continue
		if p.get_peeled_percentage() >= 85.0 and not p.is_defect and p.global_position.y > 0.72 and absf(p.global_position.x) < 1.0:
			p.table_rest_time += delta
			if p.table_rest_time >= 1.0:
				_on_bucket_potato_entered(p)
				return

func _update_vacuum(delta: float) -> void:
	if not shop_manager.has_upgrade(&"leaf_vacuum"):
		return
	_vacuum_timer += delta
	if _vacuum_timer < 0.12:
		return
	_vacuum_timer = 0.0
	var bpos: Vector3 = bucket.global_position + Vector3(0.0, 0.45, 0.0)
	for p: Potato in _active_potatoes:
		if not is_instance_valid(p) or p.freeze or p.submitted:
			continue
		if p.get_peeled_percentage() >= 85.0 and p.global_position.distance_to(bpos) <= 3.0:
			var dir: Vector3 = (bpos - p.global_position).normalized()
			p.apply_central_impulse(dir * 0.42)

func _update_crane(delta: float) -> void:
	if not shop_manager.has_upgrade(&"crane_loader") or not game_manager.crane_enabled:
		return
	var parts: Dictionary = location_builder.get_crane_parts()
	var trolley: Node3D = parts.get("trolley", null) as Node3D
	var cable: MeshInstance3D = parts.get("cable", null) as MeshInstance3D
	var hook: Node3D = parts.get("hook", null) as Node3D
	var payload: MeshInstance3D = parts.get("payload", null) as MeshInstance3D
	var beacon: OmniLight3D = parts.get("beacon", null) as OmniLight3D
	if trolley == null or cable == null or hook == null or payload == null:
		return

	if beacon != null:
		beacon.light_energy = 1.6 if fmod(_lamp_flicker_t, 0.8) < 0.4 else 0.3

	_crane_sack_timer += delta
	if _crane_sack_timer >= 8.0:
		_crane_sack_timer = 0.0
		var reward: int = game_manager.submit_crane_sack()
		audio_synth.play_crane()
		bucket.flash_result(true)
		_on_subtitle("Кран-балка подала мешок в бак! +%d ₽" % reward)
		_ensure_potato_pool()

	# Smooth trolley/cable animation cycle
	_crane_timer += delta
	var x_pile: float = -2.1
	var x_bucket: float = 1.35
	var c_len: float = 0.9
	if _crane_phase == 0:
		trolley.position.x = move_toward(trolley.position.x, x_pile, delta * 1.45)
		c_len = 0.75
		payload.visible = false
		if absf(trolley.position.x - x_pile) < 0.05:
			_crane_phase = 1
			_crane_timer = 0.0
	elif _crane_phase == 1:
		c_len = lerpf(0.75, 1.85, clampf(_crane_timer / 1.1, 0.0, 1.0))
		if _crane_timer >= 1.1:
			payload.visible = true
			_crane_phase = 2
			_crane_timer = 0.0
	elif _crane_phase == 2:
		c_len = lerpf(1.85, 0.75, clampf(_crane_timer / 1.0, 0.0, 1.0))
		if _crane_timer >= 1.0:
			_crane_phase = 3
			_crane_timer = 0.0
	elif _crane_phase == 3:
		trolley.position.x = move_toward(trolley.position.x, x_bucket, delta * 1.45)
		c_len = 0.75
		if absf(trolley.position.x - x_bucket) < 0.05:
			_crane_phase = 4
			_crane_timer = 0.0
	elif _crane_phase == 4:
		c_len = lerpf(0.75, 1.55, clampf(_crane_timer / 0.9, 0.0, 1.0))
		if _crane_timer >= 0.9:
			payload.visible = false
			_crane_phase = 5
			_crane_timer = 0.0
	else:
		c_len = lerpf(1.55, 0.75, clampf(_crane_timer / 0.9, 0.0, 1.0))
		if _crane_timer >= 0.9:
			_crane_phase = 0
			_crane_timer = 0.0

	cable.scale = Vector3(1.0, c_len, 1.0)
	cable.position = Vector3(0.0, -c_len * 0.5, 0.0)
	hook.position = Vector3(0.0, -c_len, 0.0)

func _update_hud() -> void:
	var loc_name: String = game_manager.current_location.display_name if game_manager.current_location != null else "Спортзал"
	var loc_key: String = str(game_manager.current_location.id) if game_manager.current_location != null else "gym"
	var loc_done: int = int(game_manager.location_progress.get(loc_key, 0))
	var loc_quota: int = game_manager.current_location.quota if game_manager.current_location != null else 150
	var held_pct: float = -1.0
	var held_w: float = 0.0
	if player.held_potato != null:
		held_pct = player.held_potato.get_peeled_percentage()
		held_w = player.held_potato.weight_grams
	hud.call("update_values", {
		"money": shop_manager.money,
		"rank": game_manager.rank,
		"rank_title": game_manager.get_rank_title(),
		"location": loc_name,
		"done": loc_done,
		"quota": loc_quota,
		"streak": game_manager.streak_count,
		"streak_mult": game_manager.get_streak_multiplier(),
		"held_pct": held_pct,
		"held_w": held_w,
		"prompt": player.get_interact_prompt(),
		"crane_on": shop_manager.has_upgrade(&"crane_loader") and game_manager.crane_enabled,
	})

func _is_touch_active() -> bool:
	var mode: int = int(game_manager.saved_settings.get("touch_mode", 0))
	if mode == 1:
		return true
	if mode == 2:
		return false
	return DisplayServer.is_touchscreen_available()

func _update_touch_visibility() -> void:
	var show_t: bool = _is_touch_active() and not start_screen.visible
	touch_ui.visible = show_t
	player.touch_enabled = show_t
	touch_ui.call("set_has_eye", shop_manager.has_upgrade(&"eye_metric"))
