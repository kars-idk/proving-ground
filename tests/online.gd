extends "res://tests/lib.gd"
# usage: -s res://tests/online.gd -- shooter|victim|other [host|guest]
# host: this copy hosts like a phone; guest: joins it with its own room code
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
	m.net.damaged.connect(func(t, a, zone, p, d, hp): events.append("hit %s hp=%d" % [zone, hp]))
	m.net.killed.connect(func(v, k, zone): events.append("killed by " + zone))
	m.net.respawned.connect(func(id): events.append("respawned"))
	if mode == "guest" or (mode == "" and role == "shooter"): await wait(3.0)
	var problem = m.net.host(m._my_info(), rules) if mode == "host" else m.net.join("127.0.0.1", "other" if role == "other" else ("guest code" if mode == "guest" else "friends"), m._my_info(), rules)
	say("join " + ("ok" if problem == "" else problem))
	for i in 900:
		await process_frame
		if m._online: break
	say("joined=%s players_seen=%d" % [m._online, m._men.size()])
	if role == "victim":
		await wait(12.0 if mode == "host" else 9.0, Vector3(0, 40.05, -6.0))
		say("events " + str(events))
		say("hp=%d dead=%s" % [m._hp, m._dead])
		say("score: " + m._score_label.text)
		await wait(8.0)
		say("later: hp=%d dead=%s events %s" % [m._hp, m._dead, str(events)])
	elif role == "shooter":
		if mode == "host": await wait(5.0, Vector3(0, 40.05, 1.5))  # let the guest arrive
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
	else:
		await wait(14.0)
		say("players_seen=%d events=%s score: %s" % [m._men.size(), str(events), m._score_label.text])
	quit()
