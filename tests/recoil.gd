extends "res://tests/lib.gd"
func _initialize():
	boot()
	_go()
func burst(kind):
	m.weapon.refill()
	m.view.clear_recoil()
	m.view.pitch = 0.0; m.view.yaw = 0.0
	await frames(30)
	var p0 = pitch(); var y0 = yawd()
	down(1, "fire")
	var at = btn("fire")
	var top = 0.0
	for i in 70:
		if kind == "shake":
			var r = Vector2(0, 3.0 if i % 2 == 0 else -3.0)
			drag(1, at + r, r)
		elif kind == "small_pull":
			drag(1, at, Vector2(0, 0.22))
		elif kind == "pull":
			drag(1, at, Vector2(0, 0.9))
		elif kind == "overpull":
			drag(1, at, Vector2(0, 4.0))
		elif kind == "up":
			drag(1, at, Vector2(0, -1.0))
		await process_frame
		top = max(top, pitch() - p0)
	var held = pitch() - p0
	up(1)
	await frames(90)
	print("%-9s shots=%d climb_peak=%.2f at_release=%.2f after=%.2f yaw_after=%.2f" % [kind, 30 - m.weapon.magazine, top, held, pitch() - p0, yawd() - y0])
func _go():
	await frames(10)
	m.resume()
	await frames(60)
	for k in ["still", "shake", "small_pull", "pull", "up"]:
		await burst(k)
	quit()
