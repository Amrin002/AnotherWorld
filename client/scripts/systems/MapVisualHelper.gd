class_name MapVisualHelper
extends RefCounted

## Utilitas visual peta Fase 10 (Tiket Q-005):
## - TileMapLayer nyata memakai aset Mystic Woods (grass.png & plains.png)
## - Dekorasi mikro lantai (decor_8x8.png)
## - Animasi idle/bernapas ringan pada NPC, monster, dan Boss
## - Animasi air danau (water1..6.png)

const GRASS_TEX: Texture2D = preload("res://assets/sprites/mystic_woods/tilesets/grass.png")
const PLAINS_TEX: Texture2D = preload("res://assets/sprites/mystic_woods/tilesets/plains.png")
const DECOR_8_TEX: Texture2D = preload("res://assets/sprites/mystic_woods/tilesets/decor_8x8.png")


static func build_tilemap_ground(
	parent: Node,
	map_width: int,
	map_height: int,
	base_mode: String = "grass",
	path_rects: Array = [],
	base_tint: Color = Color.WHITE,
	z_val: int = -10
) -> TileMapLayer:
	var layer := TileMapLayer.new()
	layer.name = "GroundTileMapLayer"
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.z_index = z_val
	layer.modulate = base_tint

	var ts := TileSet.new()
	ts.tile_size = Vector2i(16, 16)

	# Source 0: grass.png (16x16 seamless)
	var grass_src := TileSetAtlasSource.new()
	grass_src.texture = GRASS_TEX
	grass_src.texture_region_size = Vector2i(16, 16)
	grass_src.create_tile(Vector2i(0, 0))
	ts.add_source(grass_src, 0)

	# Source 1: plains.png (96x192, grid 16x16) -> jalan tanah & tanah berbatu
	var plains_src := TileSetAtlasSource.new()
	plains_src.texture = PLAINS_TEX
	plains_src.texture_region_size = Vector2i(16, 16)
	var used_tiles: Array[Vector2i] = [
		Vector2i(2, 1),  # Jalan tanah hangat (desa)
		Vector2i(4, 0),  # Tanah tepi/hutan
		Vector2i(5, 1),  # Variasi tanah
		Vector2i(1, 9),  # Batu gelap (Ironpeak)
		Vector2i(2, 9),  # Variasi batu gelap
		Vector2i(3, 10), # Variasi batu gelap 2
	]
	for coord in used_tiles:
		plains_src.create_tile(coord)
	ts.add_source(plains_src, 1)

	layer.tile_set = ts

	var cols := int(ceil(float(map_width) / 16.0))
	var rows := int(ceil(float(map_height) / 16.0))

	for ty in range(rows):
		for tx in range(cols):
			var cell := Vector2i(tx, ty)
			if base_mode == "rock":
				var rock_pick := (tx * 7 + ty * 13) % 3
				var atlas_coord := Vector2i(1, 9) if rock_pick == 0 else (Vector2i(2, 9) if rock_pick == 1 else Vector2i(3, 10))
				layer.set_cell(cell, 1, atlas_coord)
			else:
				layer.set_cell(cell, 0, Vector2i(0, 0))

	# Timpa jalur jalan tanah berdasarkan Rect2 piksel
	for r in path_rects:
		if r is Rect2:
			var x0 := maxi(0, int(floor(r.position.x / 16.0)))
			var y0 := maxi(0, int(floor(r.position.y / 16.0)))
			var x1 := mini(cols - 1, int(ceil(r.end.x / 16.0)) - 1)
			var y1 := mini(rows - 1, int(ceil(r.end.y / 16.0)) - 1)
			for ty in range(y0, y1 + 1):
				for tx in range(x0, x1 + 1):
					var is_edge := (tx == x0 or tx == x1 or ty == y0 or ty == y1)
					var path_tile := Vector2i(4, 0) if is_edge and ((tx + ty) % 2 == 0) else Vector2i(2, 1)
					layer.set_cell(Vector2i(tx, ty), 1, path_tile)

	parent.add_child(layer)
	return layer


static func scatter_ground_decor(
	parent: Node,
	spots: Array,
	z_val: int = -6,
	tint: Color = Color.WHITE
) -> void:
	for s in spots:
		var spr := Sprite2D.new()
		spr.texture = DECOR_8_TEX
		spr.hframes = 4
		spr.vframes = 4
		spr.frame = int(s.get("frame", 0)) % 16
		spr.position = s.get("pos", Vector2.ZERO)
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.modulate = tint
		spr.z_index = z_val
		parent.add_child(spr)


static func attach_idle_bob(
	target_sprite: Sprite2D,
	bob_px: float = 0.9,
	breath_scale: float = 0.025,
	speed: float = 2.8
) -> void:
	if target_sprite == null:
		return
	var existing := target_sprite.get_node_or_null("IdleBobController")
	if existing != null:
		existing.queue_free()
	var ctrl := _IdleBobNode.new()
	ctrl.name = "IdleBobController"
	ctrl.target = target_sprite
	ctrl.bob_px = bob_px
	ctrl.breath_scale = breath_scale
	ctrl.speed = speed
	target_sprite.add_child(ctrl)


static func update_idle_bob_scale(target_sprite: Sprite2D, new_scale: Vector2) -> void:
	if target_sprite == null:
		return
	target_sprite.scale = new_scale
	var ctrl := target_sprite.get_node_or_null("IdleBobController")
	if ctrl != null and ctrl.has_method("set_base_scale"):
		ctrl.set_base_scale(new_scale)


