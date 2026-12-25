extends RefCounted
class_name CozyUiThemeHelper

## Utilitas tema UI Pixel-Art JRPG Parchment & Kayu Hangat (terinspirasi bingkai toko/status RPG klasik).
## Digunakan untuk membangun bingkai perkamen krem, tepi kayu berukir, pita judul atas, kartu slate gelap,
## balon dialog, dan tombol terakota yang tajam di resolusi 480x270.

const COL_INK_DARK: Color = Color("#2c1810")
const COL_WOOD_DARK: Color = Color("#6f4226")
const COL_WOOD_MID: Color = Color("#9b633c")
const COL_WOOD_LIGHT: Color = Color("#c98e5b")
const COL_PARCHMENT: Color = Color("#f2d3a2")
const COL_PARCHMENT_LIGHT: Color = Color("#f8e7c8")
const COL_RIBBON: Color = Color("#dfb07c")
const COL_RIBBON_TAIL: Color = Color("#9e6540")
const COL_SLATE_BG: Color = Color("#4d4850")
const COL_SLATE_INNER: Color = Color("#3e3a42")
const COL_SLATE_CARD: Color = Color("#655b5a")
const COL_TERRACOTTA: Color = Color("#b45c4c")
const COL_TERRACOTTA_HOVER: Color = Color("#ca6d5b")
const COL_TERRACOTTA_PRESSED: Color = Color("#8f4437")
const COL_TERRACOTTA_DISABLED: Color = Color("#745f5c")
const COL_TEXT_CREAM: Color = Color("#fff5e4")
const COL_TEXT_GOLD: Color = Color("#ffd859")
const COL_TEXT_INK: Color = Color("#2e1a12")
const COL_TEXT_MUTED: Color = Color("#d8c8b6")


static func make_box(
	bg: Color,
	border: Color,
	border_w: int = 1,
	radius: int = 0,
	pad_h: int = 4,
	pad_v: int = 2
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = border_w
	sb.border_width_top = border_w
	sb.border_width_right = border_w
	sb.border_width_bottom = border_w
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	sb.anti_aliasing = false
	return sb


static func style_terracotta_button(btn: Button, font_size: int = 7) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", COL_TEXT_CREAM)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", COL_PARCHMENT_LIGHT)
	btn.add_theme_color_override("font_disabled_color", Color(0.82, 0.76, 0.72, 0.65))
	btn.add_theme_stylebox_override("normal", make_box(COL_TERRACOTTA, COL_INK_DARK, 1, 1, 5, 2))
	btn.add_theme_stylebox_override("hover", make_box(COL_TERRACOTTA_HOVER, COL_INK_DARK, 1, 1, 5, 2))
	btn.add_theme_stylebox_override("pressed", make_box(COL_TERRACOTTA_PRESSED, COL_INK_DARK, 1, 1, 5, 2))
	btn.add_theme_stylebox_override("disabled", make_box(COL_TERRACOTTA_DISABLED, COL_INK_DARK, 1, 1, 5, 2))


static func style_slate_button(btn: Button, font_size: int = 7) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", COL_TEXT_CREAM)
	btn.add_theme_color_override("font_hover_color", COL_TEXT_GOLD)
	btn.add_theme_color_override("font_pressed_color", COL_PARCHMENT)
	btn.add_theme_color_override("font_disabled_color", Color(0.70, 0.66, 0.64, 0.55))
	btn.add_theme_stylebox_override("normal", make_box(COL_SLATE_BG, COL_WOOD_LIGHT, 1, 1, 4, 1))
	btn.add_theme_stylebox_override("hover", make_box(Color("#605a64"), COL_TEXT_GOLD, 1, 1, 4, 1))
	btn.add_theme_stylebox_override("pressed", make_box(COL_SLATE_INNER, COL_WOOD_MID, 1, 1, 4, 1))
	btn.add_theme_stylebox_override("disabled", make_box(Color("#433f45"), COL_WOOD_DARK, 1, 1, 4, 1))


