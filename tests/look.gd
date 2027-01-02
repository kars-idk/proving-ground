extends "res://tests/lib.gd"
var out := "/root/run/look/"
func _init():
	await process_frame
	boot()
	DirAccess.make_dir_recursive_absolute(out)
	await frames(5)
	await shot(out + "1menu.png")
	var intro = load("res://scripts/intro.gd").new()
	root.add_child(intro)
	await frames(60)
	await shot(out + "2intro.png")
	intro.queue_free()
	m.resume()
	G.set_loadout("parts", 16)
	G.set_loadout("weapon", 4)
	G.set_loadout("optic", 1)
	await frames(100)
	await shot(out + "3hip.png")
	m.ads.wanted = true
	await frames(60)
	await shot(out + "4reddot.png")
	m.ads.wanted = false
	await frames(20)
	G.set_loadout("optic", 4)
	await frames(100)
	m.ads.wanted = true
	await frames(40)
	m._on_pressed("zoom")
	await frames(40)
	await shot(out + "5scope.png")
	down(1, "fire")
	await frames(24)
	await shot(out + "6firing.png")
	up(1)
	await frames(60)
	RenderingServer.render_loop_enabled = true
	for i in 14:
		m.view.yaw -= 0.022
		await process_frame
	await shot(out + "7turning.png")
	m.ads.wanted = false
	await frames(20)
	G.set_loadout("optic", 15)
	m.view.yaw = 0.0
	await frames(100)
	m.ads.wanted = true
	await frames(60)
	m.view.yaw = -0.22
	await frames(30)
	await shot(out + "8thermal.png")
	m.ads.wanted = false
	G.set_loadout("optic", 1)
	G.put("laser_on", true)
	m.body.position = Vector3(-7, 0, -4)
	print("blind from ", m._dummies[-1]["node"].light_on)
	m.view.yaw = 0.0
	await frames(100)
	print("blind=", m._blind)
	await shot(out + "9blind.png")
	m.body.position = Vector3(0, 0, 0)
	m._on_pressed("light")
	m._on_pressed("laser")
	await frames(40)
	await shot(out + "10light.png")
	quit()
