class_name Net
extends Node
# Online play. The same file runs in three places: the player's game (client), a
# phone that hosts, and the dedicated server (server/server.gd). The server owns
# health, deaths, scores and the match clock. It must not use any other game class.
# Messages starting s_ go to the server, c_ go to players.

const PORT := 24567
const MAX_PER_ROOM := 4     # one for each side of the map
const SHIELD_MS := 5000     # spawn protection; firing ends it early
# the four sides of the map: north, south, east, west. Any two are more than 50 m apart.
const SPAWNS := [Vector3(-14, 40.1, 38), Vector3(14, 40.1, -38), Vector3(30, 40.1, 12), Vector3(-30, 40.1, -12),
		Vector3(29, 40.1, 37), Vector3(-29, 40.1, -37), Vector3(29, 40.1, -37), Vector3(-29, 40.1, 37)]
const APART := 50.0
const MAX_ROOMS := 20
const RESPAWN_SECONDS := 3.0
# loaded only when used: the dedicated server copies this file alone
const RELAY := "res://scripts/relay_peer.gd"

const ZONE_DAMAGE := {"head": 4.0, "neck": 2.4, "torso": 1.0, "pelvis": 0.9, "arm": 0.6, "leg": 0.65}

signal joined(players: Dictionary, room: String, slot: int, spot: int)
signal room_ready(code: String)
signal failed(message: String)
signal closed(message: String)
signal player_added(id: int, info: Dictionary)
signal player_removed(id: int)
signal moved(id: int, at: Vector3, yaw: float, pitch: float, stance: int, lean: float, light: bool)
signal shot_heard(id: int, at: Vector3, sound: String)
signal damaged(target: int, attacker: int, zone: String, point: Vector3, direction: Vector3, hp: int)
signal killed(victim: int, killer: int, zone: String)
signal respawned(id: int, spot: int)
signal shielded(id: int, on: bool)
signal board(scores: Dictionary, seconds_left: int, limit: int, one_shot: bool)
signal match_over(top: int)

var serving := false
var _one_room := false
var online := false        # true once the server has let us into a room
var verbose := false
var room_code := ""        # the code to share, when playing by room code
var _wanted := {}          # what to send once the connection opens
var _address := ""
var _trying_until := 0.0   # keep retrying while a sleeping free server wakes up
var _retry_at := 0.0
var _rooms := {}
var _room_of := {}
var _tick := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_failed)
	multiplayer.server_disconnected.connect(func():
		var why := "The host left the room" if room_code != "" else "Lost the connection"
		(func():
			leave()
			closed.emit(why)).call_deferred())
	multiplayer.peer_disconnected.connect(_on_peer_left)


# ---------------------------------------------------------------- starting

# Returns "" on success, otherwise why not.
func serve(port: int) -> String:
	leave()
	var peer := WebSocketMultiplayerPeer.new()
	if peer.create_server(port) != OK:
		return "Could not open port %d" % port
	# players only ever talk to the server, which keeps rooms apart
	(multiplayer as SceneMultiplayer).server_relay = false
	multiplayer.multiplayer_peer = peer
	serving = true
	return ""


# This phone is the server and a player.
func host(info: Dictionary, rules: Dictionary, port: int = PORT) -> String:
	var problem := serve(port)
	if problem != "":
		return problem
	_one_room = true  # one phone, one match: room codes only matter on a server
	s_join.rpc_id(1, "local", info, rules)
	return ""


# ---------------------------------------------------------------- by room code

# This phone runs the match; friends reach it through the relay with the code.
func host_room(info: Dictionary, rules: Dictionary) -> void:
	leave()
	var peer: MultiplayerPeer = load(RELAY).new()
	peer.room_ready.connect(func(code: String):
		room_code = code
		room_ready.emit(code))
	peer.relay_failed.connect(_on_relay_failed)
	(multiplayer as SceneMultiplayer).server_relay = false
	peer.host_room()
	multiplayer.multiplayer_peer = peer
	serving = true
	_one_room = true
	s_join.rpc_id(1, "local", info, rules)


# Returns "" on success, otherwise why not.
func join_room(typed: String, info: Dictionary) -> String:
	leave()
	var script = load(RELAY)
	if not script.looks_like_code(typed):
		return "A room code is 6 characters, like 1K7QMX"
	var peer: MultiplayerPeer = script.new()
	peer.relay_failed.connect(_on_relay_failed)
	room_code = script.tidy(typed)
	_wanted = {"room": "local", "info": info, "rules": {}}
	peer.join_room(typed)
	multiplayer.multiplayer_peer = peer
	return ""


func _on_relay_failed(why: String) -> void:
	# after this call returns, so the peer is not closed from inside its own poll
	(func():
		leave()
		failed.emit(why)).call_deferred()


