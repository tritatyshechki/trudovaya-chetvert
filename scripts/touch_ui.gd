extends Control

var _player: PlayerController = null
var _on_journal: Callable = Callable()
var _on_shop: Callable = Callable()
var _on_settings: Callable = Callable()
var _on_eye: Callable = Callable()

var _move_finger: int = -1
var _look_finger: int = -1
var _joy_center: Vector2 = Vector2(120, 580)
var _joy_radius: float = 72.0
var _joy_base: ColorRect = null
var _joy_knob: ColorRect = null
var _btn_mode: Button = null
var _btn_eye: Button = null
var _portrait_banner: Label = null
var _peel_mode: bool = true

func setup(p: PlayerController, on_j: Callable, on_s: Callable, on_set: Callable, on_e: Callable) -> void:
	_player = p
	_on_journal = on_j
	_on_shop = on_s
	_on_settings = on_set
	_on_eye = on_e

func set_has_eye(has_eye: bool) -> void:
	if _btn_eye != null:
		_btn_eye.visible = has_eye

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_joy_base = ColorRect.new()
	_joy_base.size = Vector2(_joy_radius * 2.0, _joy_radius * 2.0)
	_joy_base.color = Color(0.9, 0.85, 0.72, 0.16)
	_joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_joy_base)

	_joy_knob = ColorRect.new()
	_joy_knob.size = Vector2(56, 56)
	_joy_knob.color = Color(0.95, 0.78, 0.35, 0.52)
	_joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_joy_knob)

	var top_bar: HBoxContainer = HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 8)
	top_bar.position = Vector2(14, 96)
	add_child(top_bar)

	top_bar.add_child(_make_btn("ЖУРНАЛ", Callable(self, "_call_journal")))
	top_bar.add_child(_make_btn("ХОЗБЛОК", Callable(self, "_call_shop")))
	top_bar.add_child(_make_btn("⚙", Callable(self, "_call_settings")))
	_btn_eye = _make_btn("ГЛАЗ", Callable(self, "_call_eye"))
	_btn_eye.visible = false
	top_bar.add_child(_btn_eye)

	var right_bar: VBoxContainer = VBoxContainer.new()
	right_bar.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	right_bar.offset_left = -156
	right_bar.offset_right = -16
	right_bar.offset_top = -230
	right_bar.offset_bottom = -20
	right_bar.add_theme_constant_override("separation", 8)
	add_child(right_bar)

	_btn_mode = _make_btn("ЧИСТКА", Callable(self, "_toggle_mode"))
	right_bar.add_child(_btn_mode)
	right_bar.add_child(_make_btn("ВЗЯТЬ", Callable(self, "_call_interact")))
	right_bar.add_child(_make_btn("БРОСОК", Callable(self, "_call_drop")))

	_portrait_banner = Label.new()
	_portrait_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_portrait_banner.offset_left = -190
	_portrait_banner.offset_right = 190
	_portrait_banner.offset_top = 12
	_portrait_banner.offset_bottom = 44
	_portrait_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_portrait_banner.text = "Поверните телефон горизонтально"
	_portrait_banner.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	_portrait_banner.visible = false
	add_child(_portrait_banner)

	_layout_joystick()

func _process(_delta: float) -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if _portrait_banner != null:
		_portrait_banner.visible = vp.y > vp.x
	_layout_joystick()

func _layout_joystick() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var left_pad: float = 28.0
	if safe.size.x > 0 and safe.position.x > 0:
		left_pad = maxf(28.0, float(safe.position.x) * 0.25)
	_joy_center = Vector2(left_pad + _joy_radius, vp.y - _joy_radius - 32.0)
	if _joy_base != null:
		_joy_base.position = _joy_center - _joy_base.size * 0.5
	if _joy_knob != null and _move_finger == -1:
		_joy_knob.position = _joy_center - _joy_knob.size * 0.5

func _input(event: InputEvent) -> void:
	if not visible or _player == null or not _player.gameplay_active or _player.menu_open:
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var split_x: float = vp.x * 0.42

	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st.pressed:
			if st.position.x < split_x and _move_finger == -1:
				_move_finger = st.index
			elif st.position.x >= split_x and _look_finger == -1:
				# Do not swallow right-side UI buttons
				if st.position.x < vp.x - 160.0 or st.position.y < vp.y - 236.0:
					_look_finger = st.index
					_player.handle_touch_look_start(st.position)
		else:
			if st.index == _move_finger:
				_move_finger = -1
				_player.set_touch_move(Vector2.ZERO)
				_joy_knob.position = _joy_center - _joy_knob.size * 0.5
			elif st.index == _look_finger:
				_look_finger = -1
				_player.handle_touch_look_end()
	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event as InputEventScreenDrag
		if sd.index == _move_finger:
			var d: Vector2 = sd.position - _joy_center
			if d.length() > _joy_radius:
				d = d.normalized() * _joy_radius
			_joy_knob.position = _joy_center + d - _joy_knob.size * 0.5
			_player.set_touch_move(d / _joy_radius)
		elif sd.index == _look_finger:
			_player.handle_touch_look_drag(sd.position, sd.relative)

func _make_btn(txt: String, cb: Callable) -> Button:
	var b: Button = Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(92, 48)
	b.add_theme_font_size_override("font_size", 14)
	b.pressed.connect(cb)
	return b

func _toggle_mode() -> void:
	_peel_mode = not _peel_mode
	_btn_mode.text = "ЧИСТКА" if _peel_mode else "ВРАЩЕНИЕ"
	if _player != null:
		_player.set_touch_peel_mode(_peel_mode)

func _call_interact() -> void:
	if _player != null:
		_player.try_interact()

func _call_drop() -> void:
	if _player != null:
		_player.drop_held_potato()

func _call_journal() -> void:
	if _on_journal.is_valid():
		_on_journal.call()

func _call_shop() -> void:
	if _on_shop.is_valid():
		_on_shop.call()

func _call_settings() -> void:
	if _on_settings.is_valid():
		_on_settings.call()

func _call_eye() -> void:
	if _on_eye.is_valid():
		_on_eye.call()
