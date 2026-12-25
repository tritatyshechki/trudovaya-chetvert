class_name LocationData
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export var subtitle: String = ""
@export var quota: int = 150
@export var price_multiplier: float = 1.0
@export var ambient_color: Color = Color(0.55, 0.58, 0.62)
@export var sun_color: Color = Color(0.86, 0.90, 0.98)
@export var fog_color: Color = Color(0.42, 0.44, 0.46)
@export var fog_density: float = 0.015
@export var lamp_energy: float = 2.6
@export var has_cold: bool = false
@export var has_storms: bool = false
@export var has_room_echo: bool = false
@export var prop_set: int = 0
@export var unlock_rank: int = 1
@export var unlock_submitted: int = 0
@export var room_bounds: AABB = AABB(Vector3(-6.2, 0.0, -5.2), Vector3(12.4, 5.0, 10.4))

static func build_all_presets() -> Array[LocationData]:
	var result: Array[LocationData] = []

	var gym: LocationData = LocationData.new()
	gym.id = &"gym"
	gym.display_name = "Спортзал"
	gym.subtitle = "Аврал перед осенней ярмаркой. Паркет натёрт, завхоз смотрит строго."
	gym.quota = 150
	gym.price_multiplier = 1.0
	gym.ambient_color = Color(0.58, 0.62, 0.68)
	gym.sun_color = Color(0.90, 0.94, 1.0)
	gym.fog_color = Color(0.48, 0.50, 0.52)
	gym.fog_density = 0.012
	gym.lamp_energy = 2.8
	gym.has_cold = false
	gym.has_storms = false
	gym.has_room_echo = true
	gym.prop_set = 0
	gym.unlock_rank = 1
	gym.unlock_submitted = 0
	gym.room_bounds = AABB(Vector3(-6.5, 0.0, -5.5), Vector3(13.0, 5.2, 11.0))
	result.append(gym)

	var canteen: LocationData = LocationData.new()
	canteen.id = &"canteen"
	canteen.display_name = "Столовая"
	canteen.subtitle = "Кафель до половины стены, раздаточное окно и тётя Валя с половником."
	canteen.quota = 600
	canteen.price_multiplier = 1.3
	canteen.ambient_color = Color(0.64, 0.66, 0.60)
	canteen.sun_color = Color(1.0, 0.95, 0.84)
	canteen.fog_color = Color(0.52, 0.53, 0.48)
	canteen.fog_density = 0.014
	canteen.lamp_energy = 3.1
	canteen.has_cold = false
	canteen.has_storms = false
	canteen.has_room_echo = false
	canteen.prop_set = 1
	canteen.unlock_rank = 5
	canteen.unlock_submitted = 150
	canteen.room_bounds = AABB(Vector3(-6.2, 0.0, -5.2), Vector3(12.4, 4.4, 10.4))
	result.append(canteen)

	var cellar: LocationData = LocationData.new()
	cellar.id = &"cellar"
	cellar.display_name = "Овощехранилище"
	cellar.subtitle = "Сырой подвал, буржуйка, холод и перебои со светом. Без бушлата туго."
	cellar.quota = 2000
	cellar.price_multiplier = 1.6
	cellar.ambient_color = Color(0.28, 0.30, 0.34)
	cellar.sun_color = Color(0.58, 0.62, 0.72)
	cellar.fog_color = Color(0.14, 0.14, 0.16)
	cellar.fog_density = 0.032
	cellar.lamp_energy = 2.4
	cellar.has_cold = true
	cellar.has_storms = true
	cellar.has_room_echo = false
	cellar.prop_set = 2
	cellar.unlock_rank = 12
	cellar.unlock_submitted = 750
	cellar.room_bounds = AABB(Vector3(-5.8, 0.0, -5.0), Vector3(11.6, 3.8, 10.0))
	result.append(cellar)

	return result
