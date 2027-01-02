extends "res://tests/lib.gd"
# usage: -s res://tests/online.gd -- shooter|victim|other [host|guest]
# host: this copy hosts like a phone; guest: joins it with its own room code
# rhost / rguest: the same by room code through a relay (PG_RELAY), code passed in PG_CODE
var role := ""
var events := []
func _initialize():
	role = OS.get_cmdline_user_args()[0]
	boot(); _go()
func say(t):
	print("R ", role, ": ", t)
# real time, because the server's respawn and match clocks run on it
func wait(sec, at = null):
	var end = Time.get_ticks_msec() + int(sec * 1000.0)
	while Time.get_ticks_msec() < end:
		if at != null and not m._dead: hold(at)
		await process_frame
func hold(at: Vector3):
	m.body.position = at; m.body.velocity = Vector3.ZERO
func _go():
	await frames(10); m.resume(); await frames(20)
	G.loadout = {"weapon": 0 if role == "shooter" else 1, "optic": 2, "muzzle": 0, "grip": 0, "stock": 0, "magazine": 0, "laser": 0}
	var args := OS.get_cmdline_user_args()
	var mode: String = args[1] if args.size() > 1 else ""
	var rules := {"minutes": 5, "limit": 10, "one_shot": false}
	var relayed := mode.begins_with("r")
	if relayed:
		# both carry the imported rifle, one with its scope and grip taken off
		G.loadout.merge({"weapon": 4, "parts": 5 if role == "shooter" else 0}, true)
	var code_file := OS.get_environment("PG_CODE")
	m.net.damaged.connect(func(t, a, zone, p, d, hp): events.append("hit %s hp=%d" % [zone, hp]))
	m.net.killed.connect(func(v, k, zone): events.append("killed by " + zone))
	m.net.respawned.connect(func(id, spot): events.append("respawned"))
	if mode == "guest" or (mode == "" and role == "shooter"): await wait(3.0)
	var problem := ""
	m.net.failed.connect(func(why): say("failed: " + why))
	m.net.closed.connect(func(why): say("closed: " + why))
	if mode == "rhost":
		m.net.room_ready.connect(func(code): FileAccess.open(code_file, FileAccess.WRITE).store_string(code.to_lower()))
		m.net.host_room(m._my_info(), rules)
	elif mode == "rguest":
		for i in 100:
			if FileAccess.file_exists(code_file) and FileAccess.get_file_as_string(code_file).length() == 6: break
			await wait(0.1)
		problem = m.net.join_room(FileAccess.get_file_as_string(code_file), m._my_info())
	elif mode == "host":
		problem = m.net.host(m._my_info(), rules)
	else:
		problem = m.net.join("127.0.0.1", "other" if role == "other" else ("guest code" if mode == "guest" else "friends"), m._my_info(), rules)
	say("join " + ("ok" if problem == "" else problem))
	for i in 900:
		await process_frame
		if m._online: break
	say("joined=%s players_seen=%d spawn=%s" % [m._online, m._men.size(), str(m.body.position.snapped(Vector3.ONE))])
	if role == "victim":
		await wait(14.0 if mode.ends_with("host") else 12.0, Vector3(0, 40.05, -6.0))
		say("events " + str(events))
		say("hp=%d dead=%s" % [m._hp, m._dead])
		say("score: " + m._score_label.text)
		await wait(8.0)
		say("later: hp=%d dead=%s events %s" % [m._hp, m._dead, str(events)])
	elif role == "shooter":
		await wait(6.0 if mode.ends_with("host") or relayed else 3.0, Vector3(0, 40.05, 1.5))  # let the guest arrive and protection run out
		for i in 90:
			hold(Vector3(0, 40.05, 1.5)); m.view.yaw = 0.0
			await process_frame
		for id in m._men:
			say("sees friend at %s visible=%s" % [m._men[id]["node"].position.snapped(Vector3.ONE * 0.1), m._men[id]["node"].visible])
		for k in 4:
			hold(Vector3(0, 40.05, 1.5)); m.view.yaw = 0.0; m.view.pitch = deg_to_rad(-2.9); m.view.clear_recoil()
			await frames(30)
			down(1, "fire"); await frames(3); up(1); await frames(30)
			say("after shot %d: %s  blood marks=%d" % [k + 1, str(events), m.blood._marks.filter(func(n): return n.visible).size()])
		var man = m._men.values()[0]["node"]
		say("friend alive on my screen=%s" % man.alive)
		await wait(5.0)
		say("after respawn alive=%s events=%s" % [man.alive if is_instance_valid(man) else "left", str(events)])
		say("score: " + m._score_label.text)
		if mode == "rhost": await wait(6.0)
	else:
		await wait(14.0)
		say("players_seen=%d events=%s score: %s" % [m._men.size(), str(events), m._score_label.text])
	quit()
