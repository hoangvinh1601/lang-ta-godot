extends RefCounted
## What each game tells the player: its button, a one-line hint, and the "Cách chơi" card shown before a real-time game.

const Style := preload("res://scripts/ui/style.gd")
const Modes := preload("res://scripts/core/modes.gd")
const BUTTON := {"keo-co": "Kéo!", "nem-con": "Ném!", "nhay-day": "Nhảy!"}
const HINT := {
	"o-an-quan": "Chạm một ô của bạn rồi chọn rải sang trái hay phải. Ăn ô trống kế tiếp, quan to được 10 điểm.",
	"co-ganh": "Chạm quân xanh của bạn rồi chạm điểm sáng bên cạnh. Đứng giữa hai quân đỏ thì gánh được cả hai; vây kín thì ăn cả nhóm.",
	"keo-co": "Bấm Kéo (phím cách) đúng lúc vòng tròn khép lại: \"Dô!\". Mệt thì giữ Ghì (Shift) để lấy hơi.",
	"nem-con": "Bấm Ném khi thanh sức ở vạch vàng để còn bay lọt vòng. Mỗi người ném 3 lần.",
	"nhay-day": "Bấm Nhảy (hoặc phím cách) đúng lúc dây quét qua chân. Trượt là bị loại.",
}
const STEPS := {
	"keo-co": ["Bấm Kéo! (phím cách) đúng lúc vòng tròn khép lại \"Dô!\": đúng nhịp là kéo mạnh nhất.", "Bấm loạn thì mất hơi. Hết hơi là trượt chân: giữ Ghì (Shift) để lấy hơi.", "Thỉnh thoảng cả hai đội dừng kéo, mỗi người làm một mini game. Làm xong thì đội được thêm sức.", "Kéo dải đỏ qua vạch 3 m về phía đội mình là thắng."],
	"nem-con": ["Mỗi người ném 3 lần, lần lượt từng đội. Tên người đang ném hiện to ở trên.", "Khi tới lượt bạn, kim chạy qua lại trên thanh sức. Bấm Ném! (phím cách) khi kim nằm trong vùng vàng.", "Quả còn bay lọt vòng đỏ trên ngọn tre là trúng. Đội trúng nhiều hơn thắng."],
	"nhay-day": ["Hai người quay một sợi dây dài, cả hai đội cùng nhảy.", "Bấm Nhảy! (phím cách) khi dây sắp quét sát đất.", "Dây quay nhanh dần. Vấp dây là ra ngoài; đội còn người nhảy lâu hơn thắng."],
}


static func card(parent: Control, game: String, on_start: Callable) -> PanelContainer:
	var p := PanelContainer.new(); p.custom_minimum_size = Vector2(460, 0)
	var box := VBoxContainer.new(); box.add_theme_constant_override("separation", 10); p.add_child(box)
	var t := Label.new(); t.text = "Cách chơi " + Modes.GAMES[game].name; t.add_theme_font_size_override("font_size", 26); box.add_child(t)
	var i := 1
	for line in STEPS[game]:
		var l := Label.new(); l.text = "%d. %s" % [i, line]; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = 430; box.add_child(l); i += 1
	box.add_child(Style.button("Bắt đầu (phím cách)", func(): p.queue_free(); on_start.call(), true))
	parent.add_child(p)
	var vs := parent.get_viewport_rect().size; p.position = Vector2(vs.x / 2 - 240, maxf(40.0, vs.y / 2 - 220))
	return p