static func style_swatch_button(btn: Button, fill_col: Color, selected: bool) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	var border_col := COL_TEXT_GOLD if selected else COL_INK_DARK
	var bw := 2 if selected else 1
	btn.add_theme_stylebox_override("normal", make_box(fill_col, border_col, bw, 1, 0, 0))
	btn.add_theme_stylebox_override("hover", make_box(fill_col.lightened(0.14), COL_TEXT_GOLD, 2, 1, 0, 0))
	btn.add_theme_stylebox_override("pressed", make_box(fill_col.darkened(0.10), COL_TEXT_CREAM, 2, 1, 0, 0))


static func create_parchment_frame(parent: Control, rect_pos: Vector2, rect_size: Vector2) -> Panel:
	## Bingkai utama 3 lapis: tepi luar espresso -> bingkai kayu berukir -> bidang perkamen krem + ornamen sudut.
	var outer := Panel.new()
	outer.name = "ParchmentOuter"
	outer.position = rect_pos
	outer.size = rect_size
	outer.add_theme_stylebox_override("panel", make_box(COL_WOOD_MID, COL_INK_DARK, 2, 1, 0, 0))
	parent.add_child(outer)

	var inner := Panel.new()
	inner.name = "ParchmentInner"
	inner.position = Vector2(4, 4)
	inner.size = rect_size - Vector2(8, 8)
	inner.add_theme_stylebox_override("panel", make_box(COL_PARCHMENT, COL_WOOD_DARK, 1, 0, 0, 0))
	outer.add_child(inner)

	var ornament := _CornerOrnamentOverlay.new()
	ornament.name = "CornerOrnaments"
	ornament.position = Vector2.ZERO
	ornament.size = rect_size
	ornament.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer.add_child(ornament)

	return outer


static func create_top_ribbon(parent: Control, center_x: float, top_y: float, width: float, title_text: String) -> Dictionary:
	## Pita judul bergaya gulungan klasik yang menumpang di sisi atas bingkai perkamen.
	var holder := Control.new()
	holder.name = "TopRibbon"
	holder.position = Vector2(center_x - width * 0.5, top_y)
	holder.size = Vector2(width, 20.0)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(holder)

	var bg_painter := _RibbonBannerOverlay.new()
	bg_painter.position = Vector2.ZERO
	bg_painter.size = holder.size
	bg_painter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(bg_painter)

	var hbox := HBoxContainer.new()
	hbox.position = Vector2(14, 1)
	hbox.size = Vector2(width - 28, 16)
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 5)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(hbox)

	var lbl := Label.new()
	lbl.name = "RibbonTitle"
	lbl.text = title_text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 8)
	lbl.add_theme_color_override("font_color", COL_TEXT_INK)
	hbox.add_child(lbl)

	var crest := Panel.new()
	crest.custom_minimum_size = Vector2(12, 12)
	crest.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	crest.add_theme_stylebox_override("panel", make_box(COL_TERRACOTTA, COL_INK_DARK, 1, 0, 0, 0))
	hbox.add_child(crest)

	var crest_lbl := Label.new()
	crest_lbl.text = "★"
	crest_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crest_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	crest_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	crest_lbl.add_theme_font_size_override("font_size", 7)
	crest_lbl.add_theme_color_override("font_color", COL_TEXT_GOLD)
	crest.add_child(crest_lbl)

	return {"root": holder, "label": lbl}


static func create_framed_card(parent: Control, pos: Vector2, sz: Vector2, bg: Color = COL_SLATE_CARD) -> PanelContainer:
	## Kartu berbingkai ganda kayu-gelap ala etalase item pada referensi.
	var outer := PanelContainer.new()
	outer.position = pos
	outer.size = sz
	outer.custom_minimum_size = sz
	outer.add_theme_stylebox_override("panel", make_box(bg, COL_WOOD_DARK, 2, 1, 4, 2))
	parent.add_child(outer)
	return outer


static func create_slate_plate(parent: Control, min_size: Vector2) -> PanelContainer:
	## Plat info slate gelap berbingkai kayu (seperti plat nama & kas di bawah potret).
	var plate := PanelContainer.new()
	plate.custom_minimum_size = min_size
	plate.add_theme_stylebox_override("panel", make_box(COL_SLATE_BG, COL_WOOD_DARK, 2, 1, 4, 2))
	parent.add_child(plate)
	return plate


