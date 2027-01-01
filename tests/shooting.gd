extends "res://tests/lib.gd"
# rounds going down while firing from the hip, and the tilted hold not moving the aim
func _initialize():
	boot(); _go()
func _go():
	await frames(10); m.resume(); await frames(20)
	for spec in [[4, 0, "friend"], [0, 3, "hk"]]:
		G.set_loadout("weapon", spec[0]); G.set_loadout("magazine", spec[1]); await frames(110)
		var rig: GunRig = m.anim.rig
		m.view.pitch = 0.0; m.view.clear_recoil(); m.weapon.refill(); await frames(30)
		var on: Vector3 = -m.anim.sight_basis().z
		G.put("show_mag", false); await frames(40)
		var off: Vector3 = -m.anim.sight_basis().z
		print("INFO ", spec[2], " aim difference tilt on/off deg ", rad_to_deg(on.angle_to(off)))
		G.put("show_mag", true); await frames(40)
		await shot("/root/run/shoot_%s_0.png" % spec[2])
		var n := 1
		for stop in [12, 8, 7]:
			down(2, "fire")
			while m.weapon.magazine > 30 - [12, 20, 27][n - 1]:
				await frames(1)
			up(2); await frames(25)
			m.view.pitch = 0.0; m.view.clear_recoil(); await frames(20)
			print("INFO ", spec[2], " ammo ", m.weapon.magazine, " rounds drawn ", rig.rounds._rounds.multimesh.visible_instance_count)
			await shot("/root/run/shoot_%s_%d.png" % [spec[2], n])
			n += 1
	G.set_loadout("weapon", 0); G.set_loadout("magazine", 0)
	quit()
