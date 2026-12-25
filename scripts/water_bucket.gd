class_name WaterBucket
extends Area3D

signal potato_entered(potato: Potato)

@onready var indicator_green: MeshInstance3D = $IndicatorGreen
@onready var indicator_red: MeshInstance3D = $IndicatorRed
@onready var trigger_shape: CollisionShape3D = $CollisionShape3D
@onready var rim_mesh: MeshInstance3D = $RimMesh

var _green_mat: StandardMaterial3D = null
var _red_mat: StandardMaterial3D = null
var _flash_timer: float = 0.0
var _wide_mode: bool = false

func _ready() -> void:
	collision_layer = 0
	collision_mask = 4
	body_entered.connect(_on_body_entered)
	_setup_lamp_materials()

func _process(delta: float) -> void:
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		if _flash_timer == 0.0:
			_set_lamp_state(false, false)

func _setup_lamp_materials() -> void:
	_green_mat = StandardMaterial3D.new()
	_green_mat.albedo_color = Color(0.16, 0.35, 0.18)
	_green_mat.emission_enabled = false
	_green_mat.emission = Color(0.18, 0.95, 0.32)
	_green_mat.emission_energy_multiplier = 2.4
	indicator_green.material_override = _green_mat

	_red_mat = StandardMaterial3D.new()
	_red_mat.albedo_color = Color(0.38, 0.14, 0.14)
	_red_mat.emission_enabled = false
	_red_mat.emission = Color(1.0, 0.22, 0.18)
	_red_mat.emission_energy_multiplier = 2.4
	indicator_red.material_override = _red_mat

func flash_result(accepted: bool) -> void:
	_flash_timer = 0.85
	_set_lamp_state(accepted, not accepted)

func _set_lamp_state(green_on: bool, red_on: bool) -> void:
	if _green_mat != null:
		_green_mat.emission_enabled = green_on
		_green_mat.albedo_color = Color(0.22, 0.95, 0.36) if green_on else Color(0.16, 0.35, 0.18)
	if _red_mat != null:
		_red_mat.emission_enabled = red_on
		_red_mat.albedo_color = Color(1.0, 0.25, 0.2) if red_on else Color(0.38, 0.14, 0.14)

func set_wide(enabled: bool) -> void:
	if _wide_mode == enabled:
		return
	_wide_mode = enabled
	var mult: float = 1.6 if enabled else 1.0
	if trigger_shape != null and trigger_shape.shape is CylinderShape3D:
		var cyl: CylinderShape3D = trigger_shape.shape as CylinderShape3D
		cyl.radius = 0.34 * mult
	if rim_mesh != null:
		rim_mesh.scale = Vector3(mult, 1.0, mult)

func _on_body_entered(body: Node3D) -> void:
	var p: Potato = body as Potato
	if p == null or p.freeze or p.submitted:
		return
	potato_entered.emit(p)
