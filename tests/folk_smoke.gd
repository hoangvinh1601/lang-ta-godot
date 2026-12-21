extends SceneTree
## Headless: the computer plays both sides of Ô ăn quan and Cờ gánh on the real board screen.
const FolkBoard := preload("res://scripts/render/folk_board.gd")
var fb
var t := 0.0
func _init():
	for g in ["o-an-quan", "co-ganh"]:
		fb = FolkBoard.new(); fb.game = g; fb.size = Vector2(1200, 700)
		root.add_child(fb)
		if fb.s.is_empty(): fb._ready()
		fb.turn = 2 # let the computer play both sides
		var n := 0
		while not fb.over and n < 20000:
			fb._process(0.3); n += 1
			if fb.turn == 1 and fb._replay.is_empty() and fb._shown.is_empty():
				var Rules = fb.Oaq if g == "o-an-quan" else fb.Ganh
				var m = Rules.ai_move(fb.s, 1, 1)
				if m.is_empty(): break
				fb._human(m)
		print(g, " over ", fb.over, " steps ", n)
	quit()
