extends "res://tests/lib.gd"
func _initialize():
	boot(); _go()
func _go():
	await frames(10); m.resume(); await frames(20)
	var S = load("res://scripts/soldier.gd")
	var cam := Camera3D.new(); root.add_child(cam); cam.fov = 45
	var men = []
	# [x, stance, lean, hit height, direction]
	var set_ = [[-3.0, 0, 0.0, 1.3, Vector3(0,0,-1)], [-1.0, 0, 0.0, 1.65, Vector3(0,0,1)], [1.0, 1, 0.0, 1.0, Vector3(1,0,0)], [3.0, 0, 1.0, 1.3, Vector3.ZERO], [5.0, 2, 0.0, 0.3, Vector3.ZERO]]
	for p in set_:
		var s = S.create(m.lib, 1, {"weapon": 0, "optic": 1})
		root.add_child(s); men.append(s)
	for f in 60:
		for i in set_.size():
			men[i].drive(1.0/60.0, Vector3(set_[i][0], 0, -6), PI, 0.0, set_[i][1], set_[i][2])
		await process_frame
	m.hud.visible = false
	m.anim.visible = false
	cam.current = true
	cam.look_at_from_position(Vector3(0.0, 1.6, -1.2), Vector3(0.0, 0.9, -6.0))
	await shot("/root/run/doll_live.png")
	# hit-box coverage of the first man, from the front: # is a hit
	var space = m.body.get_world_3d().direct_space_state
	var art := ""
	for row in range(36, -1, -1):
		for col in range(-10, 11):
			var from := Vector3(-3.0 + col * 0.035, row * 0.05, -2.0)
			var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0,0,-8), 4)
			q.collide_with_areas = true
			var hit = space.intersect_ray(q)
			art += "." if hit.is_empty() else str(hit.collider.get_meta("zone"))[0]
		art += "\n"
	print(art)
	for i in 3:
		var d: Vector3 = set_[i][4]
		men[i].flinch(Vector3(set_[i][0], set_[i][3], -6), d)
		men[i].die()
	for t in [12]:
		for f in t:
			for i in set_.size():
				men[i].drive(1.0/60.0, Vector3(set_[i][0], 0, -6), PI, 0.0, set_[i][1], set_[i][2])
			await process_frame
		cam.look_at_from_position(Vector3(6.5, 2.6, -2.0), Vector3(-0.5, 0.3, -6.3))
		await shot("/root/run/doll_%d.png" % t)
	for i in 3:
		print(i, " asleep=", men[i].pose.ragdoll.asleep, " pelvis=", men[i].pose.ragdoll._p[0], " head=", men[i].pose.ragdoll._p[2])
	quit()
