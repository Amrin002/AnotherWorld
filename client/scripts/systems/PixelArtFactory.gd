class_name PixelArtFactory
extends RefCounted

## Utilitas pembuat tekstur pixel-art 16x16 sementara secara prosedural.
## Nantinya bisa diganti langsung dengan file spritesheet .png asli di folder assets/.

static func create_character_texture(
	outfit_color: Color = Color("#3a8f5c"),
	hair_color: Color = Color("#3b2f2f"),
	facing: String = "down",
	step_frame: int = 0
) -> ImageTexture:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var skin := Color("#f2c9a0")
	var outline := Color("#1f1b24")
	var boot := Color("#4a3326")
	var eye := Color("#1a1a2e")

	# Bayangan lembut di bawah kaki
	_fill_rect(img, 4, 14, 8, 2, Color(0, 0, 0, 0.28))

	# Rambut & kepala (y: 1..7)
	_fill_rect(img, 4, 1, 8, 6, hair_color)
	if facing != "up":
		_fill_rect(img, 5, 3, 6, 4, skin)

	# Mata sesuai arah hadap
	if facing == "down":
		img.set_pixel(6, 5, eye)
		img.set_pixel(9, 5, eye)
	elif facing == "left":
		img.set_pixel(5, 5, eye)
	elif facing == "right":
		img.set_pixel(10, 5, eye)

	# Badan / pakaian (y: 7..12)
	_fill_rect(img, 4, 7, 8, 5, outfit_color)
	# Garis pinggang / sabuk
	_fill_rect(img, 4, 10, 8, 1, outline)

	# Kaki bergantian saat berjalan (step_frame 0 = diam/kiri, 1 = kanan)
	if step_frame == 0:
		_fill_rect(img, 5, 12, 2, 3, boot)
		_fill_rect(img, 9, 12, 2, 2, boot)
	else:
		_fill_rect(img, 5, 12, 2, 2, boot)
		_fill_rect(img, 9, 12, 2, 3, boot)

	return ImageTexture.create_from_image(img)


static func create_grass_tile() -> ImageTexture:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color("#6ea854"))
	var light := Color("#83bd66")
	var dark := Color("#5b9444")
	for pos in [Vector2i(2, 3), Vector2i(11, 5), Vector2i(6, 12), Vector2i(13, 13)]:
		img.set_pixel(pos.x, pos.y, light)
	for pos in [Vector2i(3, 4), Vector2i(10, 10), Vector2i(1, 14)]:
		img.set_pixel(pos.x, pos.y, dark)
	return ImageTexture.create_from_image(img)


static func create_farm_soil_tile() -> ImageTexture:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color("#8c5e3c"))
	var furrow := Color("#6e462a")
	for y in [3, 7, 11]:
		_fill_rect(img, 2, y, 12, 1, furrow)
	return ImageTexture.create_from_image(img)


static func _fill_rect(img: Image, x: int, y: int, w: int, h: int, color: Color) -> void:
	for py in range(y, y + h):
		for px in range(x, x + w):
			if px >= 0 and px < img.get_width() and py >= 0 and py < img.get_height():
				img.set_pixel(px, py, color)
