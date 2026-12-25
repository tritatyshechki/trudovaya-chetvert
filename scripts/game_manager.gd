class_name GameManager
extends Node

enum State { START, SHIFT, RESULTS, SHOP }

signal state_changed(new_state: int)
signal location_changed(data: LocationData)
signal stats_updated()
signal shift_finished(report: Dictionary)
signal subtitle_message(text: String)
signal storm_state_changed(active: bool)
signal upgrade_applied(upgrade: UpgradeData)

const MAX_ACTIVE_POTATOES: int = 6
const SCHOOL_JOKE_PLAN: int = 1000000

const RANK_TITLES: Array[String] = [
	"Дежурный",
	"Помощник дежурного",
	"Стажёр по овощам",
	"Чистильщик 3-го разряда",
	"Чистильщик 2-го разряда",
	"Чистильщик 1-го разряда",
	"Бригадир стола",
	"Мастер кожуры",
	"Хранитель ведра",
	"Инспектор глазков",
	"Начальник смены",
	"Ветеран столовой",
	"Старший по закромам",
	"Комендант мешков",
	"Знаток корнеплода",
	"Правая рука завхоза",
	"Ударник труда",
	"Заслуженный овощевод",
	"Магистр крахмала",
	"Легенда пищеблока",
	"Герой труда школы",
]

var state: int = State.START
var shop_manager: ShopManager = null
var locations: Array[LocationData] = []
var current_location: LocationData = null

var xp: int = 0
var rank: int = 1
var total_submitted: int = 0
var school_total: int = 0
var location_progress: Dictionary = {"gym": 0, "canteen": 0, "cellar": 0}
var completed_orders: Array[int] = []
var stats_clean_no_defect: int = 0
var stats_high_quality: int = 0
var stats_streak_max: int = 0

var shift_accepted: int = 0
var shift_defects: int = 0
var shift_earned: int = 0
var shift_penalties: int = 0
var shift_time_sec: float = 0.0

var streak_count: int = 0
var streak_timer: float = 0.0
var cart_buffer_count: int = 0
var crane_enabled: bool = true
var radio_enabled: bool = true
var flashlight_enabled: bool = false
var tea_calm_timer: float = 0.0
var dog_feed_cooldown: float = 0.0
var storm_timer: float = 90.0
var storm_active: bool = false
var storm_duration_left: float = 0.0
var saved_settings: Dictionary = {}

func _ready() -> void:
	locations = LocationData.build_all_presets()
	current_location = locations[0]

func initialize_with_shop(p_shop: ShopManager) -> void:
	shop_manager = p_shop
	var save_data: Dictionary = SaveSystem.load_save()
	xp = int(save_data.get("xp", 0))
	rank = clampi(int(save_data.get("rank", 1)), 1, 21)
	total_submitted = int(save_data.get("total_submitted", 0))
	school_total = int(save_data.get("school_total", 0))
	stats_clean_no_defect = int(save_data.get("stats_clean_no_defect", 0))
	stats_high_quality = int(save_data.get("stats_high_quality", 0))
	stats_streak_max = int(save_data.get("stats_streak_max", 0))
	crane_enabled = bool(save_data.get("crane_enabled", true))
	radio_enabled = bool(save_data.get("radio_enabled", true))
	flashlight_enabled = bool(save_data.get("flashlight_enabled", false))
	saved_settings = (save_data.get("settings", {}) as Dictionary).duplicate()

	var lp: Dictionary = save_data.get("location_progress", {}) as Dictionary
	for k: Variant in lp.keys():
		location_progress[str(k)] = int(lp[k])

	completed_orders.clear()
	for o: Variant in (save_data.get("completed_orders", []) as Array):
		completed_orders.append(int(o))

	if shop_manager != null:
		shop_manager.import_purchased_list(save_data.get("purchased_upgrades", []) as Array)
		shop_manager.completed_orders = completed_orders
		shop_manager.set_money(int(save_data.get("money", 0)))
		shop_manager.upgrade_purchased.connect(_on_shop_upgrade_purchased)

	if shop_manager != null and shop_manager.has_upgrade(&"cart"):
		cart_buffer_count = 120

	var loc_id: StringName = StringName(str(save_data.get("current_location", "gym")))
	load_location(loc_id)
	_recalculate_rank()
	stats_updated.emit()

