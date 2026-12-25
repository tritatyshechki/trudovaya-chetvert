class_name UpgradeData
extends Resource

@export var id: StringName = &""
@export var requires_id: StringName = &""
@export var display_name: String = ""
@export var description: String = ""
@export var price: int = 0
@export var category: int = 0
@export var max_level: int = 1
@export var effect_id: StringName = &""
@export var effect_value: float = 0.0
@export var secondary_value: float = 0.0
@export var order_gate: int = 0

static func create_item(
	p_id: StringName,
	p_requires_id: StringName,
	p_name: String,
	p_desc: String,
	p_price: int,
	p_category: int,
	p_effect_id: StringName,
	p_effect_value: float = 1.0,
	p_secondary_value: float = 0.0,
	p_order_gate: int = 0
) -> UpgradeData:
	var item: UpgradeData = UpgradeData.new()
	item.id = p_id
	item.requires_id = p_requires_id
	item.display_name = p_name
	item.description = p_desc
	item.price = p_price
	item.category = p_category
	item.max_level = 1
	item.effect_id = p_effect_id
	item.effect_value = p_effect_value
	item.secondary_value = p_secondary_value
	item.order_gate = p_order_gate
	return item
