extends RefCounted
## The names of keys in the words on the screen, as "Xô (F)": there for whoever plays with a keyboard, gone at the first
## touch and back at the next key. Words that stay on the screen are given with tell(); words made anew each frame go through words().

const NAMED := "\\s*\\((E|F|Shift|phím cách|Enter|W A S D)\\)"
static var shown := not (["mobile", "web_android", "web_ios"].any(OS.has_feature))
static var _named := RegEx.create_from_string(NAMED)


static func words(text: String) -> String: return text if shown else _named.sub(text, "", true)


static func tell(c: Control, text: String) -> Control:
	c.set_meta("keys", text); c.add_to_group("keys"); c.text = words(text); return c


## Every key and touch comes by here (main.gd).
static func heard(e: InputEvent, tree: SceneTree) -> void:
	var now := e is InputEventKey or shown and not (e is InputEventScreenTouch and e.device != InputEvent.DEVICE_ID_EMULATION) # a mouse is no finger
	if now == shown: return
	shown = now
	for c in tree.get_nodes_in_group("keys"): c.text = words(c.get_meta("keys"))
	if not shown: tree.call_group("only keys", "hide")
