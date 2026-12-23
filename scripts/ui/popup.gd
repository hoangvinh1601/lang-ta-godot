extends PanelContainer
## A panel in the middle of the window, as wide as asked and as tall as what is in it, but never larger than the window: what is
## in `box` scrolls then, and the buttons in `foot` stay in sight.

const Scroll := preload("res://scripts/ui/scroll.gd")

var box: VBoxContainer
var foot := HFlowContainer.new()
var _scroll := Scroll.new()
var _wide: float


func _init(wide := 460.0) -> void:
	_wide = wide; box = _scroll.box; var all := VBoxContainer.new(); all.add_theme_constant_override("separation", 10); add_child(all)
	all.add_child(_scroll); all.add_child(foot); foot.alignment = FlowContainer.ALIGNMENT_CENTER; foot.add_theme_constant_override("h_separation", 10)


func _ready() -> void: box.minimum_size_changed.connect(_fit); foot.minimum_size_changed.connect(_fit); _fit()


func _enter_tree() -> void: get_viewport().size_changed.connect(_fit); if is_node_ready(): _fit()
func _exit_tree() -> void: get_viewport().size_changed.disconnect(_fit)


func _fit() -> void:
	var view := get_viewport_rect().size; var edge := get_theme_stylebox("panel").get_minimum_size()
	_scroll.custom_minimum_size = Vector2(minf(_wide, view.x - 16) - edge.x, minf(box.get_combined_minimum_size().y, view.y - 16 - edge.y - foot.get_combined_minimum_size().y - 10))
	_middle.call_deferred()


func _middle() -> void: if is_inside_tree(): reset_size(); position = ((get_viewport_rect().size - size) / 2).round()


## Empties it, for other content.
func clear() -> void:
	for c in box.get_children() + foot.get_children(): c.queue_free(); c.get_parent().remove_child(c)
	_scroll.scroll_vertical = 0
