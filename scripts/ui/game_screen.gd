extends Control
## What every game on the screen has: the way out, a line about whose turn it is, a line about what to do, and when it is
## over who won, everybody's points, the reward, once more or back to the village.

const Style := preload("res://scripts/render/style.gd")
const Fit := preload("res://scripts/ui/fit.gd")
const Modes := preload("res://scripts/core/modes.gd")
const Keys := preload("res://scripts/render/keys.gd")
const Joystick := preload("res://scripts/ui/joystick.gd")
const HowTo := preload("res://scripts/ui/howto.gd")
const LOOK := 1.4 # seconds to see how it ended before the result comes up

signal left ## back to the village
signal finished(won: bool)
signal again ## the same game once more

var outdoors := false ## played out in the village, which stays in the picture round it
var stage := Control.new() ## where a flat board goes; it makes room for the result
var head := HBoxContainer.new() ## the row at the top: the lines, and what a game puts in the corner
var top := HFlowContainer.new()
var status := Style.chip()
var hint := Style.chip("", 16)
var _result: PanelContainer


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE; for c in [stage, head, top]: c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.size_flags_horizontal = Control.SIZE_EXPAND_FILL; top.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; head.add_child(top)
	top.add_theme_constant_override("h_separation", 10); top.add_theme_constant_override("v_separation", 8)
	var out := Style.button("‹", left.emit); out.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; top.add_child(out); top.add_child(status); top.add_child(hint)


## What can be made before the game is shown.
func before() -> void: pass


## Call after the game's own picture is in, so that the buttons lie on top of it.
func open_hud() -> void:
	add_child(stage); stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Style.pin(head, self, Control.PRESET_TOP_WIDE); resized.connect(_fit); top.resized.connect(_fit); _fit()


## Your walk about the yard (yard.gd): the stick, the way back to your place, and at a board, where a stick would lie on it, a button to get up.
var _walks: Node3D; var _back: Button; var _up: Button; var _stick: Control; var _jump: Button
func walk_about(yard: Node3D, sits: bool) -> void:
	_walks = yard; _stick = Joystick.new(); Style.pin(_stick, self, Control.PRESET_BOTTOM_LEFT, 24); yard.stick = _stick; _stick.pivot_offset = Vector2(0, _stick.size.y); _stick.scale = Vector2.ONE * 0.75
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 10); row.mouse_filter = Control.MOUSE_FILTER_IGNORE; Style.pin(row, self, Control.PRESET_BOTTOM_RIGHT, 20)
	_jump = Style.button("Nhảy", func(): pass); _jump.button_down.connect(func(): yard.jump()); _back = Style.button("Ngồi vào bàn" if sits else "Về chỗ", yard.home, true); for b in [_jump, _back]: b.custom_minimum_size = Vector2(96, 64); row.add_child(b)
	if sits: _up = Style.button("Dạo quanh sân", func(): yard.up = true); _up.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; head.add_child(_up)
	var show := func() -> void:
		_stick.visible = (yard.about or yard.loose and not sits) and not (_result and size.y > size.x) # the result lies there
		for b in [_back, _jump]: b.visible = yard.about and not _result
		if sits: _up.visible = yard.loose and not yard.about
		if yard.low and yard.started: yard.low.visible = not yard.about and not _result
		_stick.modulate.a = 1.0 if yard.about else 0.55 # somebody may stand behind it until you set off
		if not _stick.visible: _stick.let_go()
	yard.strolling.connect(show); show.call()
	_fit() # the button in the corner takes its room


## What to do, in one line: walking about it is another one.
func tip(usual: String) -> String:
	if _walks == null or not _walks.loose: return usual
	return Keys.words(HowTo.ABOUT.on if _walks.about else HowTo.ABOUT.off if _up == null else usual if usual != "" else HowTo.ABOUT.seat)


func _fit() -> void:
	var room := size.x - 24
	for c in head.get_children(): if c != top: room -= c.get_combined_minimum_size().x + 4
	Fit.wrap(hint, room); Fit.wrap(status, room - 58) # beside the way out
	stage.offset_top = head.position.y + top.size.y + 6
	var beside := _result != null and size.x > size.y; stage.offset_right = -_result.size.x - 20 if beside else 0.0
	stage.offset_bottom = -_result.size.y - 20 if _result and not beside else 0.0


## players: [{name, team, bot, points}], note: what a player's points are. won: you get the reward.
func over(winner: int, won: bool, players: Array, unit := "điểm") -> void:
	finished.emit(won)
	await get_tree().create_timer(LOOK).timeout
	if not is_inside_tree(): return # left before it came up
	_result = PanelContainer.new(); _result.name = "result"; _result.custom_minimum_size.x = minf(340.0, size.x - 24)
	var box := VBoxContainer.new(); box.add_theme_constant_override("separation", 8); _result.add_child(box)
	box.add_child(Style.label("Hòa rồi!" if winner == 0 else ("Đội bạn thắng!" if won else "Đội %s thắng" % Modes.TEAM_NAMES[winner]), 28))
	if won: box.add_child(Style.label("Bạn được thưởng 5 xu!"))
	var list := players.duplicate(); list.sort_custom(func(a, b): return a.points > b.points)
	for p in list:
		var row := HBoxContainer.new(); var name := Style.label("%s%s" % [p.name, " (máy)" if p.bot else ""], 18, false); name.add_theme_color_override("font_color", Modes.TEAM_COLORS[int(p.team)]); name.clip_text = true
		var pts := Style.label("%d %s" % [p.points, unit], 18, false); pts.size_flags_horizontal = Control.SIZE_SHRINK_END; row.add_child(name); row.add_child(pts); box.add_child(row)
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 10); box.add_child(row)
	if can_repeat(): row.add_child(Style.button("Chơi lại", again.emit, true))
	row.add_child(Style.button("Về làng", left.emit))
	Style.pin(_result, self, Control.PRESET_CENTER_RIGHT if size.x > size.y else Control.PRESET_CENTER_BOTTOM); _result.resized.connect(_fit); ended(); _fit()
	if _walks: _walks.strolling.emit()


func can_repeat() -> bool: return true ## not in an online room
func ended() -> void: pass ## the result is up: put away what covers it
