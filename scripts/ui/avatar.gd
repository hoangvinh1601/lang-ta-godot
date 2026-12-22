extends RefCounted
## Character creator options, the same as the web build (src/game/avatar.js). Saved in user://avatar.json.

const OPTIONS := {
	"body": [["nam", "Dáng nam"], ["nu", "Dáng nữ"]],
	"variant": [[0, "Quần nâu"], [1, "Quần đen"], [2, "Quần chàm"], [3, "Quần trắng"], [4, "Quần xám"], [5, "Quần be"]],
	"height": [["vua", "Cao vừa"], ["thap", "Thấp"], ["cao", "Cao"]],
	"build": [["vua", "Người vừa"], ["gay", "Gầy"], ["tron", "Tròn trịa"]],
	"face": [["tron", "Tròn"], ["trai-xoan", "Trái xoan"], ["vuong", "Vuông"]],
	"eyes": [["tron", "Mắt tròn"], ["cuoi", "Mắt cười"], ["dai", "Mắt dài"], ["mi", "Mắt mi cong"]],
	"brows": [["cong", "Mày cong"], ["thang", "Mày thẳng"], ["rau", "Mày rậm"]],
	"mouth": [["cuoi", "Cười"], ["chum", "Chúm chím"], ["ha", "Há miệng"], ["mim", "Mím môi"]],
	"hairStyle": [["ngan", "Tóc ngắn"], ["bui", "Búi tóc"], ["bim", "Hai bím"], ["dai", "Tóc dài"], ["dinh", "Đầu đinh"]],
	"outfit": [["ba-ba", "Áo bà ba"], ["ao-dai", "Áo dài"], ["tu-than", "Áo tứ thân"], ["hoc-tro", "Học trò"], ["ba-lo", "Áo ba lỗ"]],
	"hat": [["la", "Nón lá"], ["quai-thao", "Nón quai thao"], ["khan", "Khăn rằn"], ["coi", "Nón cối"], ["none", "Không đội"]],
	"blush": [[true, "Má hồng"], [false, "Không má hồng"]],
}
const COLORS := {
	"skin": [0xffe3cc, 0xffd2a8, 0xf0b98a, 0xc98d5e, 0x9a6a44],
	"hair": [0x1d1612, 0x3b2a1e, 0x6b4423, 0x8a3b2a, 0xb07a3a, 0xe0c070, 0xdddddd],
	"shirt": [0xeb4b3d, 0x2f80ed, 0x3fae4f, 0xffd54a, 0xff8fb1, 0x8e5aa8, 0xf2f2f2, 0x2b2b3a],
	"lips": [0x8a2f2f, 0xd9364a, 0xff6b8a, 0xc2185b],
}
const COLOR_LABEL := {"skin": "Màu da", "hair": "Màu tóc", "lips": "Màu môi", "shirt": "Màu áo"}
const TABS := [["Dáng người", ["body", "height", "build"], ["skin"]], ["Khuôn mặt", ["face", "eyes", "brows", "mouth"], []],
	["Tóc", ["hairStyle"], ["hair"]], ["Trang điểm", ["blush"], ["lips"]], ["Trang phục", ["outfit", "variant", "hat"], ["shirt"]]]
const DEFAULT := {"name": "Bạn", "body": "nam", "variant": 0, "height": "vua", "build": "vua", "face": "tron", "eyes": "tron", "brows": "cong",
	"mouth": "cuoi", "hairStyle": "ngan", "outfit": "ba-ba", "hat": "la", "blush": true, "skin": 0xffd2a8, "hair": 0x3b2a1e, "shirt": 0xeb4b3d, "lips": 0x8a2f2f}
const PATH := "user://avatar.json"


## Keep only known values so a broken or old save never breaks the game (JSON numbers come back as floats).
static func normalize(a) -> Dictionary:
	var out := DEFAULT.duplicate()
	if not a is Dictionary: return out
	for k in OPTIONS:
		for o in OPTIONS[k]:
			if a.has(k) and typeof(a[k]) in [TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_BOOL] and str(a[k]) == str(o[0]) and (typeof(a[k]) == TYPE_BOOL) == (typeof(o[0]) == TYPE_BOOL): out[k] = o[0]
	for k in COLORS:
		if a.has(k) and typeof(a[k]) in [TYPE_INT, TYPE_FLOAT] and int(a[k]) >= 0 and int(a[k]) <= 0xffffff: out[k] = int(a[k])
	if a.get("name") is String and a.name.strip_edges() != "": out.name = a.name.strip_edges().left(16)
	return out


static func load_saved() -> Dictionary:
	var f := FileAccess.open(PATH, FileAccess.READ)
	return normalize(JSON.parse_string(f.get_as_text()) if f else null)


static func save(a: Dictionary) -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(normalize(a)))
