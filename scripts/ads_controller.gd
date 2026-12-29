class_name ADSController
extends Node


var wanted: = false
var amount: = 0.0


func update(delta: float, ads_time: float, allowed: bool) -> void:
	var target: = 1.0 if wanted and allowed else 0.0
	var speed: = delta / maxf(ads_time, 0.05)
	if target < amount:
		speed *= 1.25
	amount = move_toward(amount, target, speed)


func eased() -> float:
	return smoothstep(0.0, 1.0, amount)


func fov(hip_fov: float, optic: int) -> float:
	var zoom: = 11.0 if optic == WeaponData.PRISM or optic == WeaponData.VARIABLE else 9.0
	return hip_fov - zoom * eased()



func look_scale(magnification: float, ads_sens: float, scope_sens: float) -> float:
	var aimed: = ads_sens
	if magnification > 1.05:
		aimed = scope_sens / pow(magnification, 0.75)
	return lerpf(1.0, aimed, eased())
