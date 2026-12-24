extends Control
## On-screen joystick for phones. value: Vector2 in [-1, 1], y down.

var value := Vector2.ZERO
var _finger := -1


func _init() -> void:
	custom_minimum_size = Vector2(130, 130)
	size = custom_minimum_size


## Which way you want to go: your thumb, or the keys (y down).
func way() -> Vector2:
	if visible and value.length() > 0.1: return value
	var k := func(a: Key, b: Key) -> float: return 1.0 if Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b) else 0.0
	return Vector2(k.call(KEY_D, KEY_RIGHT) - k.call(KEY_A, KEY_LEFT), k.call(KEY_S, KEY_DOWN) - k.call(KEY_W, KEY_UP)).limit_length(1.0)


## No finger on it any more (the screen it was on has gone).
func let_go() -> void: _finger = -1; _move_to(size / 2)


func _draw() -> void:
	var c := size / 2
	draw_circle(c, c.x, Color(1, 1, 1, 0.5))
	draw_arc(c, c.x, 0, TAU, 32, Color("#3b2a1e"), 3)
	draw_circle(c + value * c.x * 0.6, 22, Color("#ffd54a"))
	draw_arc(c + value * c.x * 0.6, 22, 0, TAU, 24, Color("#3b2a1e"), 3)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		_finger = e.index if e.pressed else -1
		_move_to(e.position if e.pressed else size / 2)
	elif e is InputEventScreenDrag and e.index == _finger:
		_move_to(e.position)
	accept_event()


func _move_to(p: Vector2) -> void:
	var c := size / 2
	value = ((p - c) / c.x).limit_length(1.0)
	queue_redraw()
