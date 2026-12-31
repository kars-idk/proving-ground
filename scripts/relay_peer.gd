extends MultiplayerPeerExtension
# Online play by room code. Both phones connect out to a free public MQTT relay and pass
# the game's packets through it, so nobody types, sends or sees anybody else's IP address.
# The phone that made the room is the server. The first character of a code names the
# relay, the other five name the room.
#
# Godot's own RPCs run on top of this unchanged: it is just another MultiplayerPeer.

signal room_ready(code: String)   # the host's code can be shared now
signal relay_failed(why: String)

const RELAYS := ["wss://broker.hivemq.com:8884/mqtt", "wss://broker.emqx.io:8084/mqtt",
		"wss://test.mosquitto.org:8081"]
const LETTERS := "ABCDEFGHJKMNPQRSTUVWXYZ23456789"  # none that look alike
const TOPIC := "provingground/1/"

const HELLO := 1
const WELCOME := 2
const DATA := 3
const BYE := 4
const PING := 5

const FLUSH_EVERY := 40        # ms: packets for one player travel together
const PING_EVERY := 2000
const SILENT_AFTER := 15000    # ms without a word and a player is gone
const RELAY_PATIENCE := 8000
const JOIN_PATIENCE := 40000   # the host may be away sending the code to a friend

var code := ""

var _hosting := false
var _id := 0
var _status := MultiplayerPeer.CONNECTION_DISCONNECTED
var _relay := 0
var _socket: WebSocketPeer
var _stream := PackedByteArray()
var _step := "off"             # socket, hello-relay, subscribing, open
var _step_started := 0
var _lost_at := 0
var _peers := {}               # peer id -> time last heard
var _inbox := []               # [from, bytes]
var _outbox := {}              # peer id -> [bytes]
var _target := 0
var _channel := 0
var _mode := MultiplayerPeer.TRANSFER_MODE_RELIABLE
var _refusing := false
var _last_flush := 0
var _last_ping := 0
var _last_keepalive := 0
var _last_hello := 0
var _last_poll := 0
var _join_started := 0


static func tidy(typed: String) -> String:
	return typed.to_upper().replace(" ", "").replace("-", "")


static func looks_like_code(typed: String) -> bool:
	var c := tidy(typed)
	if c.length() != 6 or int(c[0]) < 1 or int(c[0]) > RELAYS.size():
		return false
	for i in range(1, 6):
		if not LETTERS.contains(c[i]):
			return false
	return true


func _relay_url(index: int) -> String:
	var local := OS.get_environment("PG_RELAY")  # tests run their own relay
	return local if local != "" else RELAYS[index]


# ---------------------------------------------------------------- starting

func host_room() -> void:
	_hosting = true
	_id = 1
	_status = MultiplayerPeer.CONNECTION_CONNECTED  # the host can play at once
	var crypto := Crypto.new()
	var random := crypto.generate_random_bytes(5)
	var tail := ""
	for b in random:
		tail += LETTERS[b % LETTERS.length()]
	code = tail
	_relay = 0
	_open_socket()


func join_room(typed: String) -> void:
	var c := tidy(typed)
	_hosting = false
	_id = randi_range(2, 0x7fffffff)
	_status = MultiplayerPeer.CONNECTION_CONNECTING
	_relay = int(c[0]) - 1
	code = c.substr(1)
	_join_started = Time.get_ticks_msec()
	_open_socket()


func full_code() -> String:
	return str(_relay + 1) + code


func _open_socket() -> void:
	_socket = WebSocketPeer.new()
	_socket.supported_protocols = PackedStringArray(["mqtt"])
	_socket.inbound_buffer_size = 1 << 20
	_socket.outbound_buffer_size = 1 << 20
	_socket.max_queued_packets = 4096
	_stream.clear()
	_step = "socket"
	_step_started = Time.get_ticks_msec()
	if _socket.connect_to_url(_relay_url(_relay)) != OK:
		_relay_broke()


func _topic(peer: int) -> String:
	return TOPIC + code + ("/host" if peer == 1 else "/p%d" % peer)


# ---------------------------------------------------------------- MQTT

func _packet(first: int, body: PackedByteArray) -> void:
	var out := PackedByteArray([first])
	var left := body.size()
	while true:
		var digit := left % 128
		left = left / 128
		out.append(digit | 0x80 if left > 0 else digit)
		if left == 0:
			break
	out.append_array(body)
	if _socket and _socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_socket.send(out)


static func _text(s: String) -> PackedByteArray:
	var bytes := s.to_utf8_buffer()
	var out := PackedByteArray([bytes.size() >> 8, bytes.size() & 0xff])
	out.append_array(bytes)
	return out