static func full_address(typed: String) -> String:
	var a := typed.strip_edges().trim_suffix("/")
	if a.begins_with("https://"):
		a = "wss://" + a.substr(8)
	elif a.begins_with("http://"):
		a = "ws://" + a.substr(7)
	if a.begins_with("ws://") or a.begins_with("wss://"):
		return a
	# a bare IP is a phone or PC host, a bare name is a hosted server
	if a.is_valid_ip_address():
		return "ws://%s:%d" % [a, PORT]
	if ":" in a:
		return "ws://" + a
	return "wss://" + a


func join(address: String, room: String, info: Dictionary, rules: Dictionary) -> String:
	leave()
	if address.strip_edges() == "":
		return "Type the server address first"
	_address = full_address(address)
	_wanted = {"room": room, "info": info, "rules": rules}
	_trying_until = Time.get_ticks_msec() / 1000.0 + 100.0
	return _connect()


func _connect() -> String:
	var peer := WebSocketMultiplayerPeer.new()
	peer.handshake_timeout = 80.0
	if peer.create_client(_address) != OK:
		_trying_until = 0.0
		return "That address is not valid"
	multiplayer.multiplayer_peer = peer
	return ""


func leave() -> void:
	_one_room = false
	online = false
	serving = false
	_rooms = {}
	_room_of = {}
	_trying_until = 0.0
	_retry_at = 0.0
	_wanted = {}
	room_code = ""
	if multiplayer.multiplayer_peer and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()


func _on_connected() -> void:
	_retry_at = 0.0
	if not _wanted.is_empty():
		s_join.rpc_id(1, _wanted["room"], _wanted["info"], _wanted["rules"])


func _on_failed() -> void:
	if room_code != "":
		return  # the relay says why, itself
	var now := Time.get_ticks_msec() / 1000.0
	if now < _trying_until:
		_retry_at = now + 3.0
	else:
		leave()
		failed.emit("Could not reach the server")


func _sender() -> int:
	var id := multiplayer.get_remote_sender_id()
	return id if id != 0 else multiplayer.get_unique_id()


func _from_server() -> bool:
	return _sender() == 1


# ---------------------------------------------------------------- server side

@rpc("any_peer", "call_local", "reliable")
func s_join(room: String, info: Dictionary, rules: Dictionary) -> void:
	if not serving:
		return
	var id := _sender()
	if _room_of.has(id):
		return
	var code := "LOCAL" if _one_room else room.strip_edges().to_upper().left(12)
	if code == "":
		code = "PUBLIC"
	if not _rooms.has(code):
		if _rooms.size() >= MAX_ROOMS:
			c_refused.rpc_id(id, "The server is full")
			return
		var minutes := clampi(int(rules.get("minutes", 5)), 1, 30)
		_rooms[code] = {"players": {}, "scores": {}, "minutes": minutes,
				"limit": clampi(int(rules.get("limit", 20)), 1, 100),
				"one_shot": bool(rules.get("one_shot", false)),
				"ends": Time.get_ticks_msec() + minutes * 60000}
	var r: Dictionary = _rooms[code]
	if r["players"].size() >= MAX_PER_ROOM:
		c_refused.rpc_id(id, "That room is full")
		return
	var clean := _clean_info(info)
	var taken := []
	for other in r["players"]:
		taken.append(int(r["players"][other]["info"]["slot"]))
	var slot := 0
	while slot in taken:
		slot += 1
	clean["slot"] = slot
	var spot := _spot(r, id, slot)
	var others := {}
	for other in r["players"]:
		others[other] = r["players"][other]["info"]
		c_added.rpc_id(other, id, clean)
	r["players"][id] = {"info": clean, "hp": 100, "alive": true, "at": SPAWNS[spot], "back_at": 0,
			"shield": Time.get_ticks_msec() + SHIELD_MS, "tokens": 8.0, "last_hit": 0}
	_room_of[id] = code
	c_joined.rpc_id(id, others, code, slot, spot)
	for other in r["players"]:
		if other != id:
			c_shield.rpc_id(other, id, true)
			if int(r["players"][other]["shield"]) > Time.get_ticks_msec():
				c_shield.rpc_id(id, other, true)
	c_shield.rpc_id(id, id, true)
	_send_board(code)
	if verbose:
		print("player %d joined room %s (%d in it)" % [id, code, r["players"].size()])


