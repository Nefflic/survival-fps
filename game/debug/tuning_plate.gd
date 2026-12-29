extends StaticBody3D

var on_hit: Callable
var last_hit: float = -10.0


func _ready() -> void:
	set_meta("target_hp", 1.0e12)


func register_hit(_a = null, _b = null, _c = null, _d = null, _e = null, _f = null) -> float:
	var now: float = float(Time.get_ticks_msec()) / 1000.0
	if now - last_hit >= 0.25:
		last_hit = now
		if on_hit.is_valid():
			on_hit.call()
	return 0.0
