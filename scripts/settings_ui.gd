extends Control

var _gm: GameManager = null
var _on_close: Callable = Callable()
var _on_changed: Callable = Callable()
var _on_reset: Callable = Callable()

var _s_sens: HSlider = null
var _s_tremor: HSlider = null
var _s_sfx: HSlider = null
var _s_music: HSlider = null
var _opt_touch: OptionButton = null
var _opt_quality: OptionButton = null

func setup(gm: GameManager, on_close: Callable, on_changed: Callable, on_reset: Callable) -> void:
	_gm = gm
	_on_close = on_close
	_on_changed = on_changed
	_on_reset = on_reset

func _ready() -> void:
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0.05, 0.05, 0.05, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 440)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.18, 0.16, 0.14, 0.98)
	style.border_color = Color(0.75, 0.62, 0.34)
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.content_margin_left = 24
	style.content_margin_right = 24
	style.content_margin_top = 18
	style.content_margin_bottom = 18
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)

	var hdr: HBoxContainer = HBoxContainer.new()
	vb.add_child(hdr)
	var title: Label = Label.new()
	title.text = "НАСТРОЙКИ"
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

	_s_sens = _add_slider(vb, "Чувствительность:", 0.25, 3.0, 0.05)
	_s_tremor = _add_slider(vb, "Тремор рук:", 0.0, 1.0, 0.05)
	_s_sfx = _add_slider(vb, "Громкость SFX:", 0.0, 1.0, 0.05)
	_s_music = _add_slider(vb, "Громкость радио:", 0.0, 1.0, 0.05)

	var hb_touch: HBoxContainer = HBoxContainer.new()
	vb.add_child(hb_touch)
	var lt: Label = Label.new()
	lt.text = "Сенсор (TouchUI):"
	lt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb_touch.add_child(lt)
	_opt_touch = OptionButton.new()
	_opt_touch.add_item("Авто", 0)
	_opt_touch.add_item("Вкл", 1)
	_opt_touch.add_item("Выкл", 2)
	_opt_touch.item_selected.connect(func(_i: int) -> void: _push_values())
	hb_touch.add_child(_opt_touch)

	var hb_q: HBoxContainer = HBoxContainer.new()
	vb.add_child(hb_q)
	var lq: Label = Label.new()
	lq.text = "Качество:"
	lq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb_q.add_child(lq)
	_opt_quality = OptionButton.new()
	_opt_quality.add_item("Низкое", 0)
	_opt_quality.add_item("Среднее", 1)
	_opt_quality.add_item("Высокое", 2)
	_opt_quality.item_selected.connect(func(_i: int) -> void: _push_values())
	hb_q.add_child(_opt_quality)

	var reset_btn: Button = Button.new()
	reset_btn.text = "Сбросить весь прогресс"
	reset_btn.pressed.connect(func() -> void:
		if _on_reset.is_valid():
			_on_reset.call()
	)
	vb.add_child(reset_btn)

func refresh() -> void:
	if _gm == null:
		return
	var s: Dictionary = _gm.saved_settings
	_s_sens.set_value_no_signal(float(s.get("sensitivity", 1.0)))
	_s_tremor.set_value_no_signal(float(s.get("tremor", 0.35)))
	_s_sfx.set_value_no_signal(float(s.get("sfx_volume", 0.8)))
	_s_music.set_value_no_signal(float(s.get("music_volume", 0.45)))
	_opt_touch.select(clampi(int(s.get("touch_mode", 0)), 0, 2))
	_opt_quality.select(clampi(int(s.get("quality", 1)), 0, 2))

func _add_slider(parent: VBoxContainer, txt: String, mn: float, mx: float, step: float) -> HSlider:
	var hb: HBoxContainer = HBoxContainer.new()
	parent.add_child(hb)
	var l: Label = Label.new()
	l.text = txt
	l.custom_minimum_size = Vector2(190, 0)
	hb.add_child(l)
	var sl: HSlider = HSlider.new()
	sl.min_value = mn
	sl.max_value = mx
	sl.step = step
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.value_changed.connect(func(_v: float) -> void: _push_values())
	hb.add_child(sl)
	return sl

func _push_values() -> void:
	if _gm == null:
		return
	var s: Dictionary = _gm.saved_settings
	s["sensitivity"] = _s_sens.value
	s["tremor"] = _s_tremor.value
	s["sfx_volume"] = _s_sfx.value
	s["music_volume"] = _s_music.value
	s["touch_mode"] = _opt_touch.selected
	s["quality"] = _opt_quality.selected
	if _on_changed.is_valid():
		_on_changed.call()
