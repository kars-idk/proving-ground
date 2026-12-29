extends "res://tests/lib.gd"
func _initialize():
	boot(); _go()
func _go():
	await frames(10); m.resume(); await frames(20)
	for o in [3, 4]:
		G.set_loadout("optic", o); await frames(90)
		if o == 4: m.scope.toggle_zoom()
		m.view.pitch = 0.0; m.weapon.refill()
		down(1, "ads"); await frames(60)
		await shot("/root/run/scope%d_still.png" % o)
		down(2, "fire")
		for k in 5:
			await frames(7)
			await shot("/root/run/scope%d_fire%d.png" % [o, k])
		up(2); up(1); await frames(30)
		await tap_ads()
	quit()
func tap_ads():
	down(1, "ads"); await frames(2); up(1); await frames(40)
