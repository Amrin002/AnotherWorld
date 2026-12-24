extends Node2D
class_name VillageAmbienceController

## Pengontrol atmosfer & animasi hidup Greenvale Village (Tiket V-003).
## Ringan 60+ FPS di Compatibility Renderer (batched _draw):
## - Kepulan asap cerobong rumah & pondok toko
## - Percikan & riak air mancur alun-alun
## - Lebah di sekitar sarang/kebun & kupu-kupu di sekitar bunga
## - Percikan bara api unggun, kilau sungai, & goyang perahu kayu
## - Cahaya hangat lampu jalan/jendela/api unggun & kunang-kunang otomatis saat sore/malam

var chimney_points: Array[Vector2] = []
var fountain_pos: Vector2 = Vector2.ZERO
var lamp_points: Array[Vector2] = []
var window_glow_points: Array[Vector2] = []
var campfire_pos: Vector2 = Vector2.ZERO
var bee_anchors: Array[Vector2] = []
var butterfly_anchors: Array[Vector2] = []
var river_rect: Rect2 = Rect2()
var map_size: Vector2 = Vector2(768.0, 512.0)
var boat_node: Node2D = null

var _time: float = 0.0
var _smoke_puffs: Array[Dictionary] = []
var _smoke_timer: float = 0.0
var _fountain_drops: Array[Dictionary] = []
var _embers: Array[Dictionary] = []
var _bees: Array[Dictionary] = []
var _butterflies: Array[Dictionary] = []
var _fireflies: Array[Dictionary] = []
var _river_sparkles: Array[Dictionary] = []
var _boat_base_y: float = 0.0
var _glow_layer: Node2D = null


func _ready() -> void:
	z_index = 6
	if boat_node != null and is_instance_valid(boat_node):
		_boat_base_y = boat_node.position.y
	_init_particles()
	_setup_glow_layer()


func _init_particles() -> void:
	# Tetesan air mancur (kontinu)
	_fountain_drops.clear()
	if fountain_pos != Vector2.ZERO:
		for i in range(10):
			var side := -1.0 if (i % 2 == 0) else 1.0
			_fountain_drops.append({
				"phase": float(i) / 10.0,
				"side": side,
				"spread": randf_range(5.5, 10.5),
				"height": randf_range(7.0, 11.5),
			})

	# Lebah mengorbit sarang lebah & kebun
	_bees.clear()
	for anchor in bee_anchors:
		for j in range(2):
			_bees.append({
				"anchor": anchor,
				"angle": randf() * TAU,
				"speed": randf_range(2.0, 3.2) * (1.0 if j == 0 else -1.0),
				"rx": randf_range(9.0, 16.0),
				"ry": randf_range(6.0, 11.0),
				"bob_off": randf() * TAU,
			})

	# Kupu-kupu beterbangan di sekitar bunga & alun-alun
	_butterflies.clear()
	var bf_colors := [
		Color(1.0, 0.88, 0.36),
		Color(0.58, 0.88, 1.0),
		Color(1.0, 0.62, 0.82),
		Color(0.98, 0.96, 0.90),
	]
	for i in range(butterfly_anchors.size()):
		var anchor := butterfly_anchors[i]
		_butterflies.append({
			"anchor": anchor,
			"angle": randf() * TAU,
			"speed": randf_range(0.75, 1.35),
			"rx": randf_range(16.0, 30.0),
			"ry": randf_range(10.0, 18.0),
			"color": bf_colors[i % bf_colors.size()],
			"wing_phase": randf() * TAU,
		})

	# Percikan bara api unggun
	_embers.clear()
	if campfire_pos != Vector2.ZERO:
		for i in range(7):
			_embers.append({
				"life": float(i) / 7.0,
				"dx": randf_range(-4.0, 4.0),
				"speed": randf_range(12.0, 20.0),
			})

	# Kilau lembut permukaan sungai
	_river_sparkles.clear()
	if river_rect.size.x > 10.0:
		for i in range(14):
			_river_sparkles.append({
				"pos": Vector2(
					randf_range(river_rect.position.x + 12.0, river_rect.end.x - 12.0),
					randf_range(river_rect.position.y + 10.0, river_rect.end.y - 10.0)
				),
				"phase": randf() * TAU,
				"len": randf_range(3.5, 7.0),
			})

	# Kunang-kunang (muncul halus saat sore/malam)
	_fireflies.clear()
	for i in range(18):
		_fireflies.append({
			"home": Vector2(randf_range(36.0, map_size.x - 36.0), randf_range(44.0, map_size.y - 36.0)),
			"phase": randf() * TAU,
			"speed": randf_range(0.6, 1.25),
			"rad": randf_range(10.0, 22.0),
		})


func _setup_glow_layer() -> void:
	# Layer pendar hangat aditif agar cahaya lampu jalan & jendela bersinar nyata saat malam
	var glow := _VillageWarmGlow.new()
	glow.name = "WarmGlowLayer"
	glow.controller = self
	glow.z_index = 12
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	glow.material = mat
	add_child(glow)
	_glow_layer = glow


