class_name ShopManager
extends Node

signal money_changed(new_amount: int)
signal upgrade_purchased(upgrade_id: StringName)

var catalog: Array[UpgradeData] = []
var purchased: Dictionary = {}
var money: int = 0
var completed_orders: Array[int] = []

func _ready() -> void:
	_build_catalog()

func _build_catalog() -> void:
	catalog.clear()
	# Category 0: ИНСТРУМЕНТЫ (6 items = 2460 ₽)
	catalog.append(UpgradeData.create_item(&"knife_kitchen", &"", "Нож кухонный", "Шире срез (r=6), урон мякоти ×1.0 вместо ×1.3.", 60, 0, &"tool", 6.0, 1.0, 0))
	catalog.append(UpgradeData.create_item(&"peeler_1", &"knife_kitchen", "Овощечистка I", "Аккуратный срез (r=7), урон мякоти ×0.5.", 150, 0, &"tool", 7.0, 0.5, 0))
	catalog.append(UpgradeData.create_item(&"peeler_2", &"peeler_1", "Овощечистка II", "Широкое лезвие (r=8), урон мякоти ×0.4.", 400, 0, &"tool", 8.0, 0.4, 1))
	catalog.append(UpgradeData.create_item(&"peeler_3", &"peeler_2", "Овощечистка III", "Легендарная экономка (r=9), урон ×0.3.", 900, 0, &"tool", 9.0, 0.3, 2))
	catalog.append(UpgradeData.create_item(&"streak_bonus", &"", "Бонус за серию", "Таймер 25 с на клубень: множитель оплаты до ×1.5.", 250, 0, &"streak", 1.5, 25.0, 0))
	catalog.append(UpgradeData.create_item(&"eye_metric", &"", "Глазомер", "Подсвечивает пульсирующим контуром остатки кожуры.", 700, 0, &"highlight", 1.0, 0.0, 0))

	# Category 1: ПЕРЕНОСКА (5 items = 3020 ₽)
	catalog.append(UpgradeData.create_item(&"hands_1", &"", "Руки I", "Авто-подбор следующего клубня в очередь (до 2).", 80, 1, &"auto_queue", 2.0, 0.0, 0))
	catalog.append(UpgradeData.create_item(&"hands_2", &"hands_1", "Руки II", "Расширенная очередь авто-подбора (до 3).", 220, 1, &"auto_queue", 3.0, 0.0, 0))
	catalog.append(UpgradeData.create_item(&"bucket_carry", &"", "Ведро", "Переносная пачка до 5 готовых клубней и быстрая сдача.", 120, 1, &"bucket_carry", 5.0, 0.0, 0))
	catalog.append(UpgradeData.create_item(&"cart", &"", "Тележка", "Буфер до 6 мешков × 20 клубней и стопка мешков у стола.", 600, 1, &"cart", 120.0, 6.0, 1))
	catalog.append(UpgradeData.create_item(&"leaf_vacuum", &"", "Садовый пылесос", "Притягивает активные клубни в радиусе 3 м к баку.", 2000, 1, &"vacuum", 3.0, 0.0, 2))

	# Category 2: ТЫ САМ (5 items = 1630 ₽) — jacket & flashlight strictly order_gate=0!
	catalog.append(UpgradeData.create_item(&"jacket", &"", "Куртка-бушлат", "Снимает замедление ножа от холода в Овощехранилище.", 180, 2, &"jacket", 1.0, 0.0, 0))
	catalog.append(UpgradeData.create_item(&"tea_1", &"", "Крепкий чай I", "Уменьшает тремор рук на 50%.", 100, 2, &"tea", 0.5, 0.0, 0))
	catalog.append(UpgradeData.create_item(&"tea_2", &"tea_1", "Крепкий чай II", "Полностью убирает тремор рук (−100%).", 300, 2, &"tea", 1.0, 0.0, 0))
	catalog.append(UpgradeData.create_item(&"muscle_memory", &"", "Мышечная память", "При зажатой чистке слегка доводит нож к ближайшей кожуре.", 800, 2, &"muscle_memory", 1.0, 0.0, 0))
	catalog.append(UpgradeData.create_item(&"flashlight", &"", "Фонарик", "Автоматически спасает во время бурь и отключений света.", 250, 2, &"flashlight", 1.0, 0.0, 0))

	# Category 3: ЗАЛ (4 original items = 1230 ₽ + NEW Crane = 3500 ₽ -> total 4730 ₽; grand total = 11 840 ₽)
	catalog.append(UpgradeData.create_item(&"good_table", &"", "Нормальный стол", "Через 1 с сам сдаёт готовые клубни (>=85%) со стола.", 350, 3, &"good_table", 1.0, 0.0, 0))
	catalog.append(UpgradeData.create_item(&"bright_lamp", &"", "Лампа поярче", "Яркий ровный свет над столом без мигания.", 180, 3, &"lamp", 1.6, 0.0, 0))
	catalog.append(UpgradeData.create_item(&"wide_bucket", &"", "Корыто широкое", "Увеличивает радиус зоны сдачи в 1.6 раза.", 300, 3, &"wide_bucket", 1.6, 0.0, 0))
	catalog.append(UpgradeData.create_item(&"radio", &"", "Радио", "Включает переключаемое lo-fi радио в зале.", 400, 3, &"radio", 1.0, 0.0, 0))
	catalog.append(UpgradeData.create_item(&"crane_loader", &"", "Кран-балка «Завхоз-М»", "3D-кран под балкой: возит клубни к столу и каждые 8 с сам сдаёт очищенный мешок (+доход и XP). Можно вкл/выкл.", 3500, 3, &"crane", 8.0, 1.0, 0))