func _process(delta: float) -> void:
	if state != State.SHIFT:
		return
	shift_time_sec += delta
	if streak_timer > 0.0:
		streak_timer = maxf(0.0, streak_timer - delta)
		if streak_timer == 0.0 and streak_count > 0:
			streak_count = 0
			stats_updated.emit()

	if tea_calm_timer > 0.0:
		tea_calm_timer = maxf(0.0, tea_calm_timer - delta)
	if dog_feed_cooldown > 0.0:
		dog_feed_cooldown = maxf(0.0, dog_feed_cooldown - delta)

	if current_location != null and current_location.has_storms:
		if storm_active:
			storm_duration_left -= delta
			if storm_duration_left <= 0.0:
				storm_active = false
				storm_timer = 90.0
				storm_state_changed.emit(false)
				subtitle_message.emit("Свет моргнул и снова зажёгся. Буря утихла.")
		else:
			storm_timer -= delta
			if storm_timer <= 0.0:
				storm_active = true
				storm_duration_left = 20.0
				storm_state_changed.emit(true)
				if shop_manager != null and shop_manager.has_upgrade(&"flashlight"):
					subtitle_message.emit("Буря! Автомат вырубило — включился фонарик!")
				else:
					subtitle_message.emit("Буря! Пробки выбило на 20 секунд. Темнота...")

func xp_for_rank(r: int) -> int:
	if r <= 1:
		return 0
	return int(round(200.0 * pow(float(r - 1), 1.4)))

func get_rank_title(r: int = -1) -> String:
	var idx: int = clampi((rank if r < 0 else r) - 1, 0, RANK_TITLES.size() - 1)
	return RANK_TITLES[idx]

func get_streak_multiplier() -> float:
	if shop_manager == null or not shop_manager.has_upgrade(&"streak_bonus"):
		return 1.0
	if streak_count <= 0:
		return 1.0
	return clampf(1.0 + float(streak_count) * 0.1, 1.0, 1.5)

func get_location_by_id(loc_id: StringName) -> LocationData:
	for loc: LocationData in locations:
		if loc.id == loc_id:
			return loc
	return locations[0]

func is_location_unlocked(loc: LocationData) -> bool:
	return rank >= loc.unlock_rank and total_submitted >= loc.unlock_submitted

func load_location(loc_id: StringName) -> void:
	var target: LocationData = get_location_by_id(loc_id)
	if not is_location_unlocked(target):
		target = locations[0]
	current_location = target
	storm_active = false
	storm_timer = 90.0
	storm_state_changed.emit(false)
	save_now()
	location_changed.emit(current_location)
	stats_updated.emit()

func start_shift() -> void:
	shift_accepted = 0
	shift_defects = 0
	shift_earned = 0
	shift_penalties = 0
	shift_time_sec = 0.0
	state = State.SHIFT
	state_changed.emit(state)
	stats_updated.emit()

func finish_shift() -> void:
	if state == State.RESULTS:
		return
	state = State.RESULTS
	var report: Dictionary = {
		"location": current_location.display_name if current_location != null else "Спортзал",
		"accepted": shift_accepted,
		"defects": shift_defects,
		"earned": shift_earned,
		"penalties": shift_penalties,
		"net": shift_earned - shift_penalties,
		"time_sec": int(shift_time_sec),
		"rank": rank,
		"rank_title": get_rank_title(),
	}
	save_now()
	state_changed.emit(state)
	shift_finished.emit(report)

