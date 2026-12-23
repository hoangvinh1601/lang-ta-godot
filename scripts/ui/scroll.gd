extends ScrollContainer
## A column that scrolls up and down when it is taller than its place, by wheel, bar or finger, also with the finger on a button.

var box := VBoxContainer.new()


func _init() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; box.add_theme_constant_override("separation", 10); add_child(box)


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN: # a button that keeps the finger to itself cannot be dragged past
		for b in box.find_children("*", "BaseButton", true, false): b.mouse_filter = Control.MOUSE_FILTER_PASS