func get_item(upgrade_id: StringName) -> UpgradeData:
	for item: UpgradeData in catalog:
		if item.id == upgrade_id:
			return item
	return null

func has_upgrade(upgrade_id: StringName) -> bool:
	return purchased.has(str(upgrade_id))

func set_money(amount: int) -> void:
	money = maxi(0, amount)
	money_changed.emit(money)

func add_money(delta: int) -> void:
	money = maxi(0, money + delta)
	money_changed.emit(money)

func can_buy(upgrade_id: StringName) -> bool:
	var item: UpgradeData = get_item(upgrade_id)
	if item == null:
		return false
	if has_upgrade(upgrade_id):
		return false
	if item.requires_id != &"" and not has_upgrade(item.requires_id):
		return false
	if item.order_gate > 0 and not completed_orders.has(item.order_gate):
		return false
	return money >= item.price

func get_lock_reason(upgrade_id: StringName) -> String:
	var item: UpgradeData = get_item(upgrade_id)
	if item == null:
		return "Не найден"
	if has_upgrade(upgrade_id):
		return "Куплено"
	if item.requires_id != &"" and not has_upgrade(item.requires_id):
		var req: UpgradeData = get_item(item.requires_id)
		var req_name: String = req.display_name if req != null else str(item.requires_id)
		return "Сначала: %s" % req_name
	if item.order_gate > 0 and not completed_orders.has(item.order_gate):
		return "Приказ №%d" % item.order_gate
	if money < item.price:
		return "Не хватает %d ₽" % (item.price - money)
	return ""

func buy(upgrade_id: StringName) -> bool:
	if not can_buy(upgrade_id):
		return false
	var item: UpgradeData = get_item(upgrade_id)
	money = maxi(0, money - item.price)
	purchased[str(upgrade_id)] = true
	money_changed.emit(money)
	upgrade_purchased.emit(upgrade_id)
	return true

func export_purchased_list() -> Array:
	var arr: Array = []
	for k: Variant in purchased.keys():
		arr.append(str(k))
	return arr

func import_purchased_list(arr: Array) -> void:
	purchased.clear()
	for k: Variant in arr:
		purchased[str(k)] = true
