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
## team: can be played by teams of 2 to 4.
const GAMES := {
	"caro": {"name": "Caro", "kind": "match", "team": true},
	"o-an-quan": {"name": "Ô ăn quan", "kind": "board", "team": false},
	"co-ganh": {"name": "Cờ gánh", "kind": "board", "team": false},
	"nhay-day": {"name": "Nhảy dây", "kind": "action", "team": true},
	"keo-co": {"name": "Kéo co", "kind": "action", "team": true},
	"nem-con": {"name": "Ném còn", "kind": "action", "team": true},
}
const LEVELS := ["Dễ", "Khó"]
const TUG_LEVELS := ["Dễ", "Vừa", "Khó"]


## The ways to play a game: [style, name, hint]. Only Caro has the đối kháng yard.
static func ways(game: String) -> Array:
	if GAMES[game].kind == "match": return STYLES.keys().map(func(id): return [id, STYLES[id].name, STYLES[id].hint])
	var out := [["classic", "Đấu với máy", "Một chọi một, dễ hay khó"]]
	if GAMES[game].team: out.append(["team", "Đấu đội", "Đội 2, 3 hay 4 người, máy chơi chỗ trống"])
	return out


static func make_config(opts: Dictionary = {}) -> Dictionary:
	var style: String = opts.get("style", "classic")
	var pk: String = opts.get("pk", "solo")
	assert(STYLES.has(style), "Unknown style: %s" % style)
	assert(PK.has(pk), "Unknown pk: %s" % pk)
	var game: String = opts.get("game", "caro")
	assert(GAMES.has(game), "Unknown game: %s" % game)
	var arena: bool = STYLES[style].arena and GAMES[game].kind == "match"
	return {
		"game": game,
		"style": style,
		"pk": pk,
		"teamSize": clampi(int(opts.get("teamSize", 2)), 2, 4) if style == "team" else 1,
		"level": clampi(int(opts.get("level", 1)), 1, (TUG_LEVELS if game == "keo-co" else LEVELS).size()),
		"first": bool(opts.get("first", false)), # your first match of this game: only its main thing (kéo co)
		"boardSize": clampi(int(opts.get("boardSize", 15)), 9, 19),
		"turnSeconds": float(opts.get("turnSeconds", 25)) if arena else 0.0,
	}


static func item_name(id: String) -> String:
	for it in ITEMS:
		if it.id == id:
			return it.name
	return ""
