extends Control

var _top_left: Label = null
var _top_right: Label = null
var _bottom_center: Label = null
var _subtitle: Label = null
var _cursor_dot: ColorRect = null
var _sub_timer: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var tl_panel: PanelContainer = _make_chip()
	tl_panel.position = Vector2(14, 14)
	add_child(tl_panel)
	_top_left = Label.new()
	_top_left.add_theme_font_size_override("font_size", 16)
	_top_left.add_theme_color_override("font_color", Color(0.97, 0.94, 0.85))
	tl_panel.add_child(_top_left)

	var tr_panel: PanelContainer = _make_chip()
	tr_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr_panel.offset_left = -310
	tr_panel.offset_right = -14
	tr_panel.offset_top = 14
	tr_panel.offset_bottom = 86
	add_child(tr_panel)
	_top_right = Label.new()
	_top_right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_top_right.add_theme_font_size_override("font_size", 15)
	_top_right.add_theme_color_override("font_color", Color(0.92, 0.84, 0.56))
	tr_panel.add_child(_top_right)

	_bottom_center = Label.new()
	_bottom_center.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_bottom_center.offset_left = -280
	_bottom_center.offset_right = 280
	_bottom_center.offset_top = -54
	_bottom_center.offset_bottom = -20
	_bottom_center.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bottom_center.add_theme_font_size_override("font_size", 16)
	_bottom_center.add_theme_color_override("font_color", Color(1.0, 0.98, 0.90))
	add_child(_bottom_center)

	_subtitle = Label.new()
	_subtitle.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_subtitle.offset_left = -360
	_subtitle.offset_right = 360
	_subtitle.offset_top = -92
	_subtitle.offset_bottom = -58
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.add_theme_font_size_override("font_size", 15)
	_subtitle.add_theme_color_override("font_color", Color(1.0, 0.86, 0.42))
	add_child(_subtitle)

	_cursor_dot = ColorRect.new()
	_cursor_dot.size = Vector2(10, 10)
	_cursor_dot.color = Color(1.0, 0.85, 0.30, 0.90)
	_cursor_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cursor_dot.position = get_viewport().get_visible_rect().size * 0.5 - _cursor_dot.size * 0.5
	add_child(_cursor_dot)

func _process(delta: float) -> void:
	if _sub_timer > 0.0:
		_sub_timer = maxf(0.0, _sub_timer - delta)
		if _sub_timer == 0.0 and _subtitle != null:
			_subtitle.text = ""

func set_cursor_pos(pos: Vector2) -> void:
	if _cursor_dot != null:
		_cursor_dot.position = pos - _cursor_dot.size * 0.5

func show_subtitle(text: String) -> void:
	if _subtitle != null:
		_subtitle.text = text
		_sub_timer = 3.8

func update_values(info: Dictionary) -> void:
	var money: int = int(info.get("money", 0))
	var rank: int = int(info.get("rank", 1))
	var rank_title: String = str(info.get("rank_title", "Дежурный"))
	var loc_name: String = str(info.get("location", "Спортзал"))
	var done: int = int(info.get("done", 0))
	var quota: int = int(info.get("quota", 150))
	var streak: int = int(info.get("streak", 0))
	var smult: float = float(info.get("streak_mult", 1.0))
	var crane_on: bool = bool(info.get("crane_on", false))
	var held_pct: float = float(info.get("held_pct", -1.0))
	var held_w: float = float(info.get("held_w", 0.0))
	var prompt: String = str(info.get("prompt", ""))

	var line1: String = "%d ₽  |  Звание %d: %s" % [money, rank, rank_title]
	var line2: String = "%s: %d / %d" % [loc_name, done, quota]
	if streak > 0:
		line2 += "  |  Серия ×%.1f" % smult
	if crane_on:
		line2 += "  |  Кран: ВКЛ"
	_top_left.text = line1 + "
" + line2

	if held_pct >= 0.0:
		_top_right.text = "Клубень: %.0f г
Чистка: %.1f%% (цель ≥85%%)" % [held_w, held_pct]
	else:
		_top_right.text = "J — Журнал  •  B — Хозблок
Esc — Настройки"

	_bottom_center.text = prompt

func _make_chip() -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = Color(0.11, 0.10, 0.09, 0.72)
	s.set_corner_radius_all(8)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p