# Where to put somebody: their own side, unless an enemy is standing near it, then the
# side that is furthest from every enemy.
func _spot(r: Dictionary, id: int, slot: int) -> int:
	# the first four are the sides of the map; the corners are the fallback
	var best := slot % 4
	var best_gap := _gap(r, id, SPAWNS[best])
	if best_gap >= APART:
		return best
	for i in SPAWNS.size():
		var gap := _gap(r, id, SPAWNS[i])
		if gap > best_gap + 0.5:
			best = i
			best_gap = gap
	return best


func _gap(r: Dictionary, id: int, at: Vector3) -> float:
	var nearest := INF
	for other in r["players"]:
		if other != id and r["players"][other]["alive"]:
			nearest = minf(nearest, at.distance_to(r["players"][other]["at"]))
	return nearest


func _revive(code: String, id: int) -> void:
	var r: Dictionary = _rooms[code]
	var who: Dictionary = r["players"][id]
	var spot := _spot(r, id, int(who["info"]["slot"]))
	who["alive"] = true
	who["hp"] = 100
	who["at"] = SPAWNS[spot]
	who["shield"] = Time.get_ticks_msec() + SHIELD_MS
	for other in r["players"]:
		c_respawned.rpc_id(other, id, spot)
		c_shield.rpc_id(other, id, true)


func _unshield(r: Dictionary, id: int) -> void:
	r["players"][id]["shield"] = 0
	for other in r["players"]:
		c_shield.rpc_id(other, id, false)


func _clean_info(info: Dictionary) -> Dictionary:
	var loadout := {}
	var given = info.get("loadout", {})
	if given is Dictionary:
		for key in ["weapon", "optic", "muzzle", "grip", "stock", "magazine", "laser", "parts"]:
			loadout[key] = clampi(int(given.get(key, 0)), 0, 31)
	return {"loadout": loadout}


func _on_peer_left(id: int) -> void:
	if not serving or not _room_of.has(id):
		return
	var code: String = _room_of[id]
	_room_of.erase(id)
	var r: Dictionary = _rooms[code]
	r["players"].erase(id)
	r["scores"].erase(id)
	for other in r["players"]:
		c_removed.rpc_id(other, id)
	if r["players"].is_empty():
		_rooms.erase(code)
	if verbose:
		print("player %d left room %s" % [id, code])


func _mine() -> Array:
	# [sender id, room, player record] or [] when the sender is not in a room
	if not serving:
		return []
	var id := _sender()
	if not _room_of.has(id):
		return []
	var r: Dictionary = _rooms[_room_of[id]]
	return [id, r, r["players"][id]]


@rpc("any_peer", "call_local", "unreliable_ordered")
func s_state(at: Vector3, yaw: float, pitch: float, stance: int, lean: float, light: bool) -> void:
	var me := _mine()
	# a dead player's late messages must not move them back from their new spawn
	if me.is_empty() or not at.is_finite() or not me[2]["alive"]:
		return
	me[2]["at"] = at
	for other in me[1]["players"]:
		if other != me[0]:
			c_state.rpc_id(other, me[0], at, yaw, pitch, clampi(stance, 0, 2), clampf(lean, -1.0, 1.0), light)


@rpc("any_peer", "call_local", "unreliable")
func s_fire(at: Vector3, sound: String) -> void:
	var me := _mine()
	if me.is_empty() or not at.is_finite():
		return
	if int(me[2]["shield"]) > 0:
		_unshield(me[1], me[0])
	for other in me[1]["players"]:
		if other != me[0]:
			c_fire.rpc_id(other, me[0], at, sound.left(16))


@rpc("any_peer", "call_local", "reliable")
func s_hit(target: int, zone: String, point: Vector3, direction: Vector3, damage: float) -> void:
	var me := _mine()
	if me.is_empty() or not ZONE_DAMAGE.has(zone) or not point.is_finite() or not direction.is_finite():
		return
	var r: Dictionary = me[1]
	var shooter: Dictionary = me[2]
	if not shooter["alive"] or target == me[0] or not r["players"].has(target):
		return
	var victim: Dictionary = r["players"][target]
	var now := Time.get_ticks_msec()
	# no faster than any rifle here can fire, counted loosely: over the internet several
	# honest hits can arrive in the same instant
	shooter["tokens"] = minf(8.0, float(shooter["tokens"]) + (now - int(shooter["last_hit"])) * 0.018)
	shooter["last_hit"] = now
	if not victim["alive"] or int(victim["shield"]) > now or float(shooter["tokens"]) < 1.0 \
			or shooter["at"].distance_to(victim["at"]) > 250.0:
		return
	shooter["tokens"] = float(shooter["tokens"]) - 1.0
	var dealt := 1000.0 if r["one_shot"] else clampf(damage, 0.0, 130.0) * float(ZONE_DAMAGE[zone])
	victim["hp"] = maxi(0, int(victim["hp"]) - int(round(dealt)))
	for p in r["players"]:
		c_hit.rpc_id(p, target, me[0], zone, point, direction.normalized(), victim["hp"])
	if int(victim["hp"]) > 0:
		return
	victim["alive"] = false
	victim["back_at"] = now + int(RESPAWN_SECONDS * 1000.0)
	r["scores"][me[0]] = int(r["scores"].get(me[0], 0)) + 1
	for p in r["players"]:
		c_killed.rpc_id(p, target, me[0], zone)
	var code: String = _room_of[me[0]]
	_send_board(code)
	if int(r["scores"][me[0]]) >= int(r["limit"]):
		_finish(code)


