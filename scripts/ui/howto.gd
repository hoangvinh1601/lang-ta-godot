extends RefCounted
## "Cách chơi" card shown before each real-time game (same text as the web build); Bắt đầu starts the clock.

const Style := preload("res://scripts/ui/style.gd")
const STEPS := {
	"keo-co": ["Kéo co", ["Bấm Kéo! (phím cách) đúng lúc vòng tròn khép lại \"Dô!\": đúng nhịp là kéo mạnh nhất.", "Bấm loạn thì mất hơi. Hết hơi là trượt chân: giữ Ghì (Shift) để lấy hơi.", "Thỉnh thoảng cả hai đội dừng kéo, mỗi người làm một mini game. Làm xong thì đội được thêm sức.", "Kéo dải đỏ qua vạch 3 m về phía đội mình là thắng."]],
	"nem-con": ["Ném còn", ["Mỗi người ném 3 lần, lần lượt từng đội. Tên người đang ném hiện to ở trên.", "Khi tới lượt bạn, kim chạy qua lại trên thanh sức. Bấm Ném! (phím cách) khi kim nằm trong vùng vàng.", "Quả còn bay lọt vòng đỏ trên ngọn tre là trúng. Đội trúng nhiều hơn thắng."]],
	"nhay-day": ["Nhảy dây", ["Hai người quay một sợi dây dài, cả hai đội cùng nhảy.", "Bấm Nhảy! (phím cách) khi dây sắp quét sát đất.", "Dây quay nhanh dần. Vấp dây là ra ngoài; đội còn người nhảy lâu hơn thắng."]],
}


static func card(parent: Control, game: String, on_start: Callable) -> PanelContainer:
	var p := PanelContainer.new(); p.custom_minimum_size = Vector2(460, 0)
	var box := VBoxContainer.new(); box.add_theme_constant_override("separation", 10); p.add_child(box)
	var t := Label.new(); t.text = "Cách chơi " + STEPS[game][0]; t.add_theme_font_size_override("font_size", 26); box.add_child(t)
	var i := 1
	for line in STEPS[game][1]:
		var l := Label.new(); l.text = "%d. %s" % [i, line]; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = 430; box.add_child(l); i += 1
	box.add_child(Style.button("Bắt đầu (phím cách)", func(): p.queue_free(); on_start.call(), true))
	parent.add_child(p)
	var vs := parent.get_viewport_rect().size; p.position = Vector2(vs.x / 2 - 240, maxf(40.0, vs.y / 2 - 220))
	return p
