extends RefCounted
## What each game tells the player: its button, a one-line hint (HINT_3D: on the board played by hand), and the "Cách chơi" card shown before a real-time game.

const Style := preload("res://scripts/render/style.gd")
const Keys := preload("res://scripts/render/keys.gd")
const Popup_ := preload("res://scripts/ui/popup.gd")
const Modes := preload("res://scripts/core/modes.gd")
const BUTTON := {"keo-co": "Kéo!", "nem-con": "Ném!", "nhay-day": "Nhảy!"}
const HINT := {
	"caro": "Chạm ô trống để đặt quân",
	"o-an-quan": "Chạm một ô của bạn, rồi chọn Rải trái hoặc Rải phải",
	"co-ganh": "Chạm quân của bạn, rồi chạm điểm vàng để đi",
	"keo-co": "Bấm Kéo! đúng lúc vòng tròn khép lại. Mệt thì giữ Ghì để lấy hơi",
	"nem-con": "Bấm Ném! khi kim nằm trong vùng xanh",
	"nhay-day": "Bấm Nhảy! ngay trước khi dây quét sát đất",
}
const HINT_3D := {
	"o-an-quan": "Nhấn ô của bạn để bốc sỏi, đưa tay sang trái hoặc phải, rồi rải theo ô sáng",
	"co-ganh": "Nhấn giữ quân của bạn, kéo tới điểm trống cạnh đó rồi thả tay",
}
## Walking about the yard while the game goes on without you, and once you do.
const ABOUT := {"off": "Rảnh tay thì đi một vòng quanh sân: kéo cần (W A S D)", "seat": "Chờ bạn cờ đi thì đứng dậy dạo quanh sân một vòng cũng được", "on": "Ghé bà con cổ vũ đi! Phím cách: nhảy, Enter: về chỗ"}
const STEPS := {
	"keo-co": ["Bấm Kéo! (phím cách) đúng lúc vòng tròn khép lại \"Dô!\": đúng nhịp là kéo mạnh nhất.", "Bấm loạn thì mất hơi. Hết hơi là trượt chân: giữ Ghì (Shift) để lấy hơi.", "Thỉnh thoảng cả hai đội dừng kéo, mỗi người làm một mini game. Làm xong thì đội được thêm sức.", "Kéo dải đỏ qua vạch 3 m về phía đội mình là thắng."],
	"nem-con": ["Mỗi người ném 3 lần, lần lượt từng đội. Tới lượt ai thì tên hiện ở trên.", "Khi tới lượt bạn, kim chạy qua lại trên thanh sức. Bấm Ném! (phím cách) khi kim nằm trong vùng xanh.", "Quả còn bay lọt vòng đỏ trên ngọn tre là trúng. Đội trúng nhiều hơn thắng."],
	"nhay-day": ["Hai người quay một sợi dây dài, cả hai đội cùng nhảy.", "Bấm Nhảy! (phím cách) khi dây sắp quét sát đất: nút sáng lên là lúc nhảy.", "Dây quay nhanh dần. Vấp dây là ra ngoài; đội còn người nhảy lâu hơn thắng."],
}


static func card(parent: Control, game: String, on_start: Callable) -> PanelContainer:
	var p := Popup_.new(760.0 if parent.get_viewport_rect().size.y < 520 else 460.0); parent.add_child(p); p.box.add_child(Style.label("Cách chơi " + Modes.GAMES[game].name, 26))
	for i in STEPS[game].size(): p.box.add_child(Keys.tell(Style.label(""), "%d. %s" % [i + 1, STEPS[game][i]]))
	p.foot.add_child(Style.button("Bắt đầu", func(): p.queue_free(); on_start.call(), true))
	return p