func get_night_factor() -> float:
	var phase := str(GameState.world_clock.get("phase", "day"))
	match phase:
		"night":
			return 1.0
		"evening":
			return 0.65
		"morning":
			return 0.18
		_:
			return 0.0


func _process(delta: float) -> void:
	_time += delta

	# Spawn asap cerobong berkala
	_smoke_timer += delta
	if _smoke_timer >= 0.42:
		_smoke_timer = 0.0
		for cp in chimney_points:
			_smoke_puffs.append({
				"pos": cp + Vector2(randf_range(-1.5, 1.5), 0.0),
				"age": 0.0,
				"max_age": randf_range(1.9, 2.6),
				"vx": randf_range(5.5, 9.5),
				"vy": randf_range(-11.0, -8.0),
				"rad": randf_range(2.2, 3.0),
			})

	var idx := _smoke_puffs.size() - 1
	while idx >= 0:
		var puff: Dictionary = _smoke_puffs[idx]
		puff["age"] = float(puff["age"]) + delta
		if float(puff["age"]) >= float(puff["max_age"]):
			_smoke_puffs.remove_at(idx)
		else:
			var p: Vector2 = puff["pos"]
			p.x += float(puff["vx"]) * delta + sin(_time * 2.2 + float(idx)) * 1.6 * delta
			p.y += float(puff["vy"]) * delta
			puff["pos"] = p
		idx -= 1

	# Update tetesan air mancur
	for drop in _fountain_drops:
		drop["phase"] = fmod(float(drop["phase"]) + delta * 1.45, 1.0)

	# Update lebah
	for bee in _bees:
		bee["angle"] = float(bee["angle"]) + float(bee["speed"]) * delta

	# Update kupu-kupu
	for bf in _butterflies:
		bf["angle"] = float(bf["angle"]) + float(bf["speed"]) * delta
		bf["wing_phase"] = float(bf["wing_phase"]) + delta * 15.0

	# Update bara api unggun
	for em in _embers:
		em["life"] = fmod(float(em["life"]) + delta * 0.85, 1.0)

	# Goyang lembut perahu kayu di sungai
	if boat_node != null and is_instance_valid(boat_node):
		boat_node.position.y = _boat_base_y + sin(_time * 2.1) * 1.35
		boat_node.rotation = sin(_time * 1.4) * 0.035

	queue_redraw()
	if _glow_layer != null:
		_glow_layer.queue_redraw()


func _draw() -> void:
	# 1. Kilau lembut permukaan sungai
	for sp in _river_sparkles:
		var a := 0.25 + 0.55 * maxf(0.0, sin(_time * 2.6 + float(sp["phase"])))
		var p: Vector2 = sp["pos"]
		var drift := sin(_time * 0.9 + float(sp["phase"])) * 3.0
		var ln := float(sp["len"])
		draw_line(Vector2(p.x + drift, p.y), Vector2(p.x + drift + ln, p.y), Color(0.84, 0.96, 1.0, a), 1.0)

	# 2. Air mancur: riak kolam + lengkungan tetesan air
	if fountain_pos != Vector2.ZERO:
		var ripple_t := fmod(_time * 0.95, 1.0)
		var r_rx := lerpf(4.0, 12.0, ripple_t)
		var r_ry := lerpf(2.0, 6.2, ripple_t)
		var r_alpha := (1.0 - ripple_t) * 0.65
		_draw_ellipse_outline(fountain_pos + Vector2(0, 2.0), r_rx, r_ry, Color(0.86, 0.97, 1.0, r_alpha))

		var spout := fountain_pos + Vector2(0, -14.0)
		var pulse := 1.6 + sin(_time * 11.0) * 0.45
		draw_circle(spout, pulse, Color(0.88, 0.98, 1.0, 0.90))
		for drop in _fountain_drops:
			var t := float(drop["phase"])
			var dx := float(drop["side"]) * float(drop["spread"]) * t
			var dy := -sin(t * PI) * float(drop["height"]) + (t * t * 14.5)
			var col := Color(0.76, 0.95, 1.0, 0.88 * (1.0 - t * 0.35))
			draw_rect(Rect2(spout + Vector2(dx - 0.8, dy - 0.8), Vector2(1.8, 1.8)), col)

	# 3. Kepulan asap cerobong
	for puff in _smoke_puffs:
		var ratio := float(puff["age"]) / maxf(0.1, float(puff["max_age"]))
		var rad := lerpf(float(puff["rad"]), float(puff["rad"]) * 2.25, ratio)
		var alpha := sin(ratio * PI) * 0.56
		draw_circle(puff["pos"], rad, Color(0.95, 0.96, 0.98, alpha))

	# 4. Lebah
	for bee in _bees:
		var anc: Vector2 = bee["anchor"]
		var ang := float(bee["angle"])
		var bx := anc.x + cos(ang) * float(bee["rx"])
		var by := anc.y + sin(ang) * float(bee["ry"]) + sin(_time * 9.0 + float(bee["bob_off"])) * 1.4
		draw_rect(Rect2(bx - 1.5, by - 1.0, 3.0, 2.0), Color(0.98, 0.82, 0.18, 0.95))
		draw_rect(Rect2(bx - 0.3, by - 1.0, 1.0, 2.0), Color(0.14, 0.10, 0.08, 0.95))
		var wing_y := -1.8 if sin(_time * 36.0 + ang) > 0.0 else -1.2
		draw_rect(Rect2(bx - 0.8, by + wing_y, 1.6, 1.0), Color(0.92, 0.98, 1.0, 0.78))

	# 5. Kupu-kupu
	for bf in _butterflies:
		var anc: Vector2 = bf["anchor"]
		var ang := float(bf["angle"])
		var px := anc.x + cos(ang) * float(bf["rx"]) + sin(ang * 2.0) * 4.0
		var py := anc.y + sin(ang) * float(bf["ry"]) + cos(ang * 3.0) * 2.5
		var flap := absf(sin(float(bf["wing_phase"])))
		var w := 1.0 + flap * 2.2
		var col: Color = bf["color"]
		draw_rect(Rect2(px - w, py - 1.2, w, 2.2), col)
		draw_rect(Rect2(px + 0.4, py - 1.2, w, 2.2), col)

	# 6. Api unggun: percikan bara & kelap-kelip api
	if campfire_pos != Vector2.ZERO:
		var f_h := 2.4 + sin(_time * 16.0) * 0.9
		draw_circle(campfire_pos + Vector2(0, -3.0), f_h, Color(1.0, 0.72, 0.20, 0.75))
		for em in _embers:
			var t := float(em["life"])
			var ex := campfire_pos.x + float(em["dx"]) + sin(_time * 5.0 + t * 8.0) * 2.2
			var ey := campfire_pos.y - 4.0 - t * float(em["speed"])
			draw_rect(Rect2(ex, ey, 1.4, 1.4), Color(1.0, 0.74, 0.24, (1.0 - t) * 0.92))


