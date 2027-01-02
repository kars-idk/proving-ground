extends "res://tests/lib.gd"
func key(code, on):
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = on
	Input.parse_input_event(e)
func click(button, on):
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = on
	e.position = Vector2(640, 360)
	Input.parse_input_event(e)
func _init():
	await process_frame
	boot()
	await frames(5)
	m.resume()
	await frames(30)
	print("INFO pc=", G.pc)
	var z0: float = m.body.position.z
	key(KEY_W, true)
	await frames(60)
	print("INFO walked ", snappedf(z0 - m.body.position.z, 0.01))
	key(KEY_SHIFT, true)
	await frames(60)
	print("INFO sprinting=", m.body.sprinting)
	key(KEY_SHIFT, false)
	key(KEY_W, false)
	await frames(40)
	var a0: float = m.view.aim_angles().y
	var mm := InputEventMouseMotion.new()
	mm.relative = Vector2(200, 0)
	mm.screen_relative = Vector2(200, 0)
	Input.parse_input_event(mm)
	await frames(10)
	print("INFO mouse turned ", snappedf(rad_to_deg(m.view.aim_angles().y - a0), 0.1), " mode=", Input.mouse_mode)
	var ammo: int = m.weapon.magazine
	click(MOUSE_BUTTON_LEFT, true)
	await frames(30)
	click(MOUSE_BUTTON_LEFT, false)
	print("INFO fired ", ammo - m.weapon.magazine)
	click(MOUSE_BUTTON_RIGHT, true)
	await frames(30)
	print("INFO aiming=", m.ads.wanted)
	click(MOUSE_BUTTON_RIGHT, false)
	key(KEY_F, true)
	key(KEY_F, false)
	await frames(30)
	print("INFO light=", m._light_on)
	await shot("/root/run/look/14pc.png")
	quit()
