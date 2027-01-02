extends "res://tests/lib.gd"
func _init():
	await process_frame
	boot()
	await frames(5)
	m.resume()
	G.set_loadout("weapon", 4)
	await frames(90)
	await shot("/root/run/shots/hold_416.png")
	G.put("show_mag", false)
	await frames(60)
	await shot("/root/run/shots/hold_416_nomag.png")
	quit()
