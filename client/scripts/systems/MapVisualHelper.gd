class_name MapVisualHelper
extends RefCounted

## Utilitas visual peta (Tiket Q-005 + B-004 + TileSet_V2):
## - TileMapLayer nyata memakai TileSet_V2 terpisah (4 variasi rumput, 47-tile autotile rumput-tanah & air-pantai)
## - Lantai batu Ironpeak memakai plains.png
## - Dekorasi mikro lantai (decor_8x8.png)
## - Animasi idle/bernapas ringan pada NPC, monster, dan Boss
## - Animasi air danau GPU shader 1 draw call di atas tekstur air TileSet_V2 (60+ FPS)

const GRASS_TEX: Texture2D = preload("res://assets/sprites/custom/tilesets/tiles/grass_variants/grass_00.png")
const GRASS_VARIANTS_TEX: Texture2D = preload("res://assets/sprites/custom/tilesets/grass_variants.png")
const GRASS_DIRT_AUTOTILE_TEX: Texture2D = preload("res://assets/sprites/custom/tilesets/grass_dirt_autotile.png")
const WATER_SHORE_AUTOTILE_TEX: Texture2D = preload("res://assets/sprites/custom/tilesets/water_shore_autotile.png")
const WATER_TILE_TEX: Texture2D = preload("res://assets/sprites/custom/tilesets/water_tile.png")
const PLAINS_TEX: Texture2D = preload("res://assets/sprites/mystic_woods/tilesets/plains.png")
const DECOR_8_TEX: Texture2D = preload("res://assets/sprites/mystic_woods/tilesets/decor_8x8.png")

## Peta 46 bitmask kanonik 8-tetangga (N=1, NE=2, E=4, SE=8, S=16, SW=32, W=64, NW=128)
## ke koordinat atlas (col, row) pada grass_dirt_autotile.png & water_shore_autotile.png (grid 8x6, tile 32x32).
const BLOB_MASK_TO_ATLAS: Dictionary = {
	1: Vector2i(4, 2),
	2: Vector2i(2, 0),
	4: Vector2i(0, 3),
	5: Vector2i(4, 4),
	8: Vector2i(4, 0),
	9: Vector2i(5, 2),
	10: Vector2i(6, 0),
	16: Vector2i(4, 3),
	17: Vector2i(1, 4),
	18: Vector2i(6, 3),
	20: Vector2i(6, 4),
	21: Vector2i(5, 5),
	32: Vector2i(0, 1),
	33: Vector2i(6, 2),
	34: Vector2i(2, 1),
	36: Vector2i(1, 3),
	37: Vector2i(5, 4),
	40: Vector2i(4, 1),
	41: Vector2i(7, 2),
	42: Vector2i(6, 1),
	64: Vector2i(0, 2),
	65: Vector2i(2, 4),
	66: Vector2i(1, 2),
	68: Vector2i(0, 4),
	69: Vector2i(2, 5),
	72: Vector2i(2, 2),
	73: Vector2i(3, 4),
	74: Vector2i(3, 2),
	80: Vector2i(0, 5),
	81: Vector2i(3, 5),
	82: Vector2i(1, 5),
	84: Vector2i(4, 5),
	85: Vector2i(6, 5),
	128: Vector2i(1, 0),
	130: Vector2i(3, 0),
	132: Vector2i(2, 3),
	136: Vector2i(5, 0),
	138: Vector2i(7, 0),
	144: Vector2i(5, 3),
	146: Vector2i(7, 3),
	148: Vector2i(7, 4),
	160: Vector2i(1, 1),
	162: Vector2i(3, 1),
	164: Vector2i(3, 3),
	168: Vector2i(5, 1),
	170: Vector2i(7, 1),
}

static var _cached_water_shader: Shader = null
static var _cached_lake_tile_shader: Shader = null


static func _compute_blob_mask(grid: Array, cols: int, rows: int, tx: int, ty: int, target_val: bool) -> int:
	var n := (ty > 0) and (bool(grid[ty - 1][tx]) == target_val)
	var e := (tx < cols - 1) and (bool(grid[ty][tx + 1]) == target_val)
	var s := (ty < rows - 1) and (bool(grid[ty + 1][tx]) == target_val)
	var w := (tx > 0) and (bool(grid[ty][tx - 1]) == target_val)
	var ne := (ty > 0 and tx < cols - 1) and (bool(grid[ty - 1][tx + 1]) == target_val)
	var se := (ty < rows - 1 and tx < cols - 1) and (bool(grid[ty + 1][tx + 1]) == target_val)
	var sw := (ty < rows - 1 and tx > 0) and (bool(grid[ty + 1][tx - 1]) == target_val)
	var nw := (ty > 0 and tx > 0) and (bool(grid[ty - 1][tx - 1]) == target_val)

	var mask := 0
	if n:
		mask |= 1
	if e:
		mask |= 4
	if s:
		mask |= 16
	if w:
		mask |= 64
	if ne and not n and not e:
		mask |= 2
	if se and not s and not e:
		mask |= 8
	if sw and not s and not w:
		mask |= 32
	if nw and not n and not w:
		mask |= 128
	return mask


