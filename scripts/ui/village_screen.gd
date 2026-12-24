extends Control
## The village on the screen: the walk (village_view.gd), its buttons and lines, and the title the first time. It is made
## once and kept: a menu or a game takes it out of the picture (nothing of it is drawn or moves then) and it comes back as
## it was left. Whatever changed on this device meanwhile (xu won, a new look, everything wiped) is read again on the way back.

const Style := preload("res://scripts/render/style.gd")
const Keys := preload("res://scripts/render/keys.gd")
const Fit := preload("res://scripts/ui/fit.gd")
const Popup_ := preload("res://scripts/ui/popup.gd")
const Joystick := preload("res://scripts/ui/joystick.gd")
const VillageView := preload("res://scripts/village/village_view.gd")
const VillageUI := preload("res://scripts/ui/village_ui.gd")
const Minimap := preload("res://scripts/village/minimap.gd")

signal menu
signal creator
signal settings
signal entered ## the title is gone, you are in the village

var view := VillageView.new()
var hud := VillageUI.new()
var stick := Joystick.new()
var intro: Control ## the title, until you go in
var prefs: Node
var _bar := HFlowContainer.new()
var _more: Popup_
var _side: Array[Button] = [] # what goes behind "Thêm" when the window is narrow
var _fold: Button
var _keys: Label
var _map := Minimap.new()
var _enter: Button; var _quick: Button


func _init(p: Node) -> void:
	prefs = p; view.process_mode = Node.PROCESS_MODE_PAUSABLE; mouse_filter = Control.MOUSE_FILTER_IGNORE; view.prefs = prefs; hud.view = view; hud.prefs = prefs; view.stick = stick; theme = Style.theme()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(view)
	var top := VBoxContainer.new(); top.mouse_filter = Control.MOUSE_FILTER_IGNORE; top.add_theme_constant_override("separation", 8); Style.pin(top, self, Control.PRESET_TOP_WIDE)
	_bar.add_theme_constant_override("h_separation", 8); _bar.add_theme_constant_override("v_separation", 8); _bar.mouse_filter = Control.MOUSE_FILTER_IGNORE; top.add_child(_bar)
	_bar.add_child(Style.button("Trò chơi", menu.emit)); hud.fill(_bar)
	var music := Style.button(prefs.track_label(), func(): pass); music.pressed.connect(func(): music.text = prefs.next_track())
	_side = [Style.button("Nhân vật", creator.emit), Style.button("Góc nhìn", view.toggle_view), music, Style.button("Cài đặt", settings.emit)]
	_fold = Style.button("Thêm", func(): _more.visible = not _more.visible); _bar.add_child(_fold)
	for b in _side: _bar.add_child(b)
	var under := HBoxContainer.new(); under.mouse_filter = Control.MOUSE_FILTER_IGNORE; top.add_child(under)
	var lines := VBoxContainer.new(); lines.mouse_filter = Control.MOUSE_FILTER_IGNORE; lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL; under.add_child(lines)
	hud.next.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; lines.add_child(hud.next); _keys = Style.chip("Đi: WASD hoặc phím mũi tên. Chạy: Shift. Nhảy: phím cách. Xoay: kéo chuột. Góc nhìn: V", 17); _keys.add_to_group("only keys"); _keys.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; lines.add_child(_keys)
	_map.view = view; under.add_child(_map)
	hud.name = "hud"; _map.name = "minimap"; view.on_window = [_map, _bar, hud.next, _keys, hud.buttons, stick]
	Style.pin(stick, self, Control.PRESET_BOTTOM_LEFT, 24); add_child(hud)
	_more = Popup_.new(260); _more.visible = false; add_child(_more); _more.foot.add_child(Style.button("Đóng", func(): _more.visible = false, true))
	view.first_steps.connect(func(): _keys.create_tween().tween_property(_keys, "modulate:a", 0.0, 0.6)) # you can walk: out of the way
	for b: BaseButton in _bar.find_children("*", "BaseButton", true, false) + hud.buttons.find_children("*", "BaseButton", true, false): b.focus_mode = Control.FOCUS_NONE # out here the keys walk and jump: a button once clicked must not answer to them
	_title(); resized.connect(_fit); music.minimum_size_changed.connect(_fit); hud.xu.minimum_size_changed.connect(_fit); _fit()