func submit_potato(potato: Potato) -> bool:
	if potato == null or potato.submitted:
		return false
	potato.submitted = true
	var pct: float = potato.get_peeled_percentage()
	var loc_mult: float = current_location.price_multiplier if current_location != null else 1.0
	var loc_key: String = str(current_location.id) if current_location != null else "gym"

	if pct >= 85.0 and not potato.is_defect:
		var streak_mult: float = get_streak_multiplier()
		var reward: int = int(round(potato.weight_grams * 0.04 * loc_mult * streak_mult))
		if shop_manager != null:
			shop_manager.add_money(reward)
		var gained_xp: int = 10
		if pct >= 95.0:
			gained_xp += 3
			stats_high_quality += 1
		if shop_manager != null and shop_manager.has_upgrade(&"streak_bonus"):
			streak_count += 1
			streak_timer = 25.0
			stats_streak_max = maxi(stats_streak_max, streak_count)
			if streak_count > 1:
				gained_xp += 2

		_add_xp(gained_xp)
		total_submitted += 1
		school_total += 1
		stats_clean_no_defect += 1
		location_progress[loc_key] = int(location_progress.get(loc_key, 0)) + 1
		shift_accepted += 1
		shift_earned += reward
		_check_orders()
		save_now()
		stats_updated.emit()

		var quota: int = current_location.quota if current_location != null else 150
		if int(location_progress.get(loc_key, 0)) == quota and state == State.SHIFT:
			subtitle_message.emit("План локации «%s» закрыт! Отчёт готов." % current_location.display_name)
			finish_shift()
		return true
	else:
		if shop_manager != null:
			shop_manager.add_money(-5)
		shift_defects += 1
		shift_penalties += 5
		streak_count = 0
		streak_timer = 0.0
		save_now()
		stats_updated.emit()
		return false

func submit_crane_sack() -> int:
	# Automated delivery from the purchasable Crane ("Кран-балка «Завхоз-М»")
	var loc_mult: float = current_location.price_multiplier if current_location != null else 1.0
	var loc_key: String = str(current_location.id) if current_location != null else "gym"
	var reward: int = int(round(200.0 * 0.04 * loc_mult))
	if shop_manager != null:
		shop_manager.add_money(reward)
	_add_xp(10)
	total_submitted += 1
	school_total += 1
	stats_clean_no_defect += 1
	location_progress[loc_key] = int(location_progress.get(loc_key, 0)) + 1
	shift_accepted += 1
	shift_earned += reward
	_check_orders()
	save_now()
	stats_updated.emit()
	return reward

func apply_upgrade(upgrade: UpgradeData) -> void:
	if upgrade == null:
		return
	if upgrade.effect_id == &"cart":
		cart_buffer_count = int(upgrade.effect_value)
	elif upgrade.effect_id == &"crane":
		crane_enabled = true
	elif upgrade.effect_id == &"radio":
		radio_enabled = true
	elif upgrade.effect_id == &"flashlight":
		flashlight_enabled = true
	save_now()
	upgrade_applied.emit(upgrade)
	stats_updated.emit()

func _on_shop_upgrade_purchased(upgrade_id: StringName) -> void:
	if shop_manager == null:
		return
	var item: UpgradeData = shop_manager.get_item(upgrade_id)
	if item != null:
		apply_upgrade(item)

func _add_xp(amount: int) -> void:
	xp += maxi(0, amount)
	var old_rank: int = rank
	_recalculate_rank()
	if rank > old_rank:
		subtitle_message.emit("Повышение! Новое звание: %s (%d)" % [get_rank_title(), rank])

func _recalculate_rank() -> void:
	var r: int = 1
	for candidate: int in range(2, 22):
		if xp >= xp_for_rank(candidate):
			r = candidate
		else:
			break
	rank = r

func _check_orders() -> void:
	if not completed_orders.has(1) and stats_clean_no_defect >= 5:
		completed_orders.append(1)
		subtitle_message.emit("Выполнен Приказ №1! Открыты новые товары в Хозблоке.")
	if not completed_orders.has(2) and total_submitted >= 15:
		completed_orders.append(2)
		subtitle_message.emit("Выполнен Приказ №2! Похвала от завхоза.")
	if not completed_orders.has(3) and stats_high_quality >= 3:
		completed_orders.append(3)
		subtitle_message.emit("Выполнен Приказ №3! Эталонная чистка.")
	if not completed_orders.has(4) and total_submitted >= 50:
		completed_orders.append(4)
		subtitle_message.emit("Выполнен Приказ №4! Ударный темп.")
	if shop_manager != null:
		shop_manager.completed_orders = completed_orders