static func _pick_grass_variant(tx: int, ty: int) -> Vector2i:
	var h := (tx * 37 + ty * 91 + (tx * ty) * 13) % 100
	if h < 0:
		h += 100
	if h < 58:
		return Vector2i(0, 0)
	if h < 74:
		return Vector2i(1, 0)
	if h < 88:
		return Vector2i(2, 0)
	return Vector2i(3, 0)


static func _register_blob_atlas_tiles(atlas: TileSetAtlasSource, include_solid_dirt: bool) -> void:
	for r in range(6):
		for c in range(8):
			if c == 0 and r == 0:
				continue
			if c == 7 and r == 5 and not include_solid_dirt:
				continue
			atlas.create_tile(Vector2i(c, r))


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

	var cols := int(ceil(float(map_width) / 16.0))
	var rows := int(ceil(float(map_height) / 16.0))

	if base_mode == "rock":
		var rock_ts := TileSet.new()
		rock_ts.tile_size = Vector2i(16, 16)
		var plains_src := TileSetAtlasSource.new()
		plains_src.texture = PLAINS_TEX
		plains_src.texture_region_size = Vector2i(16, 16)
		for coord in [
			Vector2i(2, 1),
			Vector2i(4, 0),
			Vector2i(1, 9),
			Vector2i(2, 9),
			Vector2i(3, 10),
		]:
			plains_src.create_tile(coord)
		rock_ts.add_source(plains_src, 1)
		layer.tile_set = rock_ts

		for ty in range(rows):
			for tx in range(cols):
				var rock_pick := (tx * 7 + ty * 13) % 3
				var atlas_coord := Vector2i(1, 9) if rock_pick == 0 else (Vector2i(2, 9) if rock_pick == 1 else Vector2i(3, 10))
				layer.set_cell(Vector2i(tx, ty), 1, atlas_coord)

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

	# Mode Rumput: TileSet_V2 (32x32 tile @ scale 0.5 -> 16x16 world px dengan autotile jalan tanah 47-tile)
	var ts := TileSet.new()
	ts.tile_size = Vector2i(32, 32)
	layer.scale = Vector2(0.5, 0.5)

	var grass_src := TileSetAtlasSource.new()
	grass_src.texture = GRASS_VARIANTS_TEX
	grass_src.texture_region_size = Vector2i(32, 32)
	for c in range(4):
		grass_src.create_tile(Vector2i(c, 0))
	ts.add_source(grass_src, 0)

	var autotile_src := TileSetAtlasSource.new()
	autotile_src.texture = GRASS_DIRT_AUTOTILE_TEX
	autotile_src.texture_region_size = Vector2i(32, 32)
	_register_blob_atlas_tiles(autotile_src, true)
	ts.add_source(autotile_src, 1)

	layer.tile_set = ts

	# Bangun grid jalan tanah (true = tanah, false = rumput)
	var is_dirt: Array = []
	for ty in range(rows):
		var row_arr: Array = []
		row_arr.resize(cols)
		row_arr.fill(false)
		is_dirt.append(row_arr)

	for r in path_rects:
		if r is Rect2:
			var x0 := maxi(0, int(floor(r.position.x / 16.0)))
			var y0 := maxi(0, int(floor(r.position.y / 16.0)))
			var x1 := mini(cols - 1, int(ceil(r.end.x / 16.0)) - 1)
			var y1 := mini(rows - 1, int(ceil(r.end.y / 16.0)) - 1)
			for ty in range(y0, y1 + 1):
				for tx in range(x0, x1 + 1):
					is_dirt[ty][tx] = true

	for ty in range(rows):
		for tx in range(cols):
			var cell := Vector2i(tx, ty)
			if bool(is_dirt[ty][tx]):
				layer.set_cell(cell, 1, Vector2i(7, 5))
			else:
				var mask := _compute_blob_mask(is_dirt, cols, rows, tx, ty, true)
				if mask != 0 and BLOB_MASK_TO_ATLAS.has(mask):
					layer.set_cell(cell, 1, BLOB_MASK_TO_ATLAS[mask])
				else:
					layer.set_cell(cell, 0, _pick_grass_variant(tx, ty))

	parent.add_child(layer)
	return layer


