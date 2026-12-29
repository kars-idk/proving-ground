extends "res://tests/lib.gd"
func _initialize():
	boot(); _go()
func _go():
	await frames(10); m.resume(); await frames(20)
	G.set_loadout("laser", 1); G.set_loadout("optic", 5)
	await frames(90)
	# against the concrete block, then far away
	m.body.position = Vector3(2.35, 0.05, 1.0); m.view.pitch = -0.42; await frames(60)
	await shot("/root/run/laser_near.png")
	m.body.position = Vector3(0, 0.05, 1.3); m.view.pitch = -0.04; m.view.yaw = 0.0; await frames(60)
	await shot("/root/run/laser_far.png")
	m.body.position = Vector3(2.35, 0.05, 1.0); m.view.pitch = -0.42
	down(1, "ads"); await frames(60)
	await shot("/root/run/reddot_ads.png")
	down(2, "fire"); await frames(12); await shot("/root/run/reddot_fire.png"); up(2)
	quit()
