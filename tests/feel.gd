extends "res://tests/lib.gd"
func _init():
	await process_frame
	boot()
	await frames(5)
	m.resume()
	G.set_loadout("optic", 4)
	await frames(60)
	m.ads.wanted = true
	await frames(60)
	var start := pitch()
	var start_yaw := yawd()
	var line := ""
	down(1, "fire")
	for i in 90:
		await frames(1)
		if i % 5 == 0:
			line += "%.2f " % (pitch() - start)
		if i == 40:
			await shot("/root/run/look/11burst.png")
	up(1)
	await frames(150)
	print("INFO climb ", line)
	print("INFO after release pitch=", snappedf(pitch() - start, 0.001), " yaw=", snappedf(yawd() - start_yaw, 0.001), " shots=", m.weapon.rounds if "rounds" in m.weapon else -1)
	# the eye box while turning at full zoom
	RenderingServer.render_loop_enabled = true
	for i in 14:
		m.view.yaw -= 0.03
		await process_frame
	print("INFO eye box shift ", m.anim.eye_shift, " zoom ", m.scope.magnification())
	await shot("/root/run/look/12eyebox.png")
	m.ads.wanted = false
	# every spawn: ground under it and nothing solid in the way
	G.put("quality", 3)
	m._switch_map()
	await physics_frame
	await physics_frame
	var space = m.body.get_world_3d().direct_space_state
	for s in Net.SPAWNS:
		var down_ray = space.intersect_ray(PhysicsRayQueryParameters3D.create(s + Vector3.UP, s + Vector3.DOWN, 1))
		var q := PhysicsShapeQueryParameters3D.new()
		var ball := CapsuleShape3D.new()
		ball.radius = 0.5
		ball.height = 1.7
		q.shape = ball
		q.transform = Transform3D(Basis(), s + Vector3.UP * 1.0)
		q.collision_mask = 1
		print("INFO spawn ", s, " floor=", not down_ray.is_empty(), " blocked=", space.intersect_shape(q, 4).size())
	var gaps := []
	for i in 4:
		for j in range(i + 1, 4):
			gaps.append(int(Net.SPAWNS[i].distance_to(Net.SPAWNS[j])))
	print("INFO gaps ", gaps)
	m.body.position = Net.SPAWNS[0]
	m.view.yaw = atan2(m.body.position.x, m.body.position.z)
	m.view.pitch = 0.0
	await frames(60)
	await shot("/root/run/look/13potato.png")
	quit()
