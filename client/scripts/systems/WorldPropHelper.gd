class_name WorldPropHelper
extends RefCounted

## Utilitas modular untuk Fase 10 (Tiket Q-001):
## Membungkus sprite lingkungan & NPC ke dalam StaticBody2D dengan CollisionShape2D
## di bagian dasar (kaki/batang) agar Y-Sort akurat dan tidak ada objek bisa ditembus.


static func spawn_solid_prop(
	parent: Node,
	tex_path: String,
	ground_pos: Vector2,
	scale_val: float,
	collider_size: Vector2,
	sprite_offset: Vector2 = Vector2.ZERO,
	collider_offset: Vector2 = Vector2.ZERO,
	hframes: int = 1,
	frame: int = 0
) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.position = ground_pos
	body.collision_layer = 1
	body.collision_mask = 1

	var spr := Sprite2D.new()
	spr.name = "Sprite2D"
	var tex: Texture2D = load(tex_path)
	if tex != null:
		spr.texture = tex
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.scale = Vector2(scale_val, scale_val)
	spr.position = sprite_offset
	if hframes > 1:
		spr.hframes = hframes
		spr.frame = frame
	body.add_child(spr)

	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = collider_size
	col.shape = shape
	col.position = collider_offset
	body.add_child(col)

	parent.add_child(body)
	return body


static func spawn_solid_npc(
	parent: Node,
	npc_name: String,
	tex_path: String,
	feet_pos: Vector2,
	scale_val: float = 0.13
) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = "NPC_" + npc_name.replace(" ", "_")
	body.position = feet_pos
	body.collision_layer = 1
	body.collision_mask = 1

	var shadow := Polygon2D.new()
	shadow.color = Color(0.0, 0.0, 0.0, 0.28)
	var pts := PackedVector2Array()
	for i in range(10):
		var a := float(i) * TAU / 10.0
		pts.append(Vector2(cos(a) * 8.0, sin(a) * 3.0))
	shadow.polygon = pts
	shadow.position = Vector2(0, 1)
	shadow.z_index = -1
	body.add_child(shadow)

	var spr := Sprite2D.new()
	spr.name = "Sprite2D"
	var tex: Texture2D = load(tex_path)
	if tex != null:
		spr.texture = tex
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.scale = Vector2(scale_val, scale_val)
	spr.position = Vector2(0, -10)
	body.add_child(spr)

	var map_vis := preload("res://scripts/systems/MapVisualHelper.gd")
	map_vis.attach_idle_bob(spr, 0.75, 0.025, 2.6)

	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(14, 10)
	col.shape = shape
	col.position = Vector2(0, -2)
	body.add_child(col)

	var lbl := Label.new()
	lbl.name = "NameLabel"
	lbl.text = npc_name
	lbl.position = Vector2(-32, -32)
	lbl.size = Vector2(64, 12)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 7)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.97, 0.85))
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.09))
	lbl.add_theme_constant_override("outline_size", 2)
	body.add_child(lbl)

	parent.add_child(body)
	return body


static func add_map_boundaries(
	parent: Node,
	bounds: Rect2,
	wall_thickness: float = 16.0
) -> StaticBody2D:
	var walls := StaticBody2D.new()
	walls.name = "MapBoundaries"
	walls.collision_layer = 1
	walls.collision_mask = 1

	var defs := [
		# Atas
		{
			"pos": Vector2(bounds.position.x + bounds.size.x * 0.5, bounds.position.y - wall_thickness * 0.5),
			"size": Vector2(bounds.size.x + wall_thickness * 2.0, wall_thickness),
		},
		# Bawah
		{
			"pos": Vector2(bounds.position.x + bounds.size.x * 0.5, bounds.end.y + wall_thickness * 0.5),
			"size": Vector2(bounds.size.x + wall_thickness * 2.0, wall_thickness),
		},
		# Kiri
		{
			"pos": Vector2(bounds.position.x - wall_thickness * 0.5, bounds.position.y + bounds.size.y * 0.5),
			"size": Vector2(wall_thickness, bounds.size.y + wall_thickness * 2.0),
		},
		# Kanan
		{
			"pos": Vector2(bounds.end.x + wall_thickness * 0.5, bounds.position.y + bounds.size.y * 0.5),
			"size": Vector2(wall_thickness, bounds.size.y + wall_thickness * 2.0),
		},
	]

	for d in defs:
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = d["size"]
		col.shape = shape
		col.position = d["pos"]
		walls.add_child(col)

	parent.add_child(walls)
	return walls


static func add_blocking_zone(
	parent: Node,
	rect: Rect2,
	zone_name: String = "BlockingZone"
) -> StaticBody2D:
	var zone := StaticBody2D.new()
	zone.name = zone_name
	zone.collision_layer = 1
	zone.collision_mask = 1

	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	col.shape = shape
	col.position = rect.position + rect.size * 0.5
	zone.add_child(col)

	parent.add_child(zone)
	return zone
