extends "res://tests/lib.gd"
func _initialize():
	boot(); _go()
func _go():
	await frames(20)
	await shot("/root/run/menu.png")
	for n in m.get_children():
		if n is CanvasLayer and n.layer == 10:
			n.get_child(0).get_child(0).pressed.emit()
	await frames(5)
	await shot("/root/run/menu_mp.png")
	quit()