static func build_tilemap_lake(
	parent: Node,
	map_width: int,
	map_height: int,
	water_rows: int = 11,
	cove_margin_cols: int = 2,
	z_val: int = -6
) -> TileMapLayer:
	## Membangun danau + garis pantai rumput organik + padang rumput dalam 1 TileMapLayer (1 draw call GPU)
	## memakai water_tile.png, water_shore_autotile.png, & grass_variants.png dari TileSet_V2.
	var layer := TileMapLayer.new()
	layer.name = "LakeTileMapLayer"
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.scale = Vector2(0.5, 0.5)
	layer.z_index = z_val

	var ts := TileSet.new()
	ts.tile_size = Vector2i(32, 32)

	# Source 0: 4 variasi rumput murni
	var grass_src := TileSetAtlasSource.new()
	grass_src.texture = GRASS_VARIANTS_TEX
	grass_src.texture_region_size = Vector2i(32, 32)
	for c in range(4):
		grass_src.create_tile(Vector2i(c, 0))
	ts.add_source(grass_src, 0)

	# Source 1: 46 tile autotile tepi air-rumput
	var shore_src := TileSetAtlasSource.new()
	shore_src.texture = WATER_SHORE_AUTOTILE_TEX
	shore_src.texture_region_size = Vector2i(32, 32)
	_register_blob_atlas_tiles(shore_src, false)
	ts.add_source(shore_src, 1)

	# Source 2: tile air murni
	var water_src := TileSetAtlasSource.new()
	water_src.texture = WATER_TILE_TEX
	water_src.texture_region_size = Vector2i(32, 32)
	water_src.create_tile(Vector2i(0, 0))
	ts.add_source(water_src, 2)

	layer.tile_set = ts

	var cols := int(ceil(float(map_width) / 16.0))
	var rows := int(ceil(float(map_height) / 16.0))

	# Grid daratan (true = rumput/daratan, false = air danau)
	var is_land: Array = []
	for ty in range(rows):
		var row_arr: Array = []
		row_arr.resize(cols)
		for tx in range(cols):
			var land := ty >= water_rows
			# Tambah lekukan tepi rumput alami di sisi kiri & kanan bawah danau
			if not land and cove_margin_cols > 0:
				if ty >= water_rows - 2 and (tx < cove_margin_cols or tx >= cols - cove_margin_cols):
					land = true
				elif ty >= water_rows - 1 and (tx == cove_margin_cols or tx == cols - cove_margin_cols - 1):
					land = true
			row_arr[tx] = land
		is_land.append(row_arr)

	for ty in range(rows):
		for tx in range(cols):
			var cell := Vector2i(tx, ty)
			if bool(is_land[ty][tx]):
				layer.set_cell(cell, 0, _pick_grass_variant(tx, ty))
			else:
				var mask := _compute_blob_mask(is_land, cols, rows, tx, ty, true)
				if mask != 0 and BLOB_MASK_TO_ATLAS.has(mask):
					layer.set_cell(cell, 1, BLOB_MASK_TO_ATLAS[mask])
				else:
					layer.set_cell(cell, 2, Vector2i(0, 0))

	# Shader GPU ringan 1 draw call: hanya animasikan piksel biru air, rumput & tepian tetap tajam & diam
	var mat := ShaderMaterial.new()
	mat.shader = _get_lake_tile_shader()
	layer.material = mat

	parent.add_child(layer)
	return layer


