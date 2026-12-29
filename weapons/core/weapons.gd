extends RefCounted

const BASE := {
	"pistol": {
		"unload_point": 0.45,
		"resume_point": 0.45,
		"hip_position": Vector3(0.28, -0.25, -0.55),
		"aim_position": Vector3(0.0, -0.0593, -0.5),
		"wall_reach": 0.9,
		"wear_per_shot": 1.0,
		"wear_tiers": [60.0, 100.0, 120.0],
		"jam_chances": [0.15, 0.25, 0.40],
		"jam_grace": 2,
		"cool_idle": 0.4,
		"cool_holstered": 1.0,
		"name": "ПМ",
		"category": "pistol",
		"fire_mode": "semi",
		"damage": 25.0,
		"interval": 0.2,
		"magazine": 8,
		"reload": 1.5,
		"pellets": 1,
		"spread_hip": 0.018,
		"spread_aim": 0.003,
		"noise": 36.0,
		"stopping_power": 1.0,
		"falloff_range": 0.0,
		"recoil_scale": 1.0,
		"model_length": 1.0,
	},
	"shotgun": {
		"sprint_offset": Vector3(-0.04, 0.02, 0.28),
		"unload_point": 0.17,
		"resume_point": 0.40,
		"sprint_pitch": 0.0,
		"sprint_yaw": 75.0,
		"sprint_pitch_swing": 4.0,
		"sprint_yaw_swing": 10.0,
		"sprint_roll_swing": 4.0,
		"hip_position": Vector3(0.30, -0.30, -0.85),
		"aim_position": Vector3(0.0, -0.083, -0.50),
		"reload_position": Vector3(0.10, -0.26, -0.72),
		"model_scale": 1.5,
		"wall_reach": 1.1,
		"wear_per_shot": 1.0,
		"wear_tiers": [50.0, 90.0, 120.0],
		"jam_chances": [0.10, 0.20, 0.30],
		"jam_grace": 1,
		"cool_idle": 0.4,
		"cool_holstered": 1.0,
		"name": "Двустволка",
		"category": "shotgun",
		"fire_mode": "semi",
		"damage": 12.0,
		"interval": 0.35,
		"magazine": 2,
		"reload": 3.6,
		"pellets": 9,
		"spread_hip": 0.07,
		"spread_aim": 0.045,
		"noise": 54.0,
		"stopping_power": 5.0,
		"falloff_range": 14.0,
		"recoil_scale": 2.5,
		"model_length": 1.0,
	},
}


const CATEGORIES := ["pistol", "shotgun", "smg", "rifle", "assault", "sniper", "mg"]

const CATEGORY_NAMES := {
	"pistol": "Пистолеты",
	"shotgun": "Дробовики",
	"smg": "Пистолеты-пулемёты",
	"rifle": "Винтовки",
	"assault": "Автоматические винтовки",
	"sniper": "Снайперские винтовки",
	"mg": "Пулемёты",
}

const CATEGORY_WEAR := {
	"shotgun": {"wear_tiers": [50.0, 90.0, 120.0], "jam_chances": [0.10, 0.20, 0.30], "jam_grace": 1},
	"smg": {"wear_tiers": [90.0, 150.0, 190.0], "jam_chances": [0.08, 0.16, 0.30], "jam_grace": 3},
	"rifle": {"wear_tiers": [40.0, 70.0, 110.0], "jam_chances": [0.04, 0.10, 0.20], "jam_grace": 2},
	"assault": {"wear_tiers": [110.0, 160.0, 195.0], "jam_chances": [0.06, 0.14, 0.28], "jam_grace": 3},
	"sniper": {"wear_tiers": [40.0, 70.0, 110.0], "jam_chances": [0.03, 0.08, 0.18], "jam_grace": 2},
	"mg": {"wear_tiers": [70.0, 120.0, 170.0], "jam_chances": [0.10, 0.22, 0.38], "jam_grace": 4},
}