static func build_animated_water(parent: Node, rect: Rect2, z_val: int = -5) -> TextureRect:
	var water_rect := TextureRect.new()
	water_rect.name = "AnimatedLakeWater"
	water_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	water_rect.stretch_mode = TextureRect.STRETCH_TILE
	water_rect.position = rect.position
	water_rect.size = rect.size
	water_rect.z_index = z_val
	parent.add_child(water_rect)

	var anim := _WaterAnimNode.new()
	anim.target = water_rect
	water_rect.add_child(anim)
	return water_rect


static func spawn_world_floating_text(
	parent: Node,
	world_pos: Vector2,
	text: String,
	tint: Color = Color(1.0, 0.95, 0.65)
) -> void:
	if parent == null:
		return
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 7)
	lbl.add_theme_color_override("font_color", tint)
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.09))
	lbl.add_theme_constant_override("outline_size", 2)
	lbl.position = world_pos + Vector2(-44, -18)
	lbl.size = Vector2(88, 14)
	lbl.z_index = 60
	parent.add_child(lbl)

	var tw := lbl.create_tween()
	tw.tween_property(lbl, "position:y", lbl.position.y - 16.0, 0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.72).set_delay(0.28)
	tw.tween_callback(lbl.queue_free)


static func spawn_pixel_burst(
	parent: Node,
	world_pos: Vector2,
	tint: Color = Color(1.0, 0.9, 0.4),
	count: int = 6
) -> void:
	if parent == null:
		return
	for i in range(count):
		var dot := ColorRect.new()
		dot.size = Vector2(2, 2)
		dot.color = tint
		dot.position = world_pos - Vector2(1, 1)
		dot.z_index = 55
		parent.add_child(dot)

		var angle := (float(i) / float(maxi(1, count))) * TAU + randf_range(-0.35, 0.35)
		var dist := randf_range(8.0, 16.0)
		var target := dot.position + Vector2(cos(angle) * dist, sin(angle) * dist - 5.0)
		var tw := dot.create_tween()
		tw.tween_property(dot, "position", target, 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(dot, "modulate:a", 0.0, 0.36)
		tw.tween_callback(dot.queue_free)


class _IdleBobNode extends Node:
	var target: Sprite2D
	var bob_px: float = 0.9
	var breath_scale: float = 0.025
	var speed: float = 2.8
	var _base_pos: Vector2 = Vector2.ZERO
	var _base_scale: Vector2 = Vector2.ONE
	var _t: float = 0.0

	func _ready() -> void:
		if target != null:
			_base_pos = target.position
			_base_scale = target.scale
		_t = randf() * TAU

	func set_base_scale(new_scale: Vector2) -> void:
		_base_scale = new_scale

	func _process(delta: float) -> void:
		if target == null or not is_instance_valid(target):
			return
		_t += delta * speed
		var wave := sin(_t)
		target.position.y = _base_pos.y + wave * bob_px
		target.scale = Vector2(_base_scale.x, _base_scale.y * (1.0 + wave * breath_scale))


class _WaterAnimNode extends Node:
	var target: TextureRect
	var _frames: Array[Texture2D] = []
	var _idx: int = 0
	var _timer: float = 0.0

	func _ready() -> void:
		# B-004: Hasilkan 6 frame air danau pixel-art 32x32 mulus & bebas watermark
		_frames = _build_clean_water_frames()
		if target != null and not _frames.is_empty():
			target.texture = _frames[0]

	func _build_clean_water_frames() -> Array[Texture2D]:
		var result: Array[Texture2D] = []
		var size := 32
		var base_col := Color(0.16, 0.48, 0.72, 1.0)
		var deep_col := Color(0.13, 0.42, 0.66, 1.0)
		var mid_col := Color(0.21, 0.56, 0.80, 1.0)
		var crest_col := Color(0.36, 0.71, 0.90, 1.0)
		var glint_col := Color(0.72, 0.91, 0.98, 1.0)

		for frame_idx in range(6):
			var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
			var shift_x := (frame_idx * 5) % size
			var shift_y := (frame_idx * 2) % size

			for y in range(size):
				for x in range(size):
					var sx := (x + shift_x) % size
					var sy := (y + shift_y) % size
					var wave := sin(float(sx) * TAU / 16.0 + float(y) * 0.42)
					var col := base_col
					if wave < -0.45:
						col = deep_col
					elif wave > 0.52:
						col = mid_col

					# Garis riak horizontal pixel-art yang bergeser lembut tiap frame
					var ripple_row := (y + frame_idx) % 8
					if ripple_row == 2 and ((sx >= 3 and sx <= 8) or (sx >= 19 and sx <= 25)):
						col = crest_col
					elif ripple_row == 6 and ((sx >= 10 and sx <= 15) or (sx >= 26 and sx <= 30)):
						col = crest_col

					# Kilau cahaya matahari kecil di atas permukaan air
					if (sy == 4 and sx == 6) or (sy == 18 and sx == 22) or (sy == 27 and sx == 12):
						col = glint_col

					img.set_pixel(x, y, col)

			result.append(ImageTexture.create_from_image(img))
		return result

	func _process(delta: float) -> void:
		if target == null or _frames.size() <= 1:
			return
		_timer += delta
		if _timer >= 0.24:
			_timer = 0.0
			_idx = (_idx + 1) % _frames.size()
			target.texture = _frames[_idx]
