class_name CharacterAppearanceHelper
extends RefCounted

## Utilitas recolor pixel-art presisi untuk spritesheet player.png (288x480, 6x10 frame 48x48) — Tiket I-007A.
## Mengganti warna rambut & pakaian secara independen tanpa merusak warna kulit, mata, outline, sepatu, atau efek tebasan.

const PLAYER_BASE_SHEET: Texture2D = preload("res://assets/sprites/mystic_woods/characters/player.png")
const MAX_CACHE_SIZE: int = 32

const HAIR_PRESETS: Array[Dictionary] = [
	{"label": "Cokelat Tua", "hex": "#3b2f2f"},
	{"label": "Hitam", "hex": "#1e1e24"},
	{"label": "Emas", "hex": "#d9a441"},
	{"label": "Merah", "hex": "#a83232"},
	{"label": "Biru Langit", "hex": "#3a7bd5"},
]

const OUTFIT_PRESETS: Array[Dictionary] = [
	{"label": "Tunik Hijau", "id": "tunic_green", "color": Color("#2e7d32")},
	{"label": "Tunik Biru", "id": "tunic_blue", "color": Color("#1565c0")},
	{"label": "Tunik Merah", "id": "tunic_red", "color": Color("#c62828")},
	{"label": "Jubah Ungu", "id": "robe_purple", "color": Color("#6a1b9a")},
]

# Palet eksak dari player.png (RGBA 8-bit)
const COL_BROWN_MID: int = 0x573a23
const COL_BROWN_DARK: int = 0x402717
const COL_SHIRT_LIGHT: int = 0xa4a8b5
const COL_SHIRT_DARK: int = 0x787e97
const COL_PANTS_LIGHT: int = 0x2c65b5
const COL_PANTS_MID: int = 0x1d438a
const COL_PANTS_DARK: int = 0x0d205e

static var _texture_cache: Dictionary = {}
static var _base_image: Image = null


static func resolve_hair_color(custom: Dictionary) -> Color:
	var raw_hex := str(custom.get("hair_color", "#3b2f2f")).strip_edges()
	if Color.html_is_valid(raw_hex):
		return Color(raw_hex)
	return Color("#3b2f2f")


static func resolve_outfit_color(custom: Dictionary) -> Color:
	var outfit_id := str(custom.get("outfit", "tunic_green")).strip_edges().to_lower()
	for preset in OUTFIT_PRESETS:
		if str(preset["id"]) == outfit_id:
			return preset["color"] as Color
	if Color.html_is_valid(outfit_id):
		return Color(outfit_id)
	return Color("#2e7d32")


static func get_tinted_player_sheet(outfit_color: Color, hair_color: Color) -> Texture2D:
	var key := "%s|%s" % [outfit_color.to_html(false), hair_color.to_html(false)]
	if _texture_cache.has(key):
		return _texture_cache[key] as Texture2D

	if _base_image == null and PLAYER_BASE_SHEET != null:
		_base_image = PLAYER_BASE_SHEET.get_image()
	if _base_image == null:
		return PLAYER_BASE_SHEET

	var img := _base_image.duplicate() as Image
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)

	var w := img.get_width()
	var h := img.get_height()
	var frame_w := maxi(1, w / 6)
	var frame_h := maxi(1, h / 10)

	var hair_mid := Color(hair_color.r, hair_color.g, hair_color.b, 1.0)
	var hair_dark := hair_mid.darkened(0.28)
	var outfit_mid := Color(outfit_color.r, outfit_color.g, outfit_color.b, 1.0)
	var outfit_dark := outfit_mid.darkened(0.26)
	var shirt_light := outfit_mid.lightened(0.42)
	var shirt_dark := outfit_mid.lightened(0.18)
	var pants_light := outfit_mid.darkened(0.18)
	var pants_mid := outfit_mid.darkened(0.36)
	var pants_dark := outfit_mid.darkened(0.48)

	for y in range(h):
		var row_idx := y / frame_h
		var ly := y % frame_h
		var is_downed_row := (row_idx == 9)
		var is_up_row := (row_idx == 2 or row_idx == 5 or row_idx == 8)
		var hair_max_y := 33 if is_up_row else 34

		for x in range(w):
			var c := img.get_pixel(x, y)
			if c.a8 < 200:
				continue
			var rgb := (c.r8 << 16) | (c.g8 << 8) | c.b8

			if rgb == COL_PANTS_LIGHT:
				img.set_pixel(x, y, pants_light)
				continue
			elif rgb == COL_PANTS_MID:
				img.set_pixel(x, y, pants_mid)
				continue
			elif rgb == COL_PANTS_DARK:
				img.set_pixel(x, y, pants_dark)
				continue

			if is_downed_row:
				var lx := x % frame_w
				if rgb == COL_BROWN_MID:
					img.set_pixel(x, y, hair_mid if lx >= 20 else outfit_mid)
				elif rgb == COL_BROWN_DARK:
					img.set_pixel(x, y, hair_dark if lx >= 20 else outfit_dark)
				elif rgb == COL_SHIRT_LIGHT:
					img.set_pixel(x, y, shirt_light)
				elif rgb == COL_SHIRT_DARK:
					img.set_pixel(x, y, shirt_dark)
			else:
				if rgb == COL_BROWN_MID:
					if ly <= hair_max_y:
						img.set_pixel(x, y, hair_mid)
					elif ly >= 35 and ly <= 38:
						img.set_pixel(x, y, outfit_mid)
				elif rgb == COL_BROWN_DARK:
					if ly <= hair_max_y:
						img.set_pixel(x, y, hair_dark)
					elif ly >= 35 and ly <= 38:
						img.set_pixel(x, y, outfit_dark)
				elif ly >= 35:
					if rgb == COL_SHIRT_LIGHT:
						img.set_pixel(x, y, shirt_light)
					elif rgb == COL_SHIRT_DARK:
						img.set_pixel(x, y, shirt_dark)

	var tex := ImageTexture.create_from_image(img)
	if _texture_cache.size() >= MAX_CACHE_SIZE:
		_texture_cache.clear()
	_texture_cache[key] = tex
	return tex