func _draw_ellipse_outline(center: Vector2, rx: float, ry: float, col: Color) -> void:
	var prev := center + Vector2(rx, 0.0)
	for i in range(1, 17):
		var a := float(i) * TAU / 16.0
		var nxt := center + Vector2(cos(a) * rx, sin(a) * ry)
		draw_line(prev, nxt, col, 1.0)
		prev = nxt


class _VillageWarmGlow extends Node2D:
	var controller: VillageAmbienceController = null

	func _draw() -> void:
		if controller == null:
			return
		var night := controller.get_night_factor()
		var t := controller._time

		# Api unggun selalu punya pendar hangat halus (makin terang saat malam)
		if controller.campfire_pos != Vector2.ZERO:
			var flicker := 0.88 + sin(t * 13.0) * 0.12
			var cf_strength := lerpf(0.22, 0.62, night) * flicker
			_draw_soft_halo(controller.campfire_pos + Vector2(0, -3.0), 34.0, Color(1.0, 0.56, 0.18, cf_strength))

		# Lampu jalan & jendela rumah menyala hangat saat sore/malam (dan kilau tipis saat pagi)
		if night > 0.08:
			var flicker_l := 0.94 + sin(t * 6.5) * 0.06
			for lp in controller.lamp_points:
				_draw_soft_halo(lp, 38.0, Color(1.0, 0.78, 0.34, 0.42 * night * flicker_l))
			for wp in controller.window_glow_points:
				_draw_soft_halo(wp, 22.0, Color(1.0, 0.82, 0.42, 0.36 * night))

			# Kunang-kunang hangat malam hari
			for ff in controller._fireflies:
				var home: Vector2 = ff["home"]
				var ph := float(ff["phase"])
				var spd := float(ff["speed"])
				var rad := float(ff["rad"])
				var fx := home.x + cos(t * spd + ph) * rad
				var fy := home.y + sin(t * spd * 0.8 + ph * 1.3) * (rad * 0.65)
				var blink := maxf(0.0, sin(t * 2.8 + ph * 2.1))
				if blink > 0.15:
					draw_circle(Vector2(fx, fy), 3.8, Color(0.84, 1.0, 0.42, 0.18 * night * blink))
					draw_circle(Vector2(fx, fy), 1.3, Color(0.96, 1.0, 0.68, 0.85 * night * blink))

	func _draw_soft_halo(center: Vector2, radius: float, base_col: Color) -> void:
		draw_circle(center, radius, Color(base_col.r, base_col.g, base_col.b, base_col.a * 0.24))
		draw_circle(center, radius * 0.64, Color(base_col.r, base_col.g, base_col.b, base_col.a * 0.44))
		draw_circle(center, radius * 0.32, Color(base_col.r, base_col.g, base_col.b, base_col.a * 0.72))