const EXTRA := {
	"revolver": {"base": "pistol", "category": "pistol", "name": "Кольт", "fire_mode": "semi", "reload_style": "single", "damage": 55.0, "interval": 0.55, "magazine": 6, "reload": 0.5, "noise": 44.0, "stopping_power": 2.0, "recoil_scale": 1.8, "spread_aim": 0.002},
	"glock": {"base": "pistol", "category": "pistol", "name": "Глок", "fire_mode": "semi", "damage": 22.0, "interval": 0.12, "magazine": 17, "reload": 1.7, "noise": 35.0, "recoil_scale": 0.8},
	"beretta": {"base": "pistol", "category": "pistol", "name": "Беретта", "fire_mode": "semi", "damage": 24.0, "interval": 0.13, "magazine": 15, "reload": 1.6, "noise": 36.0, "recoil_scale": 0.9, "spread_aim": 0.0025},
	"deagle": {"base": "pistol", "category": "pistol", "name": "Дигл", "fire_mode": "semi", "damage": 60.0, "interval": 0.45, "magazine": 7, "reload": 2.0, "noise": 52.0, "stopping_power": 2.5, "recoil_scale": 2.2},

	"saiga": {"base": "shotgun", "category": "shotgun", "name": "Сайга-12", "fire_mode": "semi", "damage": 10.0, "interval": 0.18, "magazine": 8, "reload": 3.0, "pellets": 8, "spread_hip": 0.065, "spread_aim": 0.04, "recoil_scale": 1.8},
	"mossberg": {"base": "shotgun", "category": "shotgun", "name": "Моссберг", "fire_mode": "pump", "reload_style": "single", "damage": 12.0, "interval": 0.9, "magazine": 6, "reload": 0.55, "pellets": 9, "recoil_scale": 2.4},
	"auto_shotgun": {"base": "shotgun", "category": "shotgun", "name": "Автодробовик", "fire_mode": "semi", "reload_style": "single", "damage": 11.0, "interval": 0.25, "magazine": 7, "reload": 0.5, "pellets": 8, "spread_hip": 0.06, "spread_aim": 0.04, "recoil_scale": 2.0},

	"ump": {"base": "pistol", "category": "smg", "name": "UMP", "fire_mode": "auto", "damage": 18.0, "interval": 0.09, "magazine": 25, "reload": 2.0, "noise": 40.0, "spread_hip": 0.03, "spread_aim": 0.006, "recoil_scale": 0.9},
	"bizon": {"base": "pistol", "category": "smg", "name": "ПП «Бизон»", "fire_mode": "auto", "damage": 15.0, "interval": 0.085, "magazine": 64, "reload": 3.0, "noise": 38.0, "spread_hip": 0.032, "spread_aim": 0.007, "recoil_scale": 0.8},
	"kriss": {"base": "pistol", "category": "smg", "name": "Крисс Вектор", "fire_mode": "auto", "damage": 17.0, "interval": 0.055, "magazine": 25, "reload": 1.9, "noise": 41.0, "spread_hip": 0.03, "spread_aim": 0.006, "recoil_scale": 0.6, "wear_per_shot": 1.3},
	"uzi": {"base": "pistol", "category": "smg", "name": "Узи", "fire_mode": "auto", "damage": 16.0, "interval": 0.08, "magazine": 32, "reload": 2.0, "noise": 42.0, "spread_hip": 0.04, "spread_aim": 0.008, "recoil_scale": 1.0},
	"veresk": {"base": "pistol", "category": "smg", "name": "«Вереск» СР-2", "fire_mode": "auto", "damage": 18.0, "interval": 0.067, "magazine": 30, "reload": 1.9, "noise": 40.0, "spread_hip": 0.03, "spread_aim": 0.006, "recoil_scale": 0.8},
	"kiparis": {"base": "pistol", "category": "smg", "name": "ОЦ-2 «Кипарис»", "fire_mode": "auto", "damage": 14.0, "interval": 0.0667, "magazine": 20, "reload": 1.8, "noise": 38.0, "spread_hip": 0.035, "spread_aim": 0.007, "recoil_scale": 0.9},
	"mp5": {"base": "pistol", "category": "smg", "name": "MP5", "fire_mode": "auto", "damage": 19.0, "interval": 0.075, "magazine": 30, "reload": 2.1, "noise": 40.0, "spread_hip": 0.025, "spread_aim": 0.004, "recoil_scale": 0.8},

	"mosin": {"base": "shotgun", "category": "rifle", "name": "Мосинка", "fire_mode": "bolt", "reload_style": "single", "damage": 80.0, "interval": 1.3, "magazine": 5, "reload": 0.7, "pellets": 1, "spread_hip": 0.03, "spread_aim": 0.001, "noise": 62.0, "stopping_power": 4.0, "falloff_range": 0.0, "recoil_scale": 3.0},
	"winchester": {"base": "shotgun", "category": "rifle", "name": "Винчестер", "fire_mode": "bolt", "reload_style": "single", "damage": 55.0, "interval": 0.6, "magazine": 8, "reload": 0.5, "pellets": 1, "spread_hip": 0.03, "spread_aim": 0.002, "noise": 56.0, "stopping_power": 3.0, "falloff_range": 0.0, "recoil_scale": 1.8},
	"remington": {"base": "shotgun", "category": "rifle", "name": "Ремингтон 700", "fire_mode": "bolt", "damage": 85.0, "interval": 1.1, "magazine": 5, "reload": 3.0, "pellets": 1, "spread_hip": 0.03, "spread_aim": 0.001, "noise": 60.0, "stopping_power": 4.0, "falloff_range": 0.0, "recoil_scale": 2.6},
	"sks": {"base": "shotgun", "category": "rifle", "name": "СКС", "fire_mode": "semi", "damage": 45.0, "interval": 0.22, "magazine": 10, "reload": 2.8, "pellets": 1, "spread_hip": 0.03, "spread_aim": 0.003, "noise": 60.0, "stopping_power": 3.0, "falloff_range": 0.0, "recoil_scale": 1.8},

	"ak74": {"base": "shotgun", "category": "assault", "name": "АК-74", "fire_mode": "auto", "damage": 30.0, "interval": 0.1, "magazine": 30, "reload": 2.4, "pellets": 1, "spread_hip": 0.03, "spread_aim": 0.005, "noise": 62.0, "stopping_power": 2.5, "falloff_range": 0.0, "recoil_scale": 1.6},
	"m4a1": {"base": "shotgun", "category": "assault", "name": "M4A1", "fire_mode": "auto", "damage": 27.0, "interval": 0.075, "magazine": 30, "reload": 2.2, "pellets": 1, "spread_hip": 0.028, "spread_aim": 0.004, "noise": 60.0, "stopping_power": 2.2, "falloff_range": 0.0, "recoil_scale": 1.2},
	"galil": {"base": "shotgun", "category": "assault", "name": "Галиль", "fire_mode": "auto", "damage": 33.0, "interval": 0.1, "magazine": 35, "reload": 2.5, "pellets": 1, "spread_hip": 0.03, "spread_aim": 0.005, "noise": 62.0, "stopping_power": 2.5, "falloff_range": 0.0, "recoil_scale": 1.8},
	"aug": {"base": "shotgun", "category": "assault", "name": "Steyr AUG", "fire_mode": "auto", "damage": 28.0, "interval": 0.0705, "magazine": 30, "reload": 2.3, "pellets": 1, "spread_hip": 0.025, "spread_aim": 0.003, "noise": 58.0, "stopping_power": 2.2, "falloff_range": 0.0, "recoil_scale": 1.0},
	"vikhr": {"base": "shotgun", "category": "assault", "name": "СР-3 «Вихрь»", "fire_mode": "auto", "damage": 35.0, "interval": 0.066, "magazine": 20, "reload": 2.0, "pellets": 1, "spread_hip": 0.03, "spread_aim": 0.005, "noise": 30.0, "stopping_power": 2.5, "falloff_range": 70.0, "recoil_scale": 1.1},

	"svd": {"base": "shotgun", "category": "sniper", "name": "СВД", "fire_mode": "semi", "damage": 90.0, "interval": 0.45, "magazine": 10, "reload": 3.0, "pellets": 1, "spread_hip": 0.03, "spread_aim": 0.0005, "noise": 68.0, "stopping_power": 4.0, "falloff_range": 0.0, "recoil_scale": 2.4},
	"awm": {"base": "shotgun", "category": "sniper", "name": "АВП", "fire_mode": "bolt", "damage": 150.0, "interval": 1.5, "magazine": 5, "reload": 3.4, "pellets": 1, "spread_hip": 0.035, "spread_aim": 0.0003, "noise": 74.0, "stopping_power": 6.0, "falloff_range": 0.0, "recoil_scale": 3.5},
	"vyhlop": {"base": "shotgun", "category": "sniper", "name": "«Выхлоп»", "fire_mode": "bolt", "damage": 130.0, "interval": 1.2, "magazine": 5, "reload": 3.0, "pellets": 1, "spread_hip": 0.035, "spread_aim": 0.0005, "noise": 28.0, "stopping_power": 5.0, "falloff_range": 0.0, "recoil_scale": 2.2},
	"vintorez": {"base": "shotgun", "category": "sniper", "name": "«Винторез»", "fire_mode": "auto", "damage": 40.0, "interval": 0.075, "magazine": 20, "reload": 2.4, "pellets": 1, "spread_hip": 0.03, "spread_aim": 0.002, "noise": 26.0, "stopping_power": 2.5, "falloff_range": 70.0, "recoil_scale": 1.0},
	"vs8": {"base": "shotgun", "category": "sniper", "name": "ВС-8", "fire_mode": "bolt", "damage": 140.0, "interval": 1.2, "magazine": 5, "reload": 3.2, "pellets": 1, "spread_hip": 0.035, "spread_aim": 0.0004, "noise": 72.0, "stopping_power": 5.5, "falloff_range": 0.0, "recoil_scale": 3.2},

	"pecheneg": {"base": "shotgun", "category": "mg", "name": "«Печенег»", "fire_mode": "auto", "damage": 36.0, "interval": 0.09, "magazine": 100, "reload": 6.5, "pellets": 1, "spread_hip": 0.04, "spread_aim": 0.01, "noise": 70.0, "stopping_power": 3.0, "falloff_range": 0.0, "recoil_scale": 2.0, "wear_per_shot": 1.2},
	"rpd": {"base": "shotgun", "category": "mg", "name": "РПД", "fire_mode": "auto", "damage": 30.0, "interval": 0.09, "magazine": 100, "reload": 6.0, "pellets": 1, "spread_hip": 0.04, "spread_aim": 0.01, "noise": 66.0, "stopping_power": 2.8, "falloff_range": 0.0, "recoil_scale": 1.7, "wear_per_shot": 1.2},
	"pkm": {"base": "shotgun", "category": "mg", "name": "ПКМ", "fire_mode": "auto", "damage": 36.0, "interval": 0.083, "magazine": 100, "reload": 6.5, "pellets": 1, "spread_hip": 0.04, "spread_aim": 0.01, "noise": 70.0, "stopping_power": 3.0, "falloff_range": 0.0, "recoil_scale": 2.0, "wear_per_shot": 1.2},
	"m249": {"base": "shotgun", "category": "mg", "name": "M249", "fire_mode": "auto", "damage": 28.0, "interval": 0.0705, "magazine": 100, "reload": 6.0, "pellets": 1, "spread_hip": 0.04, "spread_aim": 0.01, "noise": 64.0, "stopping_power": 2.5, "falloff_range": 0.0, "recoil_scale": 1.5, "wear_per_shot": 1.2},
}