func _say_hello_to_relay() -> void:
	var name := "pg%08x%08x" % [randi(), randi()]
	var body := _text("MQTT")
	var flags := 0x02  # clean session
	if not _hosting:
		flags |= 0x04  # if this phone drops, the relay says goodbye for it
	body.append_array(PackedByteArray([4, flags, 0, 30]))
	body.append_array(_text(name.substr(0, 23)))
	if not _hosting:
		body.append_array(_text(_topic(1)))
		var will := _message(BYE, PackedByteArray())
		body.append_array(PackedByteArray([will.size() >> 8, will.size() & 0xff]))
		body.append_array(will)
	_packet(0x10, body)


func _subscribe() -> void:
	var body := PackedByteArray([0, 1])
	body.append_array(_text(_topic(_id)))
	body.append(0)
	_packet(0x82, body)


func _publish(peer: int, payload: PackedByteArray) -> void:
	var body := _text(_topic(peer))
	body.append_array(payload)
	_packet(0x30, body)


func _message(kind: int, data: PackedByteArray) -> PackedByteArray:
	var out := PackedByteArray([kind, 0, 0, 0, 0])
	out.encode_u32(1, _id)
	out.append_array(data)
	return out


func _read_stream() -> void:
	while _stream.size() >= 2:
		var length := 0
		var shift := 0
		var at := 1
		while true:
			if at >= _stream.size():
				return
			var digit := _stream[at]
			length |= (digit & 0x7f) << shift
			shift += 7
			at += 1
			if digit & 0x80 == 0:
				break
			if shift > 21:
				_stream.clear()
				return
		if _stream.size() < at + length:
			return
		var first := _stream[0]
		var body := _stream.slice(at, at + length)
		_stream = _stream.slice(at + length)
		_on_mqtt(first, body)
		if _step == "off":
			return


func _on_mqtt(first: int, body: PackedByteArray) -> void:
	match first >> 4:
		2:  # accepted by the relay
			if body.size() >= 2 and body[1] == 0:
				_step = "subscribing"
				_subscribe()
			else:
				_relay_broke()
		9:  # listening
			_step = "open"
			_lost_at = 0
			if _hosting:
				room_ready.emit(full_code())
			elif _status == MultiplayerPeer.CONNECTION_CONNECTING:
				_hello()
		3:
			if body.size() < 2:
				return
			var skip := 2 + ((body[0] << 8) | body[1]) + (2 if first & 0x06 else 0)
			if skip < body.size():
				_on_message(body.slice(skip))


# ---------------------------------------------------------------- the room

func _hello() -> void:
	_last_hello = Time.get_ticks_msec()
	_publish(1, _message(HELLO, PackedByteArray()))


func _on_message(payload: PackedByteArray) -> void:
	if payload.size() < 5:
		return
	var kind := payload[0]
	var from := payload.decode_u32(1)
	var now := Time.get_ticks_msec()
	if _hosting:
		if from < 2 or from > 0x7fffffff:
			return
		if kind == HELLO:
			if not _peers.has(from):
				if _refusing or _peers.size() >= 9:
					return
				_peers[from] = now
				_publish(from, _message(WELCOME, PackedByteArray()))
				peer_connected.emit(from)
			else:
				_publish(from, _message(WELCOME, PackedByteArray()))
			return
	elif from != 1:
		return
	if not _hosting and kind == WELCOME and _status == MultiplayerPeer.CONNECTION_CONNECTING:
		_peers[1] = now
		_status = MultiplayerPeer.CONNECTION_CONNECTED
		peer_connected.emit(1)
		return
	if not _peers.has(from):
		return
	_peers[from] = now
	if kind == DATA:
		var at := 5
		while at + 2 <= payload.size():
			var size := payload.decode_u16(at)
			at += 2
			if size == 0 or at + size > payload.size():
				break
			_inbox.append([from, payload.slice(at, at + size)])
			at += size
	elif kind == BYE:
		_gone(from)


func _gone(peer: int) -> void:
	if not _peers.has(peer):
		return
	_peers.erase(peer)
	_outbox.erase(peer)
	peer_disconnected.emit(peer)
	if not _hosting:
		_stop()


func _flush() -> void:
	for peer in _outbox:
		var bundle := PackedByteArray()
		for data: PackedByteArray in _outbox[peer]:
			var size := PackedByteArray([0, 0])
			size.encode_u16(0, data.size())
			bundle.append_array(size)
			bundle.append_array(data)
			if bundle.size() > 8000:
				_publish(peer, _message(DATA, bundle))
				bundle = PackedByteArray()
		if not bundle.is_empty():
			_publish(peer, _message(DATA, bundle))
	_outbox.clear()


