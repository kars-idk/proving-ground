extends "res://tests/lib.gd"
# shoot a range soldier and screenshot the hit, the stains, the body and the pool
func _initialize():
	boot(); _go()
func hold(n, at, yaw_deg, pitch_deg):
	for i in n:
		m.body.position = at; m.body.velocity = Vector3.ZERO
		m.view.yaw = deg_to_rad(yaw_deg); m.view.pitch = deg_to_rad(pitch_deg); m.view.clear_recoil()
		await process_frame
func side(cam, from, to):
	cam.look_at_from_position(from, to); cam.current = true; m.hud.visible = false
func _go():
	await frames(10); m.resume(); await frames(20)
	G.loadout = {"weapon": 0, "optic": 2, "muzzle": 0, "grip": 0, "stock": 0, "magazine": 0, "laser": 0}
	var at := Vector3(-4.0, 0.0, -5.5)
	await hold(60, at, 0, -5.5)
	var d = m._dummies[0]
	var cam := Camera3D.new(); root.add_child(cam); cam.fov = 32
	down(1, "fire"); await frames(3); up(1)
	await hold(2, at, 0, -5.5)
	side(cam, Vector3(-2.0, 1.45, -7.0), Vector3(-4.0, 1.15, -9.0))
	await shot("/root/run/blood_0.png")
	print("INFO hp after 1 = ", d["hp"])
	m.view.camera.current = true; m.hud.visible = true
	await hold(30, at, 0, -5.5)
	down(1, "fire"); await frames(3); up(1)
	await hold(45, at, 0, -5.5)
	side(cam, Vector3(-4.3, 1.45, -6.9), Vector3(-4.0, 1.1, -9.0))
	await shot("/root/run/blood_1.png")
	m.view.camera.current = true; m.hud.visible = true
	for k in 5:
		await hold(30, at, 0, -5.5)
		if not d["node"].alive: break
		down(1, "fire"); await frames(3); up(1)
	print("INFO alive=", d["node"].alive, " hp=", d["hp"])
	side(cam, Vector3(-2.2, 1.9, -7.2), Vector3(-4.0, 0.2, -8.8))
	cam.fov = 48
	for i in 80: await process_frame
	await shot("/root/run/blood_2.png")
	for i in 220: await process_frame
	await shot("/root/run/blood_3.png")
	print("INFO pools=", m.blood._pools.filter(func(n): return n.visible).size())
	quit()
