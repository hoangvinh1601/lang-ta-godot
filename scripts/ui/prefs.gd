extends Node
## Settings, music and sound, kept in user://settings.json. One node under main, reached as Prefs.
## Quality "thap" draws the 3D view at 70% and turns shadows off, for weak phones.

## Which build this is: tools/publish.py writes it into the page.
static var VERSION: String = str(JavaScriptBridge.eval("(document.querySelector('meta[name=ban]') || {}).content || 'đang làm'")) if OS.has_feature("web") else "đang làm"
const FILE := "user://settings.json"
const TRACKS := [["bai-1", "Sáo trúc"], ["bai-2", "Làng quê lãng mạn"], ["bai-4", "Mặt hồ chiều"]]
const SFX := {"step": ["footstep00", "footstep02", "footstep04", "footstep06"], "coin": ["handleCoins", "handleCoins2"],
	"page": ["bookFlip1"], "door": ["doorOpen_1"], "drop": ["dropLeather"], "pot": ["metalPot1"],
	"bell": ["bell.wav"], "splash": ["splash.wav"]}

var data := {"music": 0.35, "sfx": 0.5, "quality": "cao", "track": 0}
var errors: Array = []
var _music := AudioStreamPlayer.new()
var _fx: Array = []


func _ready() -> void:
	var saved = JSON.parse_string(FileAccess.get_file_as_string(FILE)) if FileAccess.file_exists(FILE) else null
	if saved is Dictionary:
		for k in data:
			if saved.has(k) and typeof(saved[k]) == typeof(data[k]):
				data[k] = saved[k]
	_read_level(); _start_level = level
	if not OS.has_feature("web"): Engine.max_fps = 60
	get_viewport().size_changed.connect(_resolution)
	add_child(_music)
	for i in 4:
		var p := AudioStreamPlayer.new(); add_child(p); _fx.append(p)
	apply()


func save() -> void:
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))


func apply() -> void:
	_music.volume_db = linear_to_db(maxf(data.music, 0.001))
	if data.track < 0:
		_music.stop()
	elif not _music.playing:
		var id: String = TRACKS[data.track][0]; var path := "res://assets/audio/music/%s.mp3" % id
		if ResourceLoader.exists(path): _play(load(path))
		else: _fetch(id) # the web build ships only the first song; the others download when picked (a smaller first load)
	_resolution()


func _play(st: AudioStream) -> void:
	if st is AudioStreamMP3: st.loop = true
	_music.stream = st; _music.play()


var _http: HTTPRequest
func _fetch(id: String) -> void:
	if _http: _http.cancel_request(); _http.queue_free()
	_http = HTTPRequest.new(); add_child(_http)
	_http.request_completed.connect(func(res, code, _h, body: PackedByteArray):
		if res == HTTPRequest.RESULT_SUCCESS and code == 200 and data.track >= 0 and TRACKS[data.track][0] == id:
			var st := AudioStreamMP3.new(); st.data = body; _play(st))
	_http.request("music/%s.mp3" % id)


## How much to draw. In the browser the page's guard (web/guard.js) picks the level: it starts light, rises only while
## frames stay smooth and drops when they come late. A PC starts at the top and steps down here.
const PIXELS := [0.6e6, 1.0e6, 1.6e6, 3.0e6] # the most 3D pixels a frame may have at each level, whatever the screen
var level := 3
var _start_level := 3
var _tick := 0.0
var _late := 0
signal level_changed


## What Cài đặt shows and sets. After the browser took the graphics away the guard stays at the lightest level; choosing Cao tries again.
func quality() -> String:
	return "thap" if OS.has_feature("web") and JavaScriptBridge.eval("window.langtaGuard.light") else str(data.quality)


func set_quality(q: String) -> void:
	data.quality = q
	if q == "cao" and OS.has_feature("web"): JavaScriptBridge.eval("window.langtaGuard.reset()")
	apply(); save()


func _read_level() -> void:
	if OS.has_feature("web"):
		var l = JavaScriptBridge.eval("window.langtaGuard ? window.langtaGuard.level : 3")
		_set_level(int(l) if l != null else 3)


func _set_level(l: int) -> void:
	if l == level: return
	level = l; _resolution(); level_changed.emit()


func _resolution() -> void:
	var px := get_viewport().get_visible_rect().size * get_viewport().get_screen_transform().get_scale()
	get_viewport().scaling_3d_scale = clampf(sqrt(PIXELS[mini(level, 1) if data.quality == "thap" else level] / maxf(px.x * px.y, 1.0)), 0.4, 1.0)


func _process(dt: float) -> void:
	_tick += dt
	if _tick < 1.0: return
	_tick = 0.0
	if OS.has_feature("web"): _read_level()
	elif DisplayServer.get_name() != "headless" and get_window().has_focus(): # three slow seconds in a row: one level down
		_late = _late + 1 if Engine.get_frames_per_second() < 45 else 0
		if _late >= 3 and level > 0: _late = 0; _set_level(level - 1)


## Shadows need their own shaders, so whether there are any is settled when a scene opens; a drop in level turns them off.
func shadows() -> bool:
	return data.quality != "thap" and _start_level > 1 and level > 1


func next_track() -> String:
	data.track = data.track + 1 if data.track + 1 < TRACKS.size() else -1
	_music.stop(); apply(); save()
	return track_label()


func track_label() -> String:
	return "Nhạc: tắt" if data.track < 0 else "Nhạc: " + TRACKS[data.track][1]


func sfx(kind: String, vol := 0.5) -> void:
	var list: Array = SFX.get(kind, [])
	if list.is_empty():
		return
	for p in _fx:
		if not p.playing:
			var f: String = list[randi() % list.size()]
			p.stream = load("res://assets/audio/sfx/%s" % (f if "." in f else f + ".mp3"))
			p.volume_db = linear_to_db(maxf(vol * data.sfx * 2.0, 0.001)); p.play(); return


func note_error(msg: String) -> void:
	errors.append(msg.left(300)); if errors.size() > 5: errors.pop_front()


func report(text: String) -> String:
	return "%s\n\nLàng Ta Godot %s\n%s %s\nđồ họa: %s\n%s" % [text if text != "" else "(chưa mô tả)", VERSION, OS.get_name(), OS.get_model_name(), data.quality, "\n".join(errors)]


## Wipe everything this game keeps on the device.
func wipe() -> void:
	for f in ["user://settings.json", "user://life.json", "user://avatar.json"]: # the character carries the player's name
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