static var DATA: Dictionary = _build()


static func _build(apply_tuning: bool = true) -> Dictionary:
	var result: Dictionary = BASE.duplicate(true)
	for id in EXTRA.keys():
		var spec: Dictionary = EXTRA[id]
		var entry: Dictionary = (BASE[String(spec["base"])] as Dictionary).duplicate(true)
		var defaults: Dictionary = CATEGORY_WEAR.get(String(spec["category"]), {})
		for key in defaults.keys():
			entry[key] = defaults[key]
		for key in spec.keys():
			entry[key] = spec[key]
		entry["model"] = "blank"
		for key in BLANK_DROP_KEYS:
			entry.erase(key)
		var pistol_pose: Dictionary = BASE["pistol"]
		for key in ["hip_position", "aim_position", "unload_point", "resume_point"]:
			entry[key] = pistol_pose[key]
		var blank_spec: Dictionary = Blanks.SPECS.get(String(id), Blanks.DEFAULT_SPEC)
		entry["wall_reach"] = 0.75 + 0.6 * float(blank_spec.get("len", 0.5))
		result[id] = entry
	if apply_tuning:
		_apply_tuning(result)
	return result


const Blanks = preload("res://weapons/core/weapon_blanks.gd")

const BLANK_DROP_KEYS := ["sprint_offset", "sprint_pitch", "sprint_yaw", "sprint_pitch_swing", "sprint_yaw_swing", "sprint_roll_swing", "reload_position", "model_scale"]


const TUNING_PATH := "res://weapons/core/weapon_tuning.json"


static func defaults() -> Dictionary:
	return _build(false)


static func _apply_tuning(result: Dictionary) -> void:
	if not FileAccess.file_exists(TUNING_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(TUNING_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	for id in (parsed as Dictionary).keys():
		if not result.has(id):
			continue
		var changes: Dictionary = parsed[id]
		for key in changes.keys():
			var old: Variant = result[id].get(key)
			if typeof(old) == TYPE_INT:
				result[id][key] = int(changes[key])
			else:
				result[id][key] = float(changes[key])
