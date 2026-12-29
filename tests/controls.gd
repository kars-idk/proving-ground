extends "res://tests/lib.gd"
var fails := 0
func ok(c, what):
	print(("PASS " if c else "FAIL ") + what)
	if not c: fails += 1
func _initialize():
	boot()
	_go()
func tap(id):
	down(3, id); await frames(2); up(3); await frames(2)
func fresh():
	m.weapon.refill(); m.view.clear_recoil(); m.view.pitch = 0.0; m.view.yaw = 0.0
	m.body.position = Vector3(0, 0.05, 1.3); m.body.set_lean(0.0)
	await frames(60)
func _go():
	await frames(10); m.resume(); await frames(60)
	# fire: hold
	await fresh()
	down(1, "fire"); await frames(20); up(1); await frames(10)
	var a = m.weapon.magazine; await frames(20)
	ok(a < 30 and m.weapon.magazine == a, "hold to fire stops on release")
	# fire: toggle
	G.put("fire_toggle", true); await fresh()
	await tap("fire"); await frames(20)
	var b = m.weapon.magazine; await frames(20)
	ok(m.weapon.magazine < b, "toggle fire keeps firing after the finger lifts")
	await tap("fire"); await frames(10)
	var c = m.weapon.magazine; await frames(20)
	ok(m.weapon.magazine == c, "second tap stops it")
	await tap("fire"); await frames(200)
	ok(m.weapon.magazine == 0 and not m._fire_latched, "toggle fire lets go when the magazine is empty")
	await tap("reload"); await frames(250)
	ok(m.weapon.magazine > 0 and m.weapon.magazine >= 29, "and does not restart after reload")
	G.put("fire_toggle", false)
	# ADS hold / toggle
	await fresh(); G.put("ads_toggle", false)
	down(1, "ads"); await frames(40); ok(m.ads.amount > 0.99, "hold ADS aims")
	for on in [true, false]:
		G.put("ads_look", on)
		var y = yawd()
		for i in 20: drag(1, btn("ads"), Vector2(6, 0)); await process_frame
		ok((absf(yawd() - y) > 3.0) == on, "look with aim finger = %s, turned %.1f deg" % [on, yawd() - y])
	G.put("ads_look", true)
	up(1); await frames(40); ok(m.ads.amount < 0.01, "release leaves ADS")
	G.put("ads_toggle", true)
	await tap("ads"); await frames(40); ok(m.ads.amount > 0.99, "toggle ADS stays")
	# breath hold / toggle
	down(2, "breath"); await frames(10); ok(m.body.holding_breath, "hold breath held"); up(2); await frames(3)
	ok(not m.body.holding_breath, "breath released")
	G.put("breath_toggle", true); await frames(60)
	await tap("breath"); ok(m.body.holding_breath, "toggle breath stays on")
	await tap("breath"); ok(not m.body.holding_breath, "toggle breath off")
	G.put("breath_toggle", false)
	await tap("ads"); await frames(30)
	# lean
	await fresh()
	await tap("lean_l"); ok(m.body.lean == -1.0, "tap leans fully left")
	await tap("lean_l"); ok(m.body.lean == 0.0, "tap again stands straight")
	down(1, "lean_r"); await frames(2)
	for i in 10: drag(1, btn("lean_r") + Vector2(-11 * (i + 1), 0), Vector2(-11, 0)); await process_frame
	up(1); await frames(40)
	ok(absf(m.body.lean - 0.45) < 0.02 and absf(m.body.lean_amount - 0.45) < 0.03, "slide picks a partial lean %.2f" % m.body.lean)
	await shot("/root/run/lean.png")
	down(1, "lean_r"); await frames(2)
	for i in 8: drag(1, btn("lean_r") + Vector2(10 * (i + 1), 0), Vector2(10, 0)); await process_frame
	up(1); await frames(2)
	ok(m.body.lean > 0.8, "sliding again deepens it instead of cancelling %.2f" % m.body.lean)
	await tap("lean_r"); ok(m.body.lean == 0.0, "tap cancels")
	G.put("lean_toggle", false)
	down(1, "lean_l"); await frames(30); ok(m.body.lean == -1.0, "hold lean"); up(1); await frames(2); ok(m.body.lean == 0.0, "release returns")
	G.put("lean_toggle", true)
	# free look
	await fresh()
	# how far breathing alone moves the view over the same time, with no free look
	var idle0 = -m.anim.sight_basis().z
	await frames(97)
	print("INFO drift with no free look ", rad_to_deg((-m.view.camera.global_transform.basis.z).angle_to(idle0)))
	await fresh()
	var aim0 = -m.anim.sight_basis().z
	var gun0 = m.anim.rig.global_position
	down(1, "look"); await frames(2)
	for i in 30: drag(1, btn("look"), Vector2(-9, 0)); await process_frame
	await frames(5)
	var head = -m.view.camera.global_transform.basis.z
	ok(rad_to_deg(head.angle_to(aim0)) > 40.0, "free look turns the head %.0f deg" % rad_to_deg(head.angle_to(aim0)))
	ok(rad_to_deg((-m.anim.sight_basis().z).angle_to(aim0)) < 1.5, "rifle keeps pointing where it was")
	ok(gun0.distance_to(m.anim.rig.global_position) < 0.03, "rifle does not move with the head")
	await shot("/root/run/free.png")
	up(1); await frames(60)
	print("INFO free ", m.view.free, " head vs aim ", rad_to_deg((-m.view.camera.global_transform.basis.z).angle_to(-m.anim.sight_basis().z)), " vs start ", rad_to_deg((-m.view.camera.global_transform.basis.z).angle_to(aim0)))
	# breathing alone drifts about 0.5 degrees, so check the free look offset itself
	ok(m.view.free.length() < 0.001 and rad_to_deg((-m.view.camera.global_transform.basis.z).angle_to(aim0)) < 1.0, "head snaps back on release")
	# near wall: the range's concrete block at (2.35, -0.75)
	await fresh()
	m.body.position = Vector3(2.35, 0.05, -0.25); m.body.velocity = Vector3.ZERO
	m.body.set_stance(1); m.view.pitch = -0.1
	await frames(60)
	await shot("/root/run/wall.png")
	var mag = m.weapon.magazine
	down(1, "fire"); await frames(20); up(1)
	print("obstruction ", m._obstruction)
	ok(m._obstruction > 0.55 and m.weapon.magazine == mag, "cannot fire with the muzzle against a wall")
	await tap("ads"); await frames(30); ok(m.ads.amount < 0.05, "cannot aim against a wall"); await tap("ads")
	m.body.position = Vector3(2.35, 0.05, 0.1); await frames(60)
	print("obstruction at middle distance ", m._obstruction)
	await shot("/root/run/wall_mid.png")
	m.body.set_stance(0); m.body.position = Vector3(0, 0.05, 1.3); await frames(60)
	ok(m._obstruction < 0.02, "clear again in the open")
	down(1, "fire"); await frames(10); up(1); ok(m.weapon.magazine < mag, "fires again")
	print("FAILS ", fails)
	quit()
