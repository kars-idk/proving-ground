extends "res://tests/lib.gd"
func _initialize():
	boot(); _go()
func _go():
	await frames(10); m.resume(); await frames(20)
	var cam := Camera3D.new(); root.add_child(cam); cam.fov = 40
	var soldiers = []
	var S = load("res://scripts/soldier.gd")
	var poses = [[-2.4, 0, 0.0, 0.0], [-1.2, 1, 0.0, 0.0], [0.0, 0, 0.35, 0.0], [1.2, 0, 0.0, 1.0], [2.8, 2, 0.0, 0.0]]
	for i in poses.size():
		var s = S.create(m.lib, i % 2, {"weapon": i % 4, "optic": 2, "muzzle": 0, "grip": 0, "stock": 0, "magazine": 0, "laser": 0})
		root.add_child(s); soldiers.append(s)
	for f in 50:
		for i in poses.size():
			var p = poses[i]
			soldiers[i].drive(1.0 / 60.0, Vector3(p[0], 0.0, -5.0), PI, p[2], p[1], p[3])
		await process_frame
	cam.look_at_from_position(Vector3(0.1, 1.5, 0.6), Vector3(0.1, 0.9, -5.0))
	cam.current = true
	m.hud.visible = false
	await shot("/root/run/sold_front.png")
	cam.look_at_from_position(Vector3(5.0, 1.6, -2.4), Vector3(0.2, 0.85, -5.2))
	await shot("/root/run/sold_side.png")
	cam.fov = 28
	cam.look_at_from_position(Vector3(1.4, 1.55, -2.3), Vector3(0.0, 1.2, -5.0))
	await shot("/root/run/sold_close.png")
	for f in 45:
		for i in 3:
			soldiers[i].drive(1.0 / 60.0, Vector3(-2.4 + i * 1.2, 0.0, -5.0 + f * [1.4, 3.4, 6.0][i] / 60.0), PI, 0.0, 0, 0.0)
		soldiers[3].die() if f == 0 else null
		soldiers[3].drive(1.0 / 60.0, Vector3(1.2, 0, -5), PI, 0, 0, 0)
		await process_frame
	cam.fov = 45
	cam.look_at_from_position(Vector3(6.0, 1.8, -2.0), Vector3(-0.4, 0.8, -3.8))
	await shot("/root/run/sold_move.png")
	for i in 120:
		soldiers[3].drive(1.0 / 60.0, Vector3(1.2, 0, -5), PI, 0, 0, 0)
		await process_frame
	await shot("/root/run/sold_dead.png")
	quit()
