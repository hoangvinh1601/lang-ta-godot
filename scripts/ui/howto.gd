extends RefCounted
## What each game tells the player: its button, a one-line hint (the 3D boards and Kéo co speak for themselves), and the "Cách chơi" card shown before a real-time game.

const Style := preload("res://scripts/render/style.gd")
const Keys := preload("res://scripts/render/keys.gd")
const Popup_ := preload("res://scripts/ui/popup.gd")
const Modes := preload("res://scripts/core/modes.gd")
const BUTTON := {"keo-co": "Kéo!", "nem-con": "Ném!", "nhay-day": "Nhảy!"}
const HINT := {
	"caro": "Xếp 5 quân thẳng hàng là thắng. Chạm ô trống để đặt",
	"o-an-quan": "Chạm một ô của bạn, rồi chọn Rải trái hoặc Rải phải",
	"co-ganh": "Chạm quân của bạn, rồi chạm điểm vàng để đi",
	"keo-co": "",
	"nem-con": "Bấm Ném! khi kim nằm trong vùng xanh",
	"nhay-day": "Bấm Nhảy! ngay trước khi dây quét sát đất",
}
## Walking about the yard while the game goes on without you, and once you do.
const ABOUT := {"off": "Rảnh tay thì đi một vòng quanh sân: kéo cần (W A S D)", "seat": "Chờ bạn cờ đi thì đứng dậy dạo quanh sân một vòng cũng được", "on": "Ghé bà con cổ vũ đi! Phím cách: nhảy, Enter: về chỗ"}
const STEPS := {
	"keo-co": ["Chấm tròn chạy trên thanh. Bấm Kéo! (phím cách) khi chấm nằm trong ô xanh: mỗi nhịp một lần.", "Kéo dải đỏ qua vạch 3 m về phía đội bạn là thắng. Hết 45 giây thì đội đang lợi hơn thắng.", "Giữa trận có mini game: hai đội nghỉ kéo, bạn làm xong thì đội được thêm sức, chưa xong cũng không sao."],
	"nem-con": ["Mỗi người ném 3 lần, lần lượt từng đội. Tới lượt ai thì tên hiện ở trên.", "Khi tới lượt bạn, kim chạy qua lại trên thanh sức. Bấm Ném! (phím cách) khi kim nằm trong vùng xanh.", "Quả còn bay lọt vòng đỏ trên ngọn tre là trúng. Đội trúng nhiều hơn thắng."],
	"nhay-day": ["Hai người quay một sợi dây dài, cả hai đội cùng nhảy.", "Bấm Nhảy! (phím cách) khi dây sắp quét sát đất: nút sáng lên là lúc nhảy."],
}


## Kéo co and Nhảy dây say more by what the match is made of (games/tug.gd, action.gd).
static func steps(game: String, first: bool, level: int) -> Array:
	if game == "nhay-day": return STEPS[game] + ["Dây quay nhanh dần. %s; đội còn người nhảy lâu hơn thắng." % ("Bạn có 3 mạng, vấp ba lần là ra ngoài" if level == 1 else "Vấp dây là ra ngoài")]
	if game != "keo-co": return STEPS[game]
	return STEPS[game] + (["Bấm trúng hai nhịp thì trận mới bắt đầu, cứ thử thoải mái."] if first else ["Kéo thì mệt. Hết hơi là trượt chân: giữ Ghì (Shift) để lấy hơi."] if level > 1 else [])


## more: a second button, [words, what it does], or [].
static func card(parent: Control, game: String, on_start: Callable, first := false, level := 1, more := []) -> PanelContainer:
	var p := Popup_.new(760.0 if parent.get_viewport_rect().size.y < 520 else 460.0); parent.add_child(p); p.box.add_child(Style.label("Cách chơi " + Modes.GAMES[game].name, 26))
	var says := steps(game, first, level); for i in says.size(): p.box.add_child(Keys.tell(Style.label(""), "%d. %s" % [i + 1, says[i]]))
	if more: p.foot.add_child(Style.button(more[0], more[1]))
	p.foot.add_child(Style.button("Bắt đầu", func(): p.queue_free(); on_start.call(), true))
	return p
