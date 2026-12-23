extends RefCounted
## Game modes shared by every mini-game. Outer menu: 3 styles. Inside a game: PK cá nhân or theo team.

const STYLES := {
	"classic": {"name": "Đơn truyền thống", "arena": false, "hint": "Bàn cờ giấy, một chọi một với máy"},
	"duel": {"name": "Đơn đối kháng", "arena": true, "hint": "Ra sân, tự đi tìm đồ vật làm quân"},
	"team": {"name": "Team đối kháng", "arena": true, "hint": "Đấu đội 2, 3 hay 4 người"},
}
const PK := {"solo": "Cá nhân: ai ghi nấy hưởng", "team": "Theo team: cả đội cùng hưởng"}
const TEAM_NAMES := {1: "Xanh", 2: "Đỏ"}
const TEAM_COLORS := {1: Color("#2f80ed"), 2: Color("#eb4b3d")}
## Pieces are village items; both teams share the set, colour tells them apart.
const ITEMS := [
	{"id": "non-la", "name": "Nón lá"},
	{"id": "gao-dua", "name": "Gáo dừa"},
	{"id": "trai-buoi", "name": "Trái bưởi"},
	{"id": "con-dieu", "name": "Con diều"},
	{"id": "am-tra", "name": "Ấm trà"},
	{"id": "doi-guoc", "name": "Đôi guốc"},
]
## The games, in menu order. kind: match (Caro, with the styles above), board (turn by turn), action (real time).
const GAMES := {
	"caro": {"name": "Caro", "kind": "match"},
	"o-an-quan": {"name": "Ô ăn quan", "kind": "board"},
	"co-ganh": {"name": "Cờ gánh", "kind": "board"},
	"nhay-day": {"name": "Nhảy dây", "kind": "action"},
	"keo-co": {"name": "Kéo co", "kind": "action"},
	"nem-con": {"name": "Ném còn", "kind": "action"},
}


static func make_config(opts: Dictionary = {}) -> Dictionary:
	var style: String = opts.get("style", "classic")
	var pk: String = opts.get("pk", "solo")
	assert(STYLES.has(style), "Unknown style: %s" % style)
	assert(PK.has(pk), "Unknown pk: %s" % pk)
	var arena: bool = STYLES[style].arena
	return {
		"style": style,
		"pk": pk,
		"teamSize": clampi(int(opts.get("teamSize", 2)), 2, 4) if style == "team" else 1,
		"level": 2 if int(opts.get("level", 1)) == 2 else 1,
		"boardSize": clampi(int(opts.get("boardSize", 15)), 9, 19),
		"turnSeconds": float(opts.get("turnSeconds", 25)) if arena else 0.0,
	}


static func item_name(id: String) -> String:
	for it in ITEMS:
		if it.id == id:
			return it.name
	return ""