func _send_board(code: String) -> void:
	var r: Dictionary = _rooms[code]
	var left := maxi(0, int((int(r["ends"]) - Time.get_ticks_msec()) / 1000.0))
	for p in r["players"]:
		c_board.rpc_id(p, r["scores"], left, r["limit"], r["one_shot"])


func _finish(code: String) -> void:
	var r: Dictionary = _rooms[code]
	var top := 0
	for id in r["scores"]:
		top = maxi(top, int(r["scores"][id]))
	for p in r["players"]:
		c_over.rpc_id(p, top)
	r["scores"] = {}
	r["ends"] = Time.get_ticks_msec() + int(r["minutes"]) * 60000
	for p in r["players"]:
		r["players"][p]["alive"] = false
	for p in r["players"]:
		_revive(code, p)


func _process(delta: float) -> void:
	if _retry_at > 0.0 and Time.get_ticks_msec() / 1000.0 >= _retry_at:
		_retry_at = 0.0
		if _connect() != "":
			failed.emit("Could not reach the server")
	if not serving:
		return
	var now := Time.get_ticks_msec()
	_tick += delta
	var second := _tick >= 1.0
	if second:
		_tick = 0.0
	for code in _rooms.keys():
		var r: Dictionary = _rooms[code]
		for p in r["players"]:
			var who: Dictionary = r["players"][p]
			if not who["alive"] and now >= int(who["back_at"]):
				_revive(code, p)
			elif int(who["shield"]) > 0 and now >= int(who["shield"]):
				_unshield(r, p)
		if second:
			if now >= int(r["ends"]):
				_finish(code)
			_send_board(code)


# ---------------------------------------------------------------- player side

@rpc("any_peer", "call_local", "reliable")
func c_joined(players: Dictionary, room: String, slot: int, spot: int) -> void:
	if _from_server():
		online = true
		_trying_until = 0.0
		joined.emit(players, room, slot, spot)


@rpc("any_peer", "call_local", "reliable")
func c_refused(why: String) -> void:
	if _from_server():
		leave()
		failed.emit(why)


@rpc("any_peer", "call_local", "reliable")
func c_added(id: int, info: Dictionary) -> void:
	if _from_server() and online:
		player_added.emit(id, info)


@rpc("any_peer", "call_local", "reliable")
func c_removed(id: int) -> void:
	if _from_server() and online:
		player_removed.emit(id)


@rpc("any_peer", "call_local", "unreliable_ordered")
func c_state(id: int, at: Vector3, yaw: float, pitch: float, stance: int, lean: float, light: bool) -> void:
	if _from_server() and online:
		moved.emit(id, at, yaw, pitch, stance, lean, light)


@rpc("any_peer", "call_local", "unreliable")
func c_fire(id: int, at: Vector3, sound: String) -> void:
	if _from_server() and online:
		shot_heard.emit(id, at, sound)


@rpc("any_peer", "call_local", "reliable")
func c_hit(target: int, attacker: int, zone: String, point: Vector3, direction: Vector3, hp: int) -> void:
	if _from_server() and online:
		damaged.emit(target, attacker, zone, point, direction, hp)


@rpc("any_peer", "call_local", "reliable")
func c_killed(victim: int, killer: int, zone: String) -> void:
	if _from_server() and online:
		killed.emit(victim, killer, zone)


@rpc("any_peer", "call_local", "reliable")
func c_respawned(id: int, spot: int) -> void:
	if _from_server() and online:
		respawned.emit(id, clampi(spot, 0, SPAWNS.size() - 1))


@rpc("any_peer", "call_local", "reliable")
func c_shield(id: int, on: bool) -> void:
	if _from_server() and online:
		shielded.emit(id, on)


@rpc("any_peer", "call_local", "reliable")
func c_board(scores: Dictionary, seconds_left: int, limit: int, one_shot: bool) -> void:
	if _from_server() and online:
		board.emit(scores, seconds_left, limit, one_shot)


@rpc("any_peer", "call_local", "reliable")
func c_over(top: int) -> void:
	if _from_server() and online:
		match_over.emit(top)
