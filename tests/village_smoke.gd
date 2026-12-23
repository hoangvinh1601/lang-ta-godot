extends SceneTree
## Headless: build the village with its HUD, walk to a garden plot and a pebble pile, use them.
func _init():
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://life.json")) # a fresh life: no work cooldown left from an earlier run
	var v = load("res://scripts/village/village_view.gd").new()
	var P = load("res://scripts/ui/prefs.gd").new(); root.add_child(P)
	v.prefs = P
	root.add_child(v)
	var ui = load("res://scripts/ui/village_ui.gd").new(); ui.view = v; ui.prefs = P; root.add_child(ui); var bar := HBoxContainer.new(); root.add_child(bar); ui.fill(bar); bar.add_child(ui.next)
	for i in 30:
		await process_frame
	print("village ok: colliders ", v.data.COLLIDERS.size(), " npcs ", v.folk.npcs.size(), " anim ", v.anim != null, " player at ", v.pos)
	for i in 3: v._use_things(8.0) # a long first frame (the web build after loading) must not blow the swing and bell up
	for s in v.places.swings + v.places.bells:
		assert(is_finite(s.a) and absf(s.a) < 4.0, "swing or bell angle blew up")
	print("long frame ok: swings ", v.places.swings.size(), " bells ", v.places.bells.size())
	var xu0: int = ui.life.xu
	for id in ["plot-0", "pile-0"]:
		var sp = v.data.SPOTS.filter(func(s): return s.id == id)[0]
		v.pos = Vector3(sp.x + 0.5, 0, sp.z); await process_frame; await process_frame
		var label: String = ui.act.text
		ui.do_act()
		if not v.act.is_empty(): v.act.t = v.act.seconds; await process_frame; await process_frame # the hands are done with it
		print(id, ": ", label, " -> bag ", ui.life.bag)
	ui.life.xu = 100
	for id in ["paper", "rent", "buffalo", "buffalo", "plough"]:
		var sp = v.data.SPOTS.filter(func(s): return s.id == id)[0]
		v.pos = Vector3(sp.x + 0.5, 0, sp.z); await process_frame; await process_frame
		var label: String = ui.act.text
		ui.do_act()
		for i in 5: await process_frame
		print(id, ": ", label, " -> xu ", ui.life.xu, " route ", ui.life.get("route"), " home ", ui.life.get("home") != null, " riding ", v.riding)
	assert(ui.life.route and ui.life.home and not v.riding and v.act.kind == "plough", "a job at its place did not start")
	v.act.t = v.act.seconds; await process_frame; await process_frame
	print("after work xu ", ui.life.xu)
	var n = v.folk.npcs[1]
	v.pos = n.body.position + Vector3(1, 0, 0); await process_frame; await process_frame
	print("near npc: ", ui.talk_btn.text)
	quit()
