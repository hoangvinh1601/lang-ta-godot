extends Node3D
## Paper in flat colours thrown up and falling when somebody has won: 90 pieces, three throws at most at a time, all moved by
## the graphics card (the web build's createBursts in src/render/drift3d.js).
const N := 90
const LASTS := 3.2
var _throws: Array = []; var _turn := 0


func _init(colours: Array) -> void:
	for k in 3:
		var q := QuadMesh.new(); q.size = Vector2(0.2, 0.13); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = q; mm.instance_count = N
		for i in N:
			var a := i * 2.39996; var r := sqrt((i + 0.5) / N) * 2.6; mm.set_instance_transform(i, Transform3D.IDENTITY); mm.set_instance_color(i, Color.hex((int(colours[(i + k) % colours.size()]) << 8) | 255))
			mm.set_instance_custom_data(i, Color(cos(a) * r, 5.2 + ((i * 7) % 10) * 0.32, sin(a) * r, fmod(i * 0.618, 1.0)))
		var m := ShaderMaterial.new(); m.shader = load("res://assets/shaders/burst.gdshader"); m.set_shader_parameter("full", preload("res://scripts/render/clay.gd").full())
		var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.material_override = m; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; o.custom_aabb = AABB(Vector3(-6, -3, -6), Vector3(12, 12, 12)); o.visible = false; add_child(o); _throws.append({"o": o, "age": LASTS})


func throw(at: Vector3) -> void:
	var b: Dictionary = _throws[_turn % 3]; _turn += 1; b.o.position = at; b.age = 0.0; b.o.visible = true


func tick(dt: float) -> void:
	for b in _throws: if b.o.visible: b.age += dt; b.o.visible = b.age < LASTS; b.o.material_override.set_shader_parameter("age", b.age)