static func build_tilemap_water_mask(
	parent: Node,
	map_width: int,
	map_height: int,
	water_rects: Array,
	z_val: int = -7
) -> TileMapLayer:
	## Merender sungai/kolam organik dari kumpulan Rect2 (world px) di atas peta rumput
	## dengan tepian autotile 46-bitmask & shader riak air GPU (1 draw call).
	var layer := TileMapLayer.new()
	layer.name = "VillageRiverLayer"
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.scale = Vector2(0.5, 0.5)
	layer.z_index = z_val

	var ts := TileSet.new()
	ts.tile_size = Vector2i(32, 32)

	var shore_src := TileSetAtlasSource.new()
	shore_src.texture = WATER_SHORE_AUTOTILE_TEX
	shore_src.texture_region_size = Vector2i(32, 32)
	_register_blob_atlas_tiles(shore_src, false)
	ts.add_source(shore_src, 1)

	var water_src := TileSetAtlasSource.new()
	water_src.texture = WATER_TILE_TEX
	water_src.texture_region_size = Vector2i(32, 32)
	water_src.create_tile(Vector2i(0, 0))
	ts.add_source(water_src, 2)

	layer.tile_set = ts

	var cols := int(ceil(float(map_width) / 16.0))
	var rows := int(ceil(float(map_height) / 16.0))

	var is_land: Array = []
	for ty in range(rows):
		var row_arr: Array = []
		row_arr.resize(cols)
		row_arr.fill(true)
		is_land.append(row_arr)

	for r in water_rects:
		if r is Rect2:
			var x0 := maxi(0, int(floor(r.position.x / 16.0)))
			var y0 := maxi(0, int(floor(r.position.y / 16.0)))
			var x1 := mini(cols - 1, int(ceil(r.end.x / 16.0)) - 1)
			var y1 := mini(rows - 1, int(ceil(r.end.y / 16.0)) - 1)
			for ty in range(y0, y1 + 1):
				for tx in range(x0, x1 + 1):
					is_land[ty][tx] = false

	for ty in range(rows):
		for tx in range(cols):
			if not bool(is_land[ty][tx]):
				var cell := Vector2i(tx, ty)
				var mask := _compute_blob_mask(is_land, cols, rows, tx, ty, true)
				if mask != 0 and BLOB_MASK_TO_ATLAS.has(mask):
					layer.set_cell(cell, 1, BLOB_MASK_TO_ATLAS[mask])
				else:
					layer.set_cell(cell, 2, Vector2i(0, 0))

	var mat := ShaderMaterial.new()
	mat.shader = _get_lake_tile_shader()
	layer.material = mat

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


static func _get_lake_tile_shader() -> Shader:
	if _cached_lake_tile_shader != null:
		return _cached_lake_tile_shader
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;

varying vec2 v_world;

void vertex() {
	v_world = VERTEX;
}

void fragment() {
	vec4 tex_col = COLOR;
	// Hanya animasikan piksel air biru dari TileSet_V2; tepi rumput hijau & tanah tetap diam tajam
	if (tex_col.a > 0.5 && tex_col.b > tex_col.g + 0.04 && tex_col.b > tex_col.r + 0.10) {
		vec2 px = floor(v_world * 0.5);
		float step_t = floor(TIME * 3.5);
		float sx = mod(px.x + step_t * 2.0, 24.0);
		float sy = mod(px.y + step_t * 0.5, 24.0);

		float wave = sin(px.x * 0.28 + px.y * 0.34 + step_t * 0.72);
		tex_col.rgb += vec3(0.025, 0.04, 0.05) * step(0.66, wave);
		tex_col.rgb -= vec3(0.02, 0.025, 0.03) * step(wave, -0.68);

		float glint_a = step(3.0, sy) * step(sy, 4.0) * step(4.0, sx) * step(sx, 7.0);
		float glint_b = step(14.0, sy) * step(sy, 15.0) * step(15.0, sx) * step(sx, 17.5);
		if (glint_a + glint_b > 0.5) {
			tex_col.rgb = mix(tex_col.rgb, vec3(0.84, 0.96, 1.0), 0.52);
		}
	}
	COLOR = tex_col;
}
"""
	_cached_lake_tile_shader = shader
	return _cached_lake_tile_shader


static func _get_water_shader() -> Shader:
	if _cached_water_shader != null:
		return _cached_water_shader
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;

void fragment() {
	float step_t = floor(TIME * 3.5);
	vec2 drift_uv = UV + vec2(step_t * 0.03125, sin(step_t * 0.4) * 0.015625);
	vec4 tex_col = texture(TEXTURE, drift_uv);
	float wave = sin(UV.x * 24.0 + UV.y * 18.0 + step_t * 0.75);
	tex_col.rgb += vec3(0.025, 0.04, 0.05) * step(0.68, wave);
	tex_col.rgb -= vec3(0.02, 0.025, 0.03) * step(wave, -0.70);
	COLOR = tex_col;
}
"""
	_cached_water_shader = shader
	return _cached_water_shader


static func build_animated_water(parent: Node, rect: Rect2, z_val: int = -5) -> Sprite2D:
	# B-004 + TileSet_V2: 1 draw call GPU ShaderMaterial di atas water_tile.png (0 CPU _process, 60+ FPS)
	var water_spr := Sprite2D.new()
	water_spr.name = "AnimatedLakeWater"
	water_spr.texture = WATER_TILE_TEX
	water_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	water_spr.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	water_spr.centered = false
	water_spr.scale = Vector2(0.5, 0.5)
	water_spr.region_enabled = true
	water_spr.region_rect = Rect2(0, 0, rect.size.x * 2.0, rect.size.y * 2.0)
	water_spr.position = rect.position
	water_spr.z_index = z_val

	var mat := ShaderMaterial.new()
	mat.shader = _get_water_shader()
	water_spr.material = mat

	parent.add_child(water_spr)
	return water_spr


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
