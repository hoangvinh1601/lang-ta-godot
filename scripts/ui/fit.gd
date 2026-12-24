extends RefCounted
## How big things are drawn. One unit of the interface is one point of the device, so a button of 45 units is a fingertip
## on every phone; on a window with more room than 1280x720 points everything grows with it instead.

const ROOMY := Vector2(1280, 720)


## Screen pixels to a unit, for a window of so many pixels on a screen with so many pixels to a point.
static func scale(window: Vector2, device: float) -> float:
	return maxf(maxf(device, 1.0), minf(window.x / ROOMY.x, window.y / ROOMY.y))


static func apply(w: Window) -> void:
	var k := scale(Vector2(w.size), DisplayServer.screen_get_scale())
	if not is_equal_approx(w.content_scale_factor, k): w.content_scale_factor = k


## Narrow like a phone held upright: things stand under each other instead of side by side.
static func narrow(c: CanvasItem) -> bool: return c.get_viewport_rect().size.x < 640.0


## A line of words in room points: as long as it is, on several lines where that is too long, and always in a narrow window.
static func wrap(l: Label, room: float) -> void:
	var fold := narrow(l) or l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x + l.get_theme_stylebox("normal").get_minimum_size().x > room
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if fold else TextServer.AUTOWRAP_OFF; l.custom_minimum_size.x = room if fold else 0.0
