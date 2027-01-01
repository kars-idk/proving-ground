extends "res://tests/lib.gd"
# moving magazine rounds and the reflex sight, in first person
func _initialize():
	boot(); _go()
func _go():
	await frames(10); m.resume(); await frames(20)
	for spec in [[4, 0, "friend"], [0, 3, "hk"]]:
		G.set_loadout("weapon", spec[0])
		G.set_loadout("magazine", spec[1])
		if spec[0] == 4:
			G.set_loadout("parts", WeaponData.REFLEX_SWAP)
		else:
			G.set_loadout("parts", 0); G.set_loadout("optic", WeaponData.REFLEX)
		await frames(100)
		m.view.pitch = 0.0; m.view.clear_recoil(); m.weapon.refill(); await frames(10)
		var rig: GunRig = m.anim.rig
		print("INFO ", spec[2], " optic ", rig.optic, " rounds drawn ", rig.rounds.shown, " x", rig.rounds._rounds.multimesh.visible_instance_count)
		await shot("/root/run/kit_%s_hip.png" % spec[2])
		down(2, "fire"); await frames(90); up(2); await frames(60)
		m.view.pitch = 0.0; m.view.clear_recoil()
		print("INFO after firing: ammo ", m.weapon.magazine, " shown ", rig.rounds.shown, " drawn ", rig.rounds._rounds.multimesh.visible_instance_count, " follower ", rig.rounds._follower.visible)
		m.weapon.inspect(); await frames(55)
		await shot("/root/run/kit_%s_mag.png" % spec[2])
		await frames(140)
		down(1, "ads"); await frames(80)
		await shot("/root/run/kit_%s_ads.png" % spec[2])
		up(1); await frames(2); down(1, "ads"); await frames(2); up(1); await frames(60)
		m.weapon.reload(); await frames(200)
		print("INFO after reload: ammo ", m.weapon.magazine, " shown ", rig.rounds.shown)
	G.put("reflex_reticle", 3); G.put("reflex_colour", "green"); await frames(10)
	down(1, "ads"); await frames(80)
	await shot("/root/run/kit_green.png")
	G.put("reflex_reticle", 0); G.put("reflex_colour", "red")
	G.set_loadout("weapon", 0); G.set_loadout("magazine", 0); G.set_loadout("parts", 0); G.set_loadout("optic", 2)
	quit()
