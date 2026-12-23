extends RefCounted
## Talks to the Làng Ta test server (lang-ta-web/server) over WebSocket.
## Same interface as LocalSession, plus room, start() and the signals below.
## Point it at any host later: only the URL changes.

signal room_changed(room: Dictionary)
signal failed(message: String)

var me := ""
var room := {}
var _ws := WebSocketPeer.new()
var _hello: Dictionary
var _last := {}
var _events := []
var _sent_move := ""
var _opened := false


func _init(url: String, hello: Dictionary) -> void:
	_hello = hello
	if _ws.connect_to_url(url) != OK:
		_opened = true; _fail.call_deferred("no-server")


## What a player reads for each thing that can go wrong with a server (SAY in lang-ta-web, src/net/session.js).
func _fail(code: String) -> void:
	failed.emit(JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/village.json")).SAY.get(code, "Máy chủ không hiểu, mở lại game rồi thử lại nhé"))


func config() -> Dictionary:
	return room.config


func online() -> bool:
	return true


func update(_dt: float) -> void:
	_ws.poll()
	var st := _ws.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN and not _opened:
		_opened = true
		_send(_hello)
	if st == WebSocketPeer.STATE_CLOSED and not _opened:
		_opened = true
		_fail("no-server")
	while _ws.get_available_packet_count() > 0:
		var msg = JSON.parse_string(_ws.get_packet().get_string_from_utf8())
		if typeof(msg) != TYPE_DICTIONARY:
			continue
		match msg.get("t"):
			"room":
				me = msg.you
				room = msg
				room_changed.emit(msg)
			"state": # a full snapshot (s) now and then, otherwise only the fields that changed (d)
				if msg.has("s"): _last = msg.s
				elif msg.has("d") and not _last.is_empty(): _last.merge(msg.d, true)
				_events.append_array(msg.ev)
			"error":
				_fail(str(msg.get("msg")))


func state() -> Dictionary:
	return _last


func events() -> Array:
	var e := _events
	_events = []
	return e


func move(mx: float, mz: float) -> void:
	var key := "%.2f,%.2f" % [mx, mz]
	if key != _sent_move:
		_sent_move = key
		_send({"t": "input", "mx": mx, "mz": mz})


func place(cell: int = -1) -> void:
	_sent_move = ""
	_send({"t": "input", "mx": 0, "mz": 0, "place": true} if cell < 0 else {"t": "place", "cell": cell})


func shove() -> void:
	_sent_move = ""
	_send({"t": "input", "mx": 0, "mz": 0, "shove": true})


func start() -> void:
	_send({"t": "start"})


func close() -> void:
	_ws.close()


func _send(msg: Dictionary) -> void:
	if _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify(msg))
