extends Control
## What every game on the screen has: the way out, a line about whose turn it is, a line about what to do, and when it is
## over who won, everybody's points, the reward, once more or back to the village.

const Style := preload("res://scripts/render/style.gd")
const Fit := preload("res://scripts/ui/fit.gd")
const Modes := preload("res://scripts/core/modes.gd")
const Keys := preload("res://scripts/render/keys.gd")
const Joystick := preload("res://scripts/ui/joystick.gd")
const Verdict := preload("res://scripts/game/verdict.gd")
const HowTo := preload("res://scripts/ui/howto.gd")
const Bubble := preload("res://scripts/render/bubble.gd")
const LOOK := 1.4 # seconds to see how it ended before the result comes up
const CALM := 0.9 # and for as long it takes no press: those are the last ones on the button of the game, not its answer

signal left ## back to the village
signal finished(won: bool)
signal again ## the same game once more
signal practice ## the same, the easy one

var outdoors := false ## played out in the village, which stays in the picture round it
var stage := Control.new() ## where a flat board goes; it makes room for the result
var head := HBoxContainer.new() ## the row at the top: the lines, and what a game puts in the corner
var top := HFlowContainer.new()
var status := Style.chip()
var hint := Style.chip("", 16)
var note := Style.chip("", 16) ## what has just happened, for a moment (say)
var told := Bubble.new() ## the same, beside the place on the picture where it did (tell)
var _result: PanelContainer; var _wide := 0.0 # and how wide it would like to be


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE; for c in [stage, head, top]: c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.size_flags_horizontal = Control.SIZE_EXPAND_FILL; top.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; head.add_child(top)
	top.add_theme_constant_override("h_separation", 10); top.add_theme_constant_override("v_separation", 8)
	var out := Style.button("‹", left.emit); out.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; top.add_child(out); top.add_child(status); top.add_child(hint); top.add_child(note); note.visible = false
	told.add_theme_stylebox_override("normal", Style._box(Style.INK)); told.add_theme_color_override("font_color", Color.WHITE)


## What can be made before the game is shown.
func before() -> void: pass


## Call after the game's own picture is in, so that the buttons lie on top of it.
func open_hud() -> void:
	add_child(stage); stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(told); Style.pin(head, self, Control.PRESET_TOP_WIDE); resized.connect(_fit); top.resized.connect(_fit); _fit()


## Your walk about the yard (yard.gd): the stick, the way back to your place, and at a board, where a stick would lie on it, a button to get up.
var _walks: Node3D; var _back: Button; var _up: Button; var _stick: Control; var _jump: Button
func walk_about(yard: Node3D, sits: bool) -> void:
	_walks = yard; _stick = Joystick.new(); Style.pin(_stick, self, Control.PRESET_BOTTOM_LEFT, 24); yard.stick = _stick; _stick.pivot_offset = Vector2(0, _stick.size.y); _stick.scale = Vector2.ONE * 0.75
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 10); row.mouse_filter = Control.MOUSE_FILTER_IGNORE; Style.pin(row, self, Control.PRESET_BOTTOM_RIGHT, 20)
	_jump = Style.button("Nhảy", func(): pass); _jump.button_down.connect(func(): yard.jump()); _back = Style.button("Ngồi vào bàn" if sits else "Về chỗ", yard.home, true); for b in [_jump, _back]: b.custom_minimum_size = Vector2(96, 64); row.add_child(b)
	if sits: _up = Style.button("Dạo quanh sân", func(): yard.up = true); top.add_child(_up); top.move_child(_up, note.get_index())
	var show := func() -> void:
		_stick.visible = (yard.about or yard.loose and not sits) and not (_result and size.y > size.x) # the result lies there
		for b in [_back, _jump]: b.visible = yard.about and not _result
		if sits: _up.visible = yard.loose and not yard.about
		if yard.low and yard.started: yard.low.visible = not yard.about and not yard.g.over
		_stick.modulate.a = 1.0 if yard.about else 0.55 # somebody may stand behind it until you set off
		if not _stick.visible: _stick.let_go()
	yard.strolling.connect(show); show.call()


## What to do, in one line: walking about it is another one.
func tip(usual: String) -> String:
	if _walks == null or not _walks.loose: return usual
	return Keys.words(HowTo.ABOUT.on if _walks.about else HowTo.ABOUT.off if _up == null else usual if usual != "" else HowTo.ABOUT.seat)


## What the rules did by themselves, or somebody else did: said in words for a moment, or a turn seems to vanish.
var _said := 0
func say(text: String, seconds := 3.5) -> void: # INF: until something else is said
	note.text = text; note.visible = true; _said += 1; var now := _said; _fit(); if seconds == INF: return
	await get_tree().create_timer(seconds).timeout
	if now == _said: note.visible = false


## A few words by the place you pressed, or where something just happened: never silence. "": away with them. board() -> Rect2: where you
## play, and so where they must not lie: under it, else over it (on longer lines where it is low there), else in the corner of the window on that side.
var _told_for := 0.0; var _told_at := Vector2.ZERO; var _board := Callable()
func tell(text: String, at := Vector2.ZERO, board := Callable()) -> void:
	told.visible = text != ""; if text == "": return
	told.tell(text); _told_for = 1.0 + text.length() * 0.045; _told_at = at; _board = board; _place(); told.pivot_offset = told.size / 2.0
	create_tween().tween_property(told, "scale", Vector2.ONE, 0.15).from(Vector2.ONE * 0.85)


