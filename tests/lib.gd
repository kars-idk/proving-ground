extends SceneTree
var m
var G
func boot():
	Engine.set_meta("no_intro", true)
	RenderingServer.render_loop_enabled = false
	DirAccess.remove_absolute("user://settings.cfg")
	m = load("res://main.tscn").instantiate()
	root.add_child(m)
	G = root.get_node("Settings")
func frames(n):
	for i in n: await process_frame
func btn(id):
	return m.hud.centre_of(id)
func down(i, id_or_pos):
	m.touch._down(i, btn(id_or_pos) if id_or_pos is String else id_or_pos)
func drag(i, at, rel):
	m.touch._drag(i, at, rel)
func up(i):
	m.touch._up(i)
func pitch() -> float:
	return rad_to_deg(m.view.aim_angles().x)
func yawd() -> float:
	return rad_to_deg(m.view.aim_angles().y)
func shot(path):
	RenderingServer.render_loop_enabled = true
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	RenderingServer.render_loop_enabled = false