static func create_speech_bubble(parent: Control, sz: Vector2) -> Dictionary:
	## Balon dialog krem di atas potret karakter lengkap dengan ekor segitiga kecil.
	var holder := Control.new()
	holder.custom_minimum_size = sz
	holder.size = sz
	parent.add_child(holder)

	var painter := _SpeechBubbleOverlay.new()
	painter.position = Vector2.ZERO
	painter.size = sz
	painter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(painter)

	var lbl := Label.new()
	lbl.position = Vector2(4, 2)
	lbl.size = Vector2(sz.x - 8, sz.y - 8)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 6)
	lbl.add_theme_color_override("font_color", COL_TEXT_INK)
	holder.add_child(lbl)

	return {"root": holder, "label": lbl}


class _CornerOrnamentOverlay extends Control:
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var hi := CozyUiThemeHelper.COL_WOOD_LIGHT
		var dk := CozyUiThemeHelper.COL_WOOD_DARK
		# Garis highlight dalam tepi kayu
		draw_rect(Rect2(2, 2, w - 4, 1), hi)
		draw_rect(Rect2(2, 2, 1, h - 4), hi)
		draw_rect(Rect2(2, h - 3, w - 4, 1), dk)
		draw_rect(Rect2(w - 3, 2, 1, h - 4), dk)
		# Ornamen sudut piksel di 4 pojok
		var corners := [
			Vector2(5, 5),
			Vector2(w - 11, 5),
			Vector2(5, h - 11),
			Vector2(w - 11, h - 11),
		]
		for c in corners:
			draw_rect(Rect2(c.x, c.y, 6, 6), CozyUiThemeHelper.COL_WOOD_MID)
			draw_rect(Rect2(c.x + 1, c.y + 1, 4, 4), hi)
			draw_rect(Rect2(c.x + 2, c.y + 2, 2, 2), dk)


class _RibbonBannerOverlay extends Control:
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var ink := CozyUiThemeHelper.COL_INK_DARK
		var tail := CozyUiThemeHelper.COL_RIBBON_TAIL
		var main_c := CozyUiThemeHelper.COL_RIBBON
		var hi := CozyUiThemeHelper.COL_PARCHMENT_LIGHT
		# Ekor lipatan kiri & kanan
		draw_rect(Rect2(0, 5, 14, h - 7), ink)
		draw_rect(Rect2(1, 6, 12, h - 9), tail)
		draw_rect(Rect2(w - 14, 5, 14, h - 7), ink)
		draw_rect(Rect2(w - 13, 6, 12, h - 9), tail)
		# Badan pita utama
		draw_rect(Rect2(10, 0, w - 20, h - 2), ink)
		draw_rect(Rect2(12, 2, w - 24, h - 6), main_c)
		draw_rect(Rect2(12, 2, w - 24, 1), hi)
		draw_rect(Rect2(12, h - 5, w - 24, 1), CozyUiThemeHelper.COL_WOOD_MID)


class _SpeechBubbleOverlay extends Control:
	func _draw() -> void:
		var w := size.x
		var h := size.y - 4.0
		var ink := CozyUiThemeHelper.COL_INK_DARK
		var fill := CozyUiThemeHelper.COL_PARCHMENT_LIGHT
		draw_rect(Rect2(1, 0, w - 2, h), ink)
		draw_rect(Rect2(0, 1, w, h - 2), ink)
		draw_rect(Rect2(1, 1, w - 2, h - 2), fill)
		# Ekor segitiga menunjuk ke potret karakter
		var cx := w * 0.5
		var tri_border := PackedVector2Array([
			Vector2(cx - 4, h - 1),
			Vector2(cx + 4, h - 1),
			Vector2(cx, h + 4),
		])
		var tri_fill := PackedVector2Array([
			Vector2(cx - 3, h - 2),
			Vector2(cx + 3, h - 2),
			Vector2(cx, h + 2),
		])
		draw_colored_polygon(tri_border, ink)
		draw_colored_polygon(tri_fill, fill)
