extends Control

var _on_start: Callable = Callable()

func setup(on_start: Callable) -> void:
	_on_start = on_start

func _ready() -> void:
	var bg: ColorRect = ColorRect.new()
	bg.color = Color(0.10, 0.09, 0.08, 0.90)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.18, 0.15, 0.12, 0.98)
	style.border_color = Color(0.85, 0.64, 0.25, 1.0)
	style.set_border_width_all(3)
	style.set_corner_radius_all(14)
	style.content_margin_left = 34
	style.content_margin_right = 34
	style.content_margin_top = 28
	style.content_margin_bottom = 28
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	panel.add_child(vb)

	var title: Label = Label.new()
	title.text = "ТРУДОВАЯ ЧЕТВЕРТЬ"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", Color(0.95, 0.80, 0.42))
	vb.add_child(title)

	var sub: Label = Label.new()
	sub.text = "Школьный симулятор чистки картошки • Godot 4.3"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", Color(0.82, 0.78, 0.70))
	vb.add_child(sub)

	var hint: Label = Label.new()
	hint.text = "ПК: WASD — ход, E — взять, ЛКМ — чистить, ПКМ — крутить, G — бросить, J — журнал, B — Хозблок
Телефон: левый джойстик + правая зона (тумблер ЧИСТКА / ВРАЩЕНИЕ)"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.70, 0.67, 0.60))
	vb.add_child(hint)

	var btn: Button = Button.new()
	btn.text = "НАЧАТЬ СМЕНУ"
	btn.custom_minimum_size = Vector2(260, 56)
	btn.add_theme_font_size_override("font_size", 22)
	btn.pressed.connect(_handle_start)
	vb.add_child(btn)

func _handle_start() -> void:
	if _on_start.is_valid():
		_on_start.call()