# A relay that cannot be reached: a new room tries the next one. A room that was already
# running reconnects to the same one, because the code names it.
func _relay_broke() -> void:
	var now := Time.get_ticks_msec()
	var was_running := _lost_at != 0 or _step == "open"
	if _socket:
		_socket.close()
		_socket = null
	_step = "off"
	if was_running:
		if _lost_at == 0:
			_lost_at = now
		if now - _lost_at < 30000:
			_step = "retry"
			_step_started = now
			return
		_give_up("Lost the connection")
	elif _hosting and _relay + 1 < RELAYS.size() and OS.get_environment("PG_RELAY") == "":
		_relay += 1
		_open_socket()
	else:
		_give_up("Could not reach the online service")


func _give_up(why: String) -> void:
	relay_failed.emit(why)
	_stop()


func _stop() -> void:
	_status = MultiplayerPeer.CONNECTION_DISCONNECTED
	_step = "off"
	if _socket:
		_socket.close()
		_socket = null
	_peers.clear()
	_outbox.clear()
	_inbox.clear()


# ---------------------------------------------------------------- MultiplayerPeer

func _poll() -> void:
	if _step == "off":
		return
	var now := Time.get_ticks_msec()
	# the phone was asleep or in another app: nobody has had a chance to talk, so wait again
	if _last_poll and now - _last_poll > 3000:
		for peer in _peers:
			_peers[peer] = now
		if not _hosting:
			_join_started += now - _last_poll
	_last_poll = now
	if _step == "retry":
		if now - _step_started >= 2000:
			_open_socket()
		return
	_socket.poll()
	var state := _socket.get_ready_state()
	if state == WebSocketPeer.STATE_OPEN:
		if _step == "socket":
			_step = "hello-relay"
			_say_hello_to_relay()
		while _socket and _socket.get_available_packet_count() > 0:
			_stream.append_array(_socket.get_packet())
			_read_stream()
			if _step == "off":
				return
	elif state == WebSocketPeer.STATE_CLOSED:
		_relay_broke()
		return
	if _step != "open" and now - _step_started > RELAY_PATIENCE:
		_relay_broke()
		return
	if not _hosting and _status == MultiplayerPeer.CONNECTION_CONNECTING:
		if now - _join_started > JOIN_PATIENCE:
			_give_up("No room with that code. Check it, and keep the host's game open")
			return
		if _step == "open" and now - _last_hello > 2000:
			_hello()
	if _step != "open":
		return
	if now - _last_keepalive > 15000:
		_last_keepalive = now
		_packet(0xc0, PackedByteArray())
	if now - _last_ping > PING_EVERY:
		_last_ping = now
		for peer in _peers:
			_publish(peer, _message(PING, PackedByteArray()))
	if now - _last_flush >= FLUSH_EVERY:
		_last_flush = now
		_flush()
	for peer in _peers.keys():
		if now - _peers[peer] > SILENT_AFTER:
			_gone(peer)


func _close() -> void:
	if _step == "open":
		_flush()
		for peer in _peers:
			_publish(peer, _message(BYE, PackedByteArray()))
	_stop()


func _disconnect_peer(peer: int, force: bool) -> void:
	if _peers.has(peer):
		_publish(peer, _message(BYE, PackedByteArray()))
		if force:
			_peers.erase(peer)
			_outbox.erase(peer)
		else:
			_gone(peer)


func _put_packet_script(buffer: PackedByteArray) -> Error:
	for peer in _peers:
		if _target == 0 or _target == peer or (_target < 0 and peer != -_target):
			if not _outbox.has(peer):
				_outbox[peer] = []
			_outbox[peer].append(buffer)
	return OK


func _get_packet_script() -> PackedByteArray:
	return _inbox.pop_front()[1] if not _inbox.is_empty() else PackedByteArray()


func _get_available_packet_count() -> int:
	return _inbox.size()


func _get_packet_peer() -> int:
	return _inbox[0][0] if not _inbox.is_empty() else 0


func _get_packet_channel() -> int:
	return 0


func _get_packet_mode() -> MultiplayerPeer.TransferMode:
	return MultiplayerPeer.TRANSFER_MODE_RELIABLE


func _get_max_packet_size() -> int:
	return 60000


func _set_target_peer(peer: int) -> void:
	_target = peer


func _set_transfer_channel(channel: int) -> void:
	_channel = channel


func _get_transfer_channel() -> int:
	return _channel


func _set_transfer_mode(mode: MultiplayerPeer.TransferMode) -> void:
	_mode = mode


func _get_transfer_mode() -> MultiplayerPeer.TransferMode:
	return _mode


func _set_refuse_new_connections(enable: bool) -> void:
	_refusing = enable


func _is_refusing_new_connections() -> bool:
	return _refusing


func _is_server() -> bool:
	return _hosting


func _is_server_relay_supported() -> bool:
	return false


func _get_unique_id() -> int:
	return _id


func _get_connection_status() -> MultiplayerPeer.ConnectionStatus:
	return _status
