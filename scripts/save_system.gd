class_name SaveSystem
extends RefCounted

const SAVE_PATH: String = "user://save.cfg"

static func get_default_data() -> Dictionary:
	return {
		"money": 0,
		"xp": 0,
		"rank": 1,
		"total_submitted": 0,
		"school_total": 0,
		"current_location": "gym",
		"location_progress": {
			"gym": 0,
			"canteen": 0,
			"cellar": 0,
		},
		"purchased_upgrades": [],
		"completed_orders": [],
		"stats_clean_no_defect": 0,
		"stats_high_quality": 0,
		"stats_streak_max": 0,
		"crane_enabled": true,
		"radio_enabled": true,
		"flashlight_enabled": false,
		"settings": {
			"sensitivity": 1.0,
			"tremor": 0.35,
			"quality": 1,
			"sfx_volume": 0.8,
			"music_volume": 0.45,
			"touch_mode": 0,
		},
	}

static func load_save() -> Dictionary:
	var data: Dictionary = get_default_data()
	var cfg: ConfigFile = ConfigFile.new()
	var err: Error = cfg.load(SAVE_PATH)
	if err != OK:
		return data

	data["money"] = maxi(0, int(cfg.get_value("progress", "money", 0)))
	data["xp"] = maxi(0, int(cfg.get_value("progress", "xp", 0)))
	data["rank"] = clampi(int(cfg.get_value("progress", "rank", 1)), 1, 21)
	data["total_submitted"] = maxi(0, int(cfg.get_value("progress", "total_submitted", 0)))
	data["school_total"] = maxi(0, int(cfg.get_value("progress", "school_total", 0)))
	data["current_location"] = str(cfg.get_value("progress", "current_location", "gym"))
	data["crane_enabled"] = bool(cfg.get_value("progress", "crane_enabled", true))
	data["radio_enabled"] = bool(cfg.get_value("progress", "radio_enabled", true))
	data["flashlight_enabled"] = bool(cfg.get_value("progress", "flashlight_enabled", false))

	var loc_prog_raw: Variant = cfg.get_value("progress", "location_progress", {})
	if typeof(loc_prog_raw) == TYPE_DICTIONARY:
		var lp: Dictionary = data["location_progress"] as Dictionary
		var src_lp: Dictionary = loc_prog_raw as Dictionary
		for key_var: Variant in src_lp.keys():
			lp[str(key_var)] = maxi(0, int(src_lp[key_var]))

	var up_raw: Variant = cfg.get_value("shop", "purchased_upgrades", [])
	if typeof(up_raw) == TYPE_ARRAY:
		var up_list: Array = []
		for item_var: Variant in (up_raw as Array):
			up_list.append(str(item_var))
		data["purchased_upgrades"] = up_list

	var ord_raw: Variant = cfg.get_value("orders", "completed_orders", [])
	if typeof(ord_raw) == TYPE_ARRAY:
		var ord_list: Array = []
		for item_var: Variant in (ord_raw as Array):
			ord_list.append(int(item_var))
		data["completed_orders"] = ord_list

	data["stats_clean_no_defect"] = maxi(0, int(cfg.get_value("orders", "stats_clean_no_defect", 0)))
	data["stats_high_quality"] = maxi(0, int(cfg.get_value("orders", "stats_high_quality", 0)))
	data["stats_streak_max"] = maxi(0, int(cfg.get_value("orders", "stats_streak_max", 0)))

	var settings: Dictionary = data["settings"] as Dictionary
	settings["sensitivity"] = clampf(float(cfg.get_value("settings", "sensitivity", 1.0)), 0.25, 3.0)
	settings["tremor"] = clampf(float(cfg.get_value("settings", "tremor", 0.35)), 0.0, 1.0)
	settings["quality"] = clampi(int(cfg.get_value("settings", "quality", 1)), 0, 2)
	settings["sfx_volume"] = clampf(float(cfg.get_value("settings", "sfx_volume", 0.8)), 0.0, 1.0)
	settings["music_volume"] = clampf(float(cfg.get_value("settings", "music_volume", 0.45)), 0.0, 1.0)
	settings["touch_mode"] = clampi(int(cfg.get_value("settings", "touch_mode", 0)), 0, 2)

	return data

static func write_save(data: Dictionary) -> bool:
	var cfg: ConfigFile = ConfigFile.new()

	cfg.set_value("progress", "money", maxi(0, int(data.get("money", 0))))
	cfg.set_value("progress", "xp", maxi(0, int(data.get("xp", 0))))
	cfg.set_value("progress", "rank", clampi(int(data.get("rank", 1)), 1, 21))
	cfg.set_value("progress", "total_submitted", maxi(0, int(data.get("total_submitted", 0))))
	cfg.set_value("progress", "school_total", maxi(0, int(data.get("school_total", 0))))
	cfg.set_value("progress", "current_location", str(data.get("current_location", "gym")))
	cfg.set_value("progress", "location_progress", data.get("location_progress", {}))
	cfg.set_value("progress", "crane_enabled", bool(data.get("crane_enabled", true)))
	cfg.set_value("progress", "radio_enabled", bool(data.get("radio_enabled", true)))
	cfg.set_value("progress", "flashlight_enabled", bool(data.get("flashlight_enabled", false)))

	cfg.set_value("shop", "purchased_upgrades", data.get("purchased_upgrades", []))

	cfg.set_value("orders", "completed_orders", data.get("completed_orders", []))
	cfg.set_value("orders", "stats_clean_no_defect", int(data.get("stats_clean_no_defect", 0)))
	cfg.set_value("orders", "stats_high_quality", int(data.get("stats_high_quality", 0)))
	cfg.set_value("orders", "stats_streak_max", int(data.get("stats_streak_max", 0)))

	var settings: Dictionary = data.get("settings", {}) as Dictionary
	cfg.set_value("settings", "sensitivity", float(settings.get("sensitivity", 1.0)))
	cfg.set_value("settings", "tremor", float(settings.get("tremor", 0.35)))
	cfg.set_value("settings", "quality", int(settings.get("quality", 1)))
	cfg.set_value("settings", "sfx_volume", float(settings.get("sfx_volume", 0.8)))
	cfg.set_value("settings", "music_volume", float(settings.get("music_volume", 0.45)))
	cfg.set_value("settings", "touch_mode", int(settings.get("touch_mode", 0)))

	var err: Error = cfg.save(SAVE_PATH)
	if err != OK:
		push_warning("SaveSystem: не удалось записать save.cfg (код %d)" % int(err))
		return false
	return true

static func reset_save() -> Dictionary:
	var dir: DirAccess = DirAccess.open("user://")
	if dir != null and dir.file_exists("save.cfg"):
		dir.remove("save.cfg")
	return get_default_data()