func get_orders_status() -> Array[Dictionary]:
	return [
		{"id": 1, "title": "Приказ №1: Без брака", "desc": "Сдать 5 чистых клубней (%d/5)" % mini(stats_clean_no_defect, 5), "done": completed_orders.has(1)},
		{"id": 2, "title": "Приказ №2: План первой недели", "desc": "Сдать 15 клубней всего (%d/15)" % mini(total_submitted, 15), "done": completed_orders.has(2)},
		{"id": 3, "title": "Приказ №3: Снежная чистота", "desc": "3 клубня с качеством ≥ 95% (%d/3)" % mini(stats_high_quality, 3), "done": completed_orders.has(3)},
		{"id": 4, "title": "Приказ №4: Столовый конвейер", "desc": "Сдать 50 клубней всего (%d/50)" % mini(total_submitted, 50), "done": completed_orders.has(4)},
	]

func get_tool_stats() -> Vector2:
	# returns (radius_px, damage_mult)
	if shop_manager == null:
		return Vector2(5.0, 1.3)
	if shop_manager.has_upgrade(&"peeler_3"):
		return Vector2(9.0, 0.3)
	if shop_manager.has_upgrade(&"peeler_2"):
		return Vector2(8.0, 0.4)
	if shop_manager.has_upgrade(&"peeler_1"):
		return Vector2(7.0, 0.5)
	if shop_manager.has_upgrade(&"knife_kitchen"):
		return Vector2(6.0, 1.0)
	return Vector2(5.0, 1.3)

func get_effective_tremor() -> float:
	var base: float = float(saved_settings.get("tremor", 0.35))
	if shop_manager != null and shop_manager.has_upgrade(&"tea_2"):
		return 0.0
	if shop_manager != null and shop_manager.has_upgrade(&"tea_1"):
		base *= 0.5
	if tea_calm_timer > 0.0:
		base *= 0.25
	return clampf(base, 0.0, 1.0)

func save_now() -> void:
	var payload: Dictionary = {
		"money": shop_manager.money if shop_manager != null else 0,
		"xp": xp,
		"rank": rank,
		"total_submitted": total_submitted,
		"school_total": school_total,
		"current_location": str(current_location.id) if current_location != null else "gym",
		"location_progress": location_progress.duplicate(),
		"purchased_upgrades": shop_manager.export_purchased_list() if shop_manager != null else [],
		"completed_orders": completed_orders.duplicate(),
		"stats_clean_no_defect": stats_clean_no_defect,
		"stats_high_quality": stats_high_quality,
		"stats_streak_max": stats_streak_max,
		"crane_enabled": crane_enabled,
		"radio_enabled": radio_enabled,
		"flashlight_enabled": flashlight_enabled,
		"settings": saved_settings.duplicate(),
	}
	SaveSystem.write_save(payload)

func reset_all_progress() -> void:
	var fresh: Dictionary = SaveSystem.reset_save()
	xp = 0
	rank = 1
	total_submitted = 0
	school_total = 0
	stats_clean_no_defect = 0
	stats_high_quality = 0
	stats_streak_max = 0
	location_progress = {"gym": 0, "canteen": 0, "cellar": 0}
	completed_orders.clear()
	cart_buffer_count = 0
	crane_enabled = true
	radio_enabled = true
	flashlight_enabled = false
	streak_count = 0
	streak_timer = 0.0
	saved_settings = (fresh.get("settings", {}) as Dictionary).duplicate()
	if shop_manager != null:
		shop_manager.import_purchased_list([])
		shop_manager.completed_orders = completed_orders
		shop_manager.set_money(0)
	load_location(&"gym")
	stats_updated.emit()
