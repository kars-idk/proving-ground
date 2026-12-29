extends SceneTree
func _initialize():
	var cam = load("res://tests/old_camera.gd").new()
	root.add_child(cam)
	var body = load("res://scripts/player_body.gd").new()
	root.add_child(body)
	_go(cam, body)
func _go(cam, body):
	await process_frame
	for shot in 17:
		cam.add_recoil(deg_to_rad(0.3), 0.0, 0.96, Vector3.ZERO, 0.07)
		for f in 4:
			cam.add_look(0.0, 0.0031 * (3.0 if f % 2 == 0 else -3.0))
			cam.update(1.0 / 60.0, body, 0.0, 60.0)
	for f in 90: cam.update(1.0 / 60.0, body, 0.0, 60.0)
	print("OLD code, same thumb shake: aim left %.2f degrees high" % rad_to_deg(cam.aim_angles().x))
	quit()
