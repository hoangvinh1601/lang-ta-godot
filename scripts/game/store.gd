extends RefCounted
## What this device remembers, all of it: the one place that reads, writes and wipes it (src/game/store.js on the web).
## In a browser the page keeps it (web/glue.js); the file is then only what a version before that left behind.
const FILES := ["life", "avatar", "settings", "keo-co"] # user://<name>.json
static var _page: JavaScriptObject = JavaScriptBridge.get_interface("window") if OS.has_feature("web") else null


static func path(name: String) -> String:
	return "user://%s.json" % name


## What was saved under this name, or null: nothing there, or not JSON.
static func read(name: String) -> Variant:
	var j := JSON.new(); var text = _page.langtaRead(name) if _page else null
	if text == null: text = FileAccess.get_file_as_string(path(name)) if FileAccess.file_exists(path(name)) else ""
	return j.data if j.parse(text) == OK else null


static func write(name: String, value: Variant) -> void:
	if _page: _page.langtaWrite(name, JSON.stringify(value)); return
	var f := FileAccess.open(path(name), FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(value))


static func wipe() -> void:
	for name in FILES:
		if _page: _page.langtaWipe(name)
		if FileAccess.file_exists(path(name)): DirAccess.remove_absolute(path(name))


# --- cleaning what was read: a save can be old, half written or edited by hand ---------------------
static func number(v) -> bool: return (v is float or v is int) and is_finite(v)
static func whole(v, most := 1e9) -> int: return int(minf(v, most)) if number(v) and v >= 0 and v == floorf(v) else 0
static func entries(v) -> Dictionary: return v if v is Dictionary else {}
