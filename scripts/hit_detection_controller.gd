class_name HitDetectionController
extends Node3D


signal target_hit(result: Dictionary, distance: float)
signal soldier_hit(soldier: Soldier, zone: String, point: Vector3, direction: Vector3, damage: float)

const RICOCHET_SURFACES: Array = ["concrete", "metal", "steel"]
const GRAZING: = 0.24

var effects: EffectsController
var audio: AudioController
var lib: MaterialLibrary
var damage_scale: = 1.0

var _rng: = RandomNumberGenerator.new()



func trace(bullet: ProjectileController.Bullet, from: Vector3, to: Vector3) -> bool:
	var space: = get_world_3d().direct_space_state
	var start: = from
	for attempt in 4:
		var query: = PhysicsRayQueryParameters3D.create(start, to, 1 | Soldier.HIT_LAYER, bullet.exclude)
		query.collide_with_areas = true
		var hit: = space.intersect_ray(query)
		if hit.is_empty():
			return false
		var collider: Object = hit["collider"]
		var point: Vector3 = hit["position"]
		var normal: Vector3 = hit["normal"]
		var surface: String = collider.get_meta("surface", "concrete")
		var direction: = bullet.velocity.normalized()
		var speed: = bullet.velocity.length()
		if normal.dot(direction) > 0.0:
			normal = - normal
		if collider.has_meta("soldier"):
			# a body stops the round
			var energy: = lerpf(0.4, 1.0, clampf(speed / bullet.v0, 0.0, 1.0))
			soldier_hit.emit(collider.get_meta("soldier"), collider.get_meta("zone"), point, direction, bullet.damage * energy)
			bullet.position = point
			if not bullet.path.is_empty():
				bullet.path.append(point)
			return true
		var target: RangeTarget = collider.get_meta("target") if collider.has_meta("target") else null
		var grazing: = absf(direction.dot(normal))
		var skip: = surface in RICOCHET_SURFACES and grazing < GRAZING and bullet.bounces < 1 and _rng.randf() < 0.7

		effects.impact(point, normal, surface, direction, target == null)
		audio.impact(surface, point)
		if target:
			_hit_target(bullet, target, point, direction, speed)

		if skip:
			var out: = direction.bounce(normal) + Vector3(_rng.randf_range(-0.06, 0.06),
					_rng.randf_range(-0.02, 0.09), _rng.randf_range(-0.06, 0.06))
			bullet.velocity = out.normalized() * speed * _rng.randf_range(0.3, 0.55)
			bullet.position = point + normal * 0.02
			bullet.damage *= 0.5
			bullet.bounces += 1
			audio.play_at("ricochet", point, -4.0, _rng.randf_range(0.85, 1.2))
			return false

		var thin: bool = collider.has_meta("thin") or surface == "paper"
		if thin and bullet.penetrations < 3:
			var keep: = 0.97 if surface == "paper" else 0.68
			bullet.velocity *= keep
			bullet.damage *= keep
			bullet.penetrations += 1
			bullet.exclude.append(hit["rid"])
			start = point
			continue

		bullet.position = point
		if not bullet.path.is_empty():
			bullet.path.append(point)
		return true
	return false


func _hit_target(bullet: ProjectileController.Bullet, target: RangeTarget, point: Vector3, direction: Vector3, speed: float) -> void:
	var energy: = clampf(speed / bullet.v0, 0.0, 1.0)
	var momentum: = speed / 800.0 * bullet.damage / 42.0 * (1.0 if direction.z <= 0.0 else -1.0)
	var was_down: = target.down
	var result: = target.hit(point, direction, momentum, bullet.damage * lerpf(0.4, 1.0, energy) * damage_scale, lib)
	if was_down or (target.kind == RangeTarget.Kind.PAPER and int(result["score"]) <= 0):
		return
	target_hit.emit(result, bullet.origin.distance_to(point))
