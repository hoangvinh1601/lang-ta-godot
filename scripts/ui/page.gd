extends Control
## A menu page: a bar with the way back and the title, and under it a cream panel that is never wider than the window and
## scrolls when it is taller. What the page holds goes into `box`.

const Style := preload("res://scripts/render/style.gd")
const Scroll := preload("res://scripts/ui/scroll.gd")

var box: VBoxContainer
var _panel := PanelContainer.new()
var _scroll := Scroll.new()
var _wide: float


func _init(title: String, back: Callable, back_text := "‹ Về", wide := 560.0) -> void:
	_wide = wide; var backdrop := Style.background(); add_child(backdrop); backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bar := HBoxContainer.new(); bar.add_theme_constant_override("separation", 10)
	if back.is_valid(): bar.add_child(Style.button(back_text, back))
	bar.add_child(Style.chip(title, 24)); _scroll.box.add_child(bar)
	box = VBoxContainer.new(); box.add_theme_constant_override("separation", 12); _panel.add_child(box); _scroll.box.add_child(_panel)
	add_child(_scroll)
	resized.connect(_fit)


func _ready() -> void: _fit()


func _fit() -> void:
	var w := minf(_wide, size.x - 24); _scroll.position = Vector2((size.x - w) / 2 - 8, 12); _scroll.size = Vector2(w + 16, size.y - 24) # 8 for the shadows and the scroll bar
