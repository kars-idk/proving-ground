extends "res://tests/lib.gd"
# the imported 416: hip, through the scope, firing, reload, inspect
func _initialize():
	boot(); _go()
func _go():
	await frames(10); m.resume(); await frames(20)
	G.set_loadout("weapon", 4); await frames(90)
	var rig: GunRig = m.anim.rig
	for part in [rig.body, rig.magazine, rig.handle, rig.trigger]:
		print("INFO ", part.name, " ", part.mesh.get_aabb() if part.mesh else "missing")
	m.view.pitch = 0.0; m.weapon.refill()
	await shot("/root/run/rifle_hip.png")
	down(1, "ads"); await frames(70)
	await shot("/root/run/rifle_ads.png")
	down(2, "fire")
	await frames(20)
	await shot("/root/run/rifle_fire.png")
	up(2); up(1); await frames(30)
	down(1, "ads"); await frames(2); up(1); await frames(50)
	m.weapon.inspect(); await frames(55)
	await shot("/root/run/rifle_inspect_a.png")
	await frames(60)
	await shot("/root/run/rifle_inspect_b.png")
	await frames(120)
	m.weapon.reload(); await frames(50)
	await shot("/root/run/rifle_reload.png")
	await frames(150)
	G.set_loadout("parts", 1); await frames(90)
	m.view.pitch = 0.0; m.view.clear_recoil()
	down(1, "ads"); await frames(70)
	await shot("/root/run/rifle_irons.png")
	up(1); await frames(10)
	down(1, "ads"); await frames(2); up(1); await frames(60)
	G.set_loadout("parts", 15); await frames(90)
	await shot("/root/run/rifle_bare.png")
	# fire button: drag the same finger, with the option on and off
	for on in [true, false]:
		G.put("fire_look", on)
		var at: Vector2 = btn("fire")
		down(7, "fire"); await frames(3)
		var before: float = m.view.yaw
		for i in 10:
			drag(7, at + Vector2(-20 * (i + 1), 0), Vector2(-20, 0)); await frames(1)
		print("INFO fire_look ", on, " turned ", rad_to_deg(m.view.yaw - before), " firing held ", m.touch.is_held("fire"))
		up(7); await frames(60)
	G.put("fire_look", true); G.set_loadout("parts", 0); G.set_loadout("weapon", 0)
	quit()
