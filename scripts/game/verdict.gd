extends RefCounted
## How a match ended, in one sentence for the result card: who won is on the card already, this says why. The same words as the
## web build (src/game/verdict.js); tests/same_as_web.json holds both to it.

const Modes := preload("res://scripts/core/modes.gd")
const Tug := preload("res://scripts/games/tug.gd")
const N := Modes.TEAM_NAMES


static func of(s: Dictionary) -> String:
	var S = s.get("s"); var W := int(s.winner); var who: String = "đội " + N.get(W, "")
	match s.get("game", ""):
		"keo-co":
			var m := absf(S.rope)
			return (("Dải đỏ qua vạch %d m về phía %s." % [int(Tug.WIN), who]) if m >= Tug.WIN - 0.001 else "Hết giờ, dây lệch %s m về phía %s." % [("%.1f" % m).replace(".", ","), who] if W else "Hết giờ, dây còn ở giữa.") + " Mỗi nhịp trúng ô xanh 1 điểm%s." % (", mini game 3 điểm" if s.get("players", []).any(func(p): return p.get("last", "") != "") else "")
		"nem-con": return "Ném trúng vòng: %s." % _both(func(t): return S.throws.filter(func(x): return x.team == t and x.hit).size())
		"nhay-day":
			var left := func(t: int) -> int: return s.players.filter(func(p): return int(p.team) == t and not S.out.has(p.id)).size()
			return "Hết giờ, còn người nhảy: %s." % _both(left) if left.call(1) and left.call(2) else "Sau %d vòng chỉ còn %s chưa vướng dây." % [int(S.jumps), who] if W else "Hai đội vướng dây cùng một vòng."
		"o-an-quan": return "%s, tính cả sỏi còn trên hàng của mình." % _both(func(t): return S.score[t])
		"co-ganh":
			var n := func(t: int) -> int: return S.b.count(t)
			return "Hết nước đi, quân còn lại: %s." % _both(n) if n.call(1) and n.call(2) else "Mọi quân đã về tay %s." % who
	return "Năm quân thẳng một hàng." if W else "Bàn đã đầy, chưa ai có năm quân thẳng hàng."


static func _both(f: Callable) -> String: return "%s %d, %s %d" % [N[1], f.call(1), N[2], f.call(2)]
