extends "res://tests/lib.gd"
# pictures of the team map: from above and from the ground near the middle
func _init():
	await process_frame
	boot()
	await frames(5)
	m.resume()
	m._switch_map()
	await frames(30)
	m.hud.visible = false
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	cam.far = 400.0
	cam.fov = 60.0
	var tag: String = OS.get_environment("TAG")
	for v in [["above", Vector3(0, 40 + 38, 30), Vector3(0, 40, 0)], ["corner", Vector3(17, 40 + 7, 19), Vector3(0, 40 + 2, 0)],
			["front", Vector3(3, 40 + 1.7, 20), Vector3(0, 40 + 3, 0)], ["inside", Vector3(-4.5, 40 + 1.7, 4.5), Vector3(2, 40 + 2.6, -3)]]:
		cam.look_at_from_position(v[1], v[2])
		await frames(3)
		await shot("/root/run/shots/map_%s%s.png" % [v[0], tag])
	quit()