func _place() -> void:
	var top_y := stage.offset_top; var y := _told_at.y - told.size.y - 14.0; var corner := false
	if _board.is_valid():
		var b: Rect2 = _board.call(); told.tell(told.words); y = b.end.y + 10.0
		if y + told.size.y + 8.0 > size.y:
			if b.position.y - told.size.y - 8.0 < top_y: told.tell(told.words, Bubble.WIDE * 2.0)
			y = b.position.y - told.size.y - 8.0; corner = y < top_y
			if corner: told.tell(told.words); y = top_y
	var x := (0.0 if _told_at.x < size.x / 2.0 else size.x) if corner else _told_at.x - told.size.x / 2.0
	told.position = Vector2(clampf(x, 12.0, maxf(12.0, size.x - told.size.x - 12.0)), clampf(y, top_y, maxf(top_y, size.y - told.size.y - 12.0))).round()


func _physics_process(dt: float) -> void:
	_still += 1; if _still == 6: _kept = maxf(_kept, _need); stage.offset_top = _kept
	if told.visible: _told_for -= dt; told.visible = _told_for > 0.0; _place() # the board moves when the window or the words at the top change


## Room once needed for the words stays theirs until the window changes: a longer line must not move the board under your finger.
## Kept once it has stood for a tenth of a second: while a line is being laid out it can be as tall as the window for a frame.
var _need := 0.0; var _kept := 0.0; var _still := 0; var _window := Vector2.ZERO
func _fit() -> void:
	var room := size.x - 24
	for c in head.get_children(): if c != top: room -= c.get_combined_minimum_size().x + 4
	for c in [hint, note]: Fit.wrap(c, room)
	Fit.wrap(status, room - 58) # beside the way out
	if _result: _result.custom_minimum_size.x = minf(_wide, size.x - 24)
	var need := head.position.y + top.size.y + 6
	if _window != size: _window = size; _kept = 0.0; _still = 0
	if _need != need: _need = need; _still = 0
	if _kept == 0.0: stage.offset_top = need
	var beside := _result != null and size.x > size.y; stage.offset_right = -_result.size.x - 20 if beside else 0.0
	stage.offset_bottom = -_result.size.y - (116 if thumb() else 20) if _result and not beside else 0.0


## s: how the match stands (winner, and what verdict.gd reads). players: [{name, team, bot, points}], unit: what a player's points are, "": they say nothing.
## won: you get the reward. The winners stand first, whatever each one's own points are.
func over(s: Dictionary, won: bool, players: Array, unit := "điểm") -> void:
	finished.emit(won); hint.visible = false; ended()
	await get_tree().create_timer(LOOK).timeout
	if not is_inside_tree(): return # left before it came up
	var low := size.y < 520; var many := players.size() > 4; var small := 15 if low else 18; var W := int(s.winner) # a phone on its side: smaller words, and a side beside the other where they are many
	_result = PanelContainer.new(); _result.name = "result"; _wide = 420.0 if many else 340.0
	var box := VBoxContainer.new(); box.add_theme_constant_override("separation", 4 if low else 8); _result.add_child(box)
	var words := [["Hòa rồi!" if W == 0 else ("Đội bạn thắng!" if won else "Đội %s thắng" % Modes.TEAM_NAMES[W]), 22 if low else 28], [Verdict.of(s), small - 1]]
	if won: words.insert(1, ["Bạn được thưởng 5 xu!", small])
	for w in words: var l := Style.label(w[0], w[1]); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; box.add_child(l)
	var sides := HBoxContainer.new(); sides.add_theme_constant_override("separation", 18); box.add_child(sides); var list: VBoxContainer
	for team in [2, 1] if W == 2 else [1, 2]:
		if list == null or many: list = VBoxContainer.new(); list.size_flags_horizontal = Control.SIZE_EXPAND_FILL; list.add_theme_constant_override("separation", 2 if low else 6); sides.add_child(list)
		var mates := players.filter(func(p): return int(p.team) == team); mates.sort_custom(func(a, b): return a.points > b.points)
		for p in mates:
			var row := HBoxContainer.new(); var name := Style.label("%s%s" % [p.name, " (máy)" if p.bot else ""], small, false); name.add_theme_color_override("font_color", Modes.TEAM_COLORS[team]); name.clip_text = true
			var pts := Style.label("%d %s" % [p.points, unit] if unit else "", small, false); pts.size_flags_horizontal = Control.SIZE_SHRINK_END; row.add_child(name); row.add_child(pts); list.add_child(row)
	var row := HBoxContainer.new(); row.alignment = BoxContainer.ALIGNMENT_CENTER; row.add_theme_constant_override("separation", 10); box.add_child(row)
	if can_repeat(): row.add_child(Style.button("Chơi lại", again.emit, true))
	row.add_child(Style.button("Về làng", left.emit))
	var calm := Control.new(); _result.add_child(calm); get_tree().create_timer(CALM).timeout.connect(calm.queue_free)
	Style.pin(_result, self, func(): return Control.PRESET_CENTER_RIGHT if size.x > size.y else Control.PRESET_CENTER_BOTTOM, func(): return 108 if size.y > size.x and thumb() else 12); _result.resized.connect(_fit); _fit()
	if _walks: _walks.strolling.emit()


func can_repeat() -> bool: return true ## not in an online room
func thumb() -> bool: return false ## it is played with one big button, low in the middle: the result comes up above where that was
func ended() -> void: pass ## it is over: put away what you played with
