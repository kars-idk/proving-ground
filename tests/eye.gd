extends "res://tests/lib.gd"
func grab(path):
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().get_region(Rect2i(310, 130, 680, 480)).save_png(path)
func _init():
	await process_frame
	boot()
	await frames(5)
	m.resume()
	G.set_loadout("optic", 4)
	await frames(60)
	m.ads.wanted = true
	await frames(90)
	RenderingServer.render_loop_enabled = true
	await frames(10)
	await grab("/root/run/look/e0still.png")
	for i in 20:
		m.view.yaw -= 0.018
		await process_frame
	print("INFO turning shift ", m.anim.eye_shift)
	m.view.yaw -= 0.018
	await grab("/root/run/look/e1turn.png")
	await frames(60)
	m.touch._down(2, m.hud.size * Vector2(0.12, 0.75))
	m.touch._drag(2, m.hud.size * Vector2(0.12, 0.75) + Vector2(150, 0), Vector2(150, 0))
	var peak := Vector2.ZERO
	var at := 0
	for i in 45:
		await process_frame
		if absf(m.anim.eye_shift.x) > absf(peak.x):
			peak = m.anim.eye_shift
			at = i
	print("INFO strafe shift peak ", peak, " at frame ", at)
	m.touch._up(2)
	var back := Vector2.ZERO
	for i in 45:
		await process_frame
		if absf(m.anim.eye_shift.x) > absf(back.x):
			back = m.anim.eye_shift
	print("INFO stop shift peak ", back)
	quit()
