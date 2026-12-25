extends Control

const CAT_NAMES: Array[String] = ["ИНСТРУМЕНТЫ", "ПЕРЕНОСКА", "ТЫ САМ", "ЗАЛ"]

var _shop: ShopManager = null
var _gm: GameManager = null
var _on_close: Callable = Callable()
var _on_toggle_crane: Callable = Callable()
var _selected_cat: int = 0

var _money_label: Label = null
var _list_box: VBoxContainer = null
var _cat_btns: Array[Button] = []

func setup(shop: ShopManager, gm: GameManager, on_close: Callable, on_toggle_crane: Callable) -> void:
	_shop = shop
	_gm = gm
	_on_close = on_close
	_on_toggle_crane = on_toggle_crane

func _ready() -> void:
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0.05, 0.05, 0.05, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(780, 520)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.16, 0.14, 0.12, 0.98)
	style.border_color = Color(0.85, 0.64, 0.25)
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
	title.text = "ХОЗБЛОК"
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(0.95, 0.80, 0.42))
	hdr.add_child(title)

	_money_label = Label.new()
	_money_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_money_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_money_label.add_theme_font_size_override("font_size", 20)
	_money_label.add_theme_color_override("font_color", Color(0.50, 0.94, 0.56))
	hdr.add_child(_money_label)

	var close_btn: Button = Button.new()
	close_btn.text = "Закрыть"
	close_btn.pressed.connect(func() -> void:
		if _on_close.is_valid():
			_on_close.call()
	)
	hdr.add_child(close_btn)

	var tabs: HBoxContainer = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	vb.add_child(tabs)
	_cat_btns.clear()
	for ci: int in range(CAT_NAMES.size()):
		var tb: Button = Button.new()
		tb.text = CAT_NAMES[ci]
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var idx: int = ci
		tb.pressed.connect(func() -> void:
			_selected_cat = idx
			refresh()
		)
		tabs.add_child(tb)
		_cat_btns.append(tb)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_list_box)

func refresh() -> void:
	if _shop == null or _gm == null or _list_box == null:
		return
	_money_label.text = "Баланс: %d ₽" % _shop.money

	for ci: int in range(_cat_btns.size()):
		_cat_btns[ci].disabled = (ci == _selected_cat)

	for c: Node in _list_box.get_children():
		c.queue_free()

	for item: UpgradeData in _shop.catalog:
		if item.category != _selected_cat:
			continue
		var row: PanelContainer = PanelContainer.new()
		var rstyle: StyleBoxFlat = StyleBoxFlat.new()
		var owned: bool = _shop.has_upgrade(item.id)
		rstyle.bg_color = Color(0.20, 0.28, 0.20, 0.90) if owned else Color(0.24, 0.21, 0.17, 0.95)
		rstyle.set_corner_radius_all(8)
		rstyle.content_margin_left = 12
		rstyle.content_margin_right = 12
		rstyle.content_margin_top = 8
		rstyle.content_margin_bottom = 8
		row.add_theme_stylebox_override("panel", rstyle)
		_list_box.add_child(row)

		var hb: HBoxContainer = HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		row.add_child(hb)

		var info: VBoxContainer = VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(info)

		var nm: Label = Label.new()
		nm.text = "%s — %d ₽" % [item.display_name, item.price]
		nm.add_theme_font_size_override("font_size", 16)
		nm.add_theme_color_override("font_color", Color(0.98, 0.92, 0.72))
		info.add_child(nm)

		var ds: Label = Label.new()
		ds.text = item.description
		ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ds.add_theme_font_size_override("font_size", 13)
		ds.add_theme_color_override("font_color", Color(0.82, 0.80, 0.75))
		info.add_child(ds)

		if item.id == &"crane_loader" and owned:
			var tbtn: Button = Button.new()
			tbtn.custom_minimum_size = Vector2(145, 44)
			tbtn.text = "КРАН: ВКЛ" if _gm.crane_enabled else "КРАН: ВЫКЛ"
			tbtn.pressed.connect(func() -> void:
				if _on_toggle_crane.is_valid():
					_on_toggle_crane.call()
			)
			hb.add_child(tbtn)
		else:
			var buy_btn: Button = Button.new()
			buy_btn.custom_minimum_size = Vector2(145, 44)
			if _shop.can_buy(item.id):
				buy_btn.text = "Купить"
				var uid: StringName = item.id
				buy_btn.pressed.connect(func() -> void:
					_shop.buy(uid)
					refresh()
				)
			else:
				buy_btn.text = _shop.get_lock_reason(item.id)
				buy_btn.disabled = true
			hb.add_child(buy_btn)
