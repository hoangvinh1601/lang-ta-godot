extends Node
## Settings, music and sound, kept by Store. One node under main, reached as Prefs.
## Quality "thap" draws the 3D view at 70% and turns shadows off, for weak phones.

## Which build this is: tools/publish.py writes it into the page.
static var VERSION: String = str(JavaScriptBridge.eval("(document.querySelector('meta[name=ban]') || {}).content || 'đang làm'")) if OS.has_feature("web") else "đang làm"
const Store := preload("res://scripts/game/store.gd")
const TRACKS := [["bai-1", "Sáo trúc"], ["bai-2", "Làng quê lãng mạn"], ["bai-4", "Mặt hồ chiều"]]
const SFX := {"step": ["footstep00.mp3", "footstep02.mp3", "footstep04.mp3", "footstep06.mp3"], "coin": ["handleCoins.mp3", "handleCoins2.mp3"],
	"page": ["bookFlip1.mp3"], "door": ["doorOpen_1.mp3"], "drop": ["dropLeather.mp3"], "bell": ["bell.wav"], "splash": ["splash.wav"],
	"rustle": ["rustle.mp3"], "knock": ["knock.mp3"], "clink": ["clink.mp3"], "quack": ["quack.mp3"], "bark": ["bark.mp3"], "moo": ["moo.mp3"], "drum": ["drum.mp3"], "cheer": ["cheer.mp3"]}

var data := {"music": 0.35, "sfx": 0.5, "quality": "cao", "track": 0}
var _music := AudioStreamPlayer.new()
var _fx: Array = []


func _ready() -> void:
	var saved := Store.entries(Store.read("settings")) # each by what it may be: JSON knows no whole numbers
	for k in ["music", "sfx"]: if Store.number(saved.get(k)) and saved[k] >= 0 and saved[k] <= 1: data[k] = float(saved[k])
	if saved.get("quality") == "thap": data.quality = "thap"
	if range(-1, TRACKS.size()).has(int(saved.track) if Store.number(saved.get("track")) else 0): data.track = int(saved.get("track", 0))
	_read_level(); _start_level = level
	if not OS.has_feature("web"): Engine.max_fps = 60
	get_viewport().size_changed.connect(_resolution)
	if OS.has_feature("web"): # in the browser the page plays everything (web/glue.js)
		var all := []; for k in SFX: all += SFX[k].map(func(f): return "sfx/" + f)
		JavaScriptBridge.eval("langtaSounds(%s)" % JSON.stringify(all))
	else:
		add_child(_music); for i in 4: var p := AudioStreamPlayer.new(); add_child(p); _fx.append(p)
	apply()


func save() -> void: Store.write("settings", data)


func apply() -> void:
	var song: String = "" if data.track < 0 else "%s.mp3" % TRACKS[data.track][0]
	if OS.has_feature("web"): JavaScriptBridge.eval("langtaMusic('%s', %f)" % ["music/" + song if song else "", data.music])
	elif song == "": _music.stop()
	else:
		_music.volume_db = linear_to_db(maxf(data.music, 0.001))
		if not _music.playing: _music.stream = load("res://assets/audio/music/" + song); _music.stream.loop = true; _music.play()
	_resolution()


## How much to draw. In the browser the page's guard (web/guard.js) picks the level: it starts light, rises only while
## frames stay smooth and drops when they come late. A PC starts at the top and steps down here.
## A pixel of ours for each one of the screen from the level everybody starts at (the same numbers as the web build's settings.js).
const PIXELS := [1.2e6, 2.1e6, 2.1e6, 3.0e6] # the most 3D pixels a frame may have at each level, whatever the screen
const LOST := 0.6e6 # after the browser took the graphics away
var light: bool = OS.has_feature("web") and JavaScriptBridge.eval("!!(window.langtaGuard && window.langtaGuard.light)") == true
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
	var l: int = mini(level, 1) if data.quality == "thap" else level; var all := minf(1.0, (3.0 if l > 2 else 2.0) / maxf(1.0, _dense())); var r := sqrt((LOST if light else PIXELS[l]) / maxf(px.x * px.y, 1.0))
	get_viewport().scaling_3d_scale = all if r > all * 0.9 else maxf(r, 0.4) # nearly all of them is the worst bargain: as soft as far fewer, and hardly quicker


## Points of the screen for each one the page counts in: 2 or 3 on a phone.
func _dense() -> float: return float(JavaScriptBridge.eval("devicePixelRatio")) if OS.has_feature("web") else 1.0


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
	var file: String = SFX[kind].pick_random(); var loud: float = vol * data.sfx * 2.0
	if OS.has_feature("web"): JavaScriptBridge.eval("langtaSound('sfx/%s', %f)" % [file, loud]); return
	for p in _fx:
		if not p.playing: p.stream = load("res://assets/audio/sfx/" + file); p.volume_db = linear_to_db(maxf(loud, 0.001)); p.play(); return


func report(text: String) -> String:
	return "%s\n\nLàng Ta Godot %s\n%s %s\nđồ họa: %s" % [text if text != "" else "(chưa mô tả)", VERSION, OS.get_name(), OS.get_model_name(), data.quality]
