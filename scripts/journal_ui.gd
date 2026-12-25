extends Control

var _gm: GameManager = null
var _on_close: Callable = Callable()
var _on_finish: Callable = Callable()
var _on_select_loc: Callable = Callable()

var _body_label: Label = null
var _orders_box: VBoxContainer = null
var _locs_box: HBoxContainer = null
var _report_label: Label = null

func setup(gm: GameManager, on_close: Callable, on_finish: Callable, on_select_loc: Callable) -> void:
	_gm = gm
	_on_close = on_close
	_on_finish = on_finish
	_on_select_loc = on_select_loc

func _ready() -> void:
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0.05, 0.05, 0.05, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(720, 480)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.20, 0.17, 0.13, 0.98)
	style.border_color = Color(0.78, 0.62, 0.30)
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 16
	style.content_margin_bottom = 16
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)

	var hdr: HBoxContainer = HBoxContainer.new()
	vb.add_child(hdr)
	var title: Label = Label.new()
	title.text = "ЖУРНАЛ ДЕЖУРСТВ И ПРИКАЗЫ"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.95, 0.80, 0.42))
	hdr.add_child(title)
	var close_btn: Button = Button.new()
	close_btn.text = "Закрыть"
	close_btn.pressed.connect(func() -> void:
		if _on_close.is_valid():
			_on_close.call()
	)
	hdr.add_child(close_btn)

	_body_label = Label.new()
	_body_label.add_theme_font_size_override("font_size", 15)
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_body_label)

	_report_label = Label.new()
	_report_label.add_theme_font_size_override("font_size", 15)
	_report_label.add_theme_color_override("font_color", Color(0.45, 0.95, 0.55))
	_report_label.visible = false
	vb.add_child(_report_label)

	var ord_title: Label = Label.new()
	ord_title.text = "Приказы завхоза:"
	ord_title.add_theme_font_size_override("font_size", 16)
	ord_title.add_theme_color_override("font_color", Color(0.92, 0.78, 0.42))
	vb.add_child(ord_title)

	_orders_box = VBoxContainer.new()
	vb.add_child(_orders_box)

	var loc_title: Label = Label.new()
	loc_title.text = "Локации:"
	loc_title.add_theme_font_size_override("font_size", 16)
	loc_title.add_theme_color_override("font_color", Color(0.92, 0.78, 0.42))
	vb.add_child(loc_title)

	_locs_box = HBoxContainer.new()
	_locs_box.add_theme_constant_override("separation", 10)
	vb.add_child(_locs_box)

	var archive: Label = Label.new()
	archive.text = "Архивная справка (записки брата Пашки): ходят слухи про кружок кулинаров в подвале и три финала трудовой четверти — доска почёта, поварское ПТУ или летний лагерь."
	archive.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	archive.add_theme_font_size_override("font_size", 12)
	archive.add_theme_color_override("font_color", Color(0.72, 0.68, 0.60))
	vb.add_child(archive)

	var fin_btn: Button = Button.new()
	fin_btn.text = "Сдать смену (итоги)"
	fin_btn.pressed.connect(func() -> void:
		if _on_finish.is_valid():
			_on_finish.call()
	)
	vb.add_child(fin_btn)

func refresh() -> void:
	if _gm == null or _body_label == null:
		return
	_report_label.visible = false
	var next_xp: int = _gm.xp_for_rank(mini(21, _gm.rank + 1))
	_body_label.text = "Звание %d/21: %s
Опыт: %d XP (следующее звание: %d XP)
Всего сдано: %d  |  План школы: %d / 1 000 000" % [
		_gm.rank, _gm.get_rank_title(), _gm.xp, next_xp, _gm.total_submitted, _gm.school_total
	]

	for c: Node in _orders_box.get_children():
		c.queue_free()
	for ord: Dictionary in _gm.get_orders_status():
		var l: Label = Label.new()
		var mark: String = "[✓]" if bool(ord["done"]) else "[ ]"
		l.text = "%s %s — %s" % [mark, str(ord["title"]), str(ord["desc"])]
		l.add_theme_font_size_override("font_size", 14)
		l.add_theme_color_override("font_color", Color(0.48, 0.92, 0.56) if bool(ord["done"]) else Color(0.88, 0.86, 0.80))
		_orders_box.add_child(l)

	for c2: Node in _locs_box.get_children():
		c2.queue_free()
	for loc: LocationData in _gm.locations:
		var unlocked: bool = _gm.is_location_unlocked(loc)
		var b: Button = Button.new()
		var done: int = int(_gm.location_progress.get(str(loc.id), 0))
		if unlocked:
			b.text = "%s (%d/%d)" % [loc.display_name, done, loc.quota]
			var lid: StringName = loc.id
			b.pressed.connect(func() -> void:
				if _on_select_loc.is_valid():
					_on_select_loc.call(lid)
			)
		else:
			b.text = "%s [Зв.%d / %d шт]" % [loc.display_name, loc.unlock_rank, loc.unlock_submitted]
			b.disabled = true
		_locs_box.add_child(b)

func show_report(report: Dictionary) -> void:
	refresh()
	_report_label.visible = true
	_report_label.text = "ОТЧЁТ ПО СМЕНЕ (%s): принято %d, брак %d, доход +%d ₽, штрафы −%d ₽, итог %d ₽, время %d с." % [
		str(report.get("location", "")),
		int(report.get("accepted", 0)),
		int(report.get("defects", 0)),
		int(report.get("earned", 0)),
		int(report.get("penalties", 0)),
		int(report.get("net", 0)),
		int(report.get("time_sec", 0)),
	]