## Everything in one row where it fits; else four buttons go behind "Thêm" and the rest may take two rows.
func _fit() -> void:
	var need := 0.0
	for c in _bar.get_children() + (_side if _side[0].get_parent() != _bar else []): if c != _fold: need += c.get_combined_minimum_size().x + 8
	var fold := need > size.x - 24; _fold.visible = fold
	for b in _side: var to: Control = _more.box if fold else _bar; if b.get_parent() != to: b.get_parent().remove_child(b); to.add_child(b)
	if not fold: _more.visible = false
	Fit.wrap(hud.next, size.x - 24 - _map.get_combined_minimum_size().x - 4)
	_keys.visible = _keys.visible and Keys.shown and minf(size.x, size.y) > 600 # no room for it on a phone


# --- the title -------------------------------------------------------------------------------------
func _title() -> void:
	intro = VBoxContainer.new(); intro.add_theme_constant_override("separation", 14)
	var name := Label.new(); name.text = "Làng Ta"; name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; name.add_theme_font_override("font", Style.font(900)); name.add_theme_font_size_override("font_size", 84)
	name.add_theme_color_override("font_color", Color.WHITE); name.add_theme_color_override("font_outline_color", Style.INK); name.add_theme_constant_override("outline_size", 18); intro.add_child(name)
	var tag := Style.chip("Về làng chơi trò dân gian, một mình hay cùng bạn bè", 18); tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; tag.custom_minimum_size.x = 340; intro.add_child(tag)
	_enter = Style.button("Đang dựng làng…", enter, true); _enter.add_theme_font_size_override("font_size", 28); _quick = Style.button("Chơi ngay", func(): enter(); menu.emit())
	for b in [_enter, _quick]: b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; b.disabled = true; intro.add_child(b)
	Style.pin(intro, self, Control.PRESET_CENTER); _playing(false)


## Buttons, stick and your own steps are for whoever has gone in.
func _playing(on: bool) -> void:
	for c in get_children(): if c is Control and c != intro and c != _more: c.visible = on
	view.awake = on


func enter() -> void:
	if intro == null or _enter.disabled: return
	intro.queue_free(); intro = null; _playing(true); _fit(); entered.emit()


func _process(_dt: float) -> void:
	if intro and _enter.disabled and view.open: # all in and warm
		_enter.disabled = false; _quick.disabled = false; _enter.text = "Vào làng"
		if OS.has_feature("web"): JavaScriptBridge.eval("window.langtaOpen = true") # you can go in: tests play from here


func _unhandled_key_input(e: InputEvent) -> void:
	if intro and e.pressed and e.keycode in [KEY_ENTER, KEY_KP_ENTER]: enter(); get_viewport().set_input_as_handled()


# --- away and back -----------------------------------------------------------------------------------
## HERE: you are in it. LENT: a game is played out in it, so it stays in the picture without its buttons and without you.
## AWAY: a menu or an indoor game is on. The buttons wait unseen; taking them out and in again would lay out every word anew.
enum {HERE, LENT, AWAY}
var where := HERE
func turn(to: int) -> void:
	if to == where: return
	if where == HERE: view.stop_act()
	if to == AWAY: remove_child(view)
	elif where == AWAY: add_child(view); move_child(view, 0)
	where = to; visible = to == HERE; process_mode = PROCESS_MODE_INHERIT if to == HERE else PROCESS_MODE_DISABLED
	if to != AWAY: view.lend(to == LENT)
	if to == HERE: stick.let_go(); _more.visible = false; view.wear(); hud.refresh()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(view) and not view.get_parent(): view.free()
