extends "res://tests/lib.gd"
# usage: PG_RELAY=ws://... PG_CODE=file -s res://tests/relay_edges.gd -- host|guest
var role := ""
func _initialize():
	role = OS.get_cmdline_user_args()[0]
	boot(); _go()
func say(t):
	print("R ", role, " ", Time.get_ticks_msec() / 1000, "s: ", t)
func wait(sec):
	var end = Time.get_ticks_msec() + int(sec * 1000.0)
	while Time.get_ticks_msec() < end:
		await process_frame
func until(test: Callable, sec: float) -> bool:
	var end = Time.get_ticks_msec() + int(sec * 1000.0)
	while Time.get_ticks_msec() < end:
		if test.call(): return true
		await process_frame
	return false
func _go():
	await frames(10); m.resume(); await frames(20)
	var code_file := OS.get_environment("PG_CODE")
	m.net.failed.connect(func(why): say("failed: " + why))
	m.net.closed.connect(func(why): say("closed: " + why))
	var net = m.net
	if role == "host":
		net.room_ready.connect(func(code): FileAccess.open(code_file, FileAccess.WRITE).store_string(code))
		net.host_room(m._my_info(), {"minutes": 5, "limit": 10, "one_shot": false})
		say("guest arrived %s" % await until(func(): return m._men.size() == 1, 90))
		# the relay goes down for a few seconds (the script restarts it)
		FileAccess.open(code_file + ".joined", FileAccess.WRITE).store_string("x")
		await wait(14)
		say("after relay restart: online=%s friends=%d" % [m._online, m._men.size()])
		m._leave()
		say("left")
		await wait(5)
	else:
		say("bad code: " + net.join_room("hello", m._my_info()))
		await until(func(): return FileAccess.file_exists(code_file), 20)
		var real := FileAccess.get_file_as_string(code_file)
		var wrong := real.substr(0, 5) + ("A" if real[5] != "A" else "B")
		net.join_room(wrong, m._my_info())
		say("waiting on a code nobody made")
		await wait(43)
		say("online=%s menu text: %s" % [m._online, m._net_label.text])
		say("real join: '%s'" % net.join_room(" " + real.substr(0, 3).to_lower() + "-" + real.substr(3), m._my_info()))
		say("joined %s" % await until(func(): return m._online, 20))
		await until(func(): return FileAccess.file_exists(code_file + ".joined"), 10)
		await wait(12)
		say("after relay restart: online=%s friends=%d" % [m._online, m._men.size()])
		await until(func(): return not m._online, 20)
		say("online=%s friends=%d menu text: %s" % [m._online, m._men.size(), m._net_label.text])
	quit()
