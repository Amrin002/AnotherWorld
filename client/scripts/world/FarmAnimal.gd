extends Node2D
class_name FarmAnimal

## Hewan ternak hidup (Ayam, Sapi, Domba) yang berjalan santai, makan rumput/mematuk,
## menoleh, bernapas, dan bereaksi bahagia saat dielus [E] di padang rumput kandang.

enum State { IDLE, GRAZE, WALK, HAPPY }

const SPECIES_CONFIG: Dictionary = {
	"chicken": {
		"name": "Ayam",
		"texture": "res://assets/sprites/custom/animals/chicken.png",
		"scale": 0.042,
		"speed": 22.0,
		"hop_height": 2.4,
		"hop_freq": 13.0,
		"waddle_rad": 0.09,
		"shadow_radius": Vector2(5.5, 2.2),
		"sprite_y_offset": -6.0,
		"sound_lines": ["Petok~", "Kotek!", "♪"],
		"fast_peck": true,
	},
	"cow": {
		"name": "Sapi",
		"texture": "res://assets/sprites/custom/animals/cow.png",
		"scale": 0.072,
		"speed": 12.0,
		"hop_height": 1.3,
		"hop_freq": 7.5,
		"waddle_rad": 0.045,
		"shadow_radius": Vector2(12.5, 4.0),
		"sprite_y_offset": -11.0,
		"sound_lines": ["Mooo~", "Moo! ♥", "♪"],
		"fast_peck": false,
	},
	"sheep": {
		"name": "Domba",
		"texture": "res://assets/sprites/custom/animals/sheep.png",
		"scale": 0.064,
		"speed": 16.0,
		"hop_height": 1.9,
		"hop_freq": 9.5,
		"waddle_rad": 0.065,
		"shadow_radius": Vector2(9.0, 3.2),
		"sprite_y_offset": -9.0,
		"sound_lines": ["Mbeee~", "Mbee! ♥", "♪"],
		"fast_peck": false,
	},
}

var species: String = "chicken"
var display_name: String = "Ayam"
var custom_name: String = ""
var animal_id: String = ""
var has_ready_product: bool = false
var wander_rect: Rect2 = Rect2(500, 236, 100, 100)

var _cfg: Dictionary = {}
var _sprite: Sprite2D = null
var _shadow: Polygon2D = null
var _ready_badge: Label = null
var _base_scale: Vector2 = Vector2.ONE
var _base_sprite_y: float = -8.0

var _state: State = State.IDLE
var _state_timer: float = 1.5
var _anim_time: float = 0.0
var _target_pos: Vector2 = Vector2.ZERO
var _facing_right: bool = false
var _pet_cooldown: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


static func spawn_animal(
	parent: Node,
	animal_species: String,
	start_pos: Vector2,
	area_rect: Rect2,
	seed_offset: int = 0
) -> FarmAnimal:
	var animal := FarmAnimal.new()
	animal.species = animal_species
	animal.position = start_pos
	animal.wander_rect = area_rect
	animal._rng.seed = int(Time.get_ticks_usec()) + seed_offset * 9973
	parent.add_child(animal)
	return animal


func _ready() -> void:
	_cfg = SPECIES_CONFIG.get(species, SPECIES_CONFIG["chicken"])
	display_name = custom_name if not custom_name.is_empty() else str(_cfg["name"])
	var sc := float(_cfg["scale"])
	_base_scale = Vector2(sc, sc)
	_base_sprite_y = float(_cfg["sprite_y_offset"])
	_anim_time = _rng.randf_range(0.0, 6.28)
	_facing_right = _rng.randf() > 0.5

	_build_visuals()
	_pick_next_behavior(true)


func _build_visuals() -> void:
	# Bayangan lembut di bawah kaki hewan
	_shadow = Polygon2D.new()
	var sr: Vector2 = _cfg["shadow_radius"]
	var pts := PackedVector2Array()
	for i in range(10):
		var a := float(i) * TAU / 10.0
		pts.append(Vector2(cos(a) * sr.x, sin(a) * sr.y))
	_shadow.polygon = pts
	_shadow.color = Color(0.05, 0.08, 0.04, 0.34)
	_shadow.position = Vector2(0, 1.0)
	_shadow.z_index = -1
	add_child(_shadow)

	# Sprite utama (semua sprite asli menghadap ke kiri -> flip_h = true saat hadap kanan)
	_sprite = Sprite2D.new()
	_sprite.texture = load(str(_cfg["texture"]))
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.scale = _base_scale
	_sprite.position = Vector2(0, _base_sprite_y)
	_sprite.flip_h = _facing_right
	add_child(_sprite)

	# Indikator kilau emas saat produk ternak (telur/susu/wol) siap dipanen
	_ready_badge = Label.new()
	_ready_badge.text = "★"
	_ready_badge.position = Vector2(-6.0, _base_sprite_y - 17.0)
	_ready_badge.size = Vector2(12.0, 12.0)
	_ready_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ready_badge.add_theme_font_size_override("font_size", 8)
	_ready_badge.add_theme_color_override("font_color", Color(1.0, 0.90, 0.25))
	_ready_badge.add_theme_color_override("font_outline_color", Color(0.12, 0.08, 0.04))
	_ready_badge.add_theme_constant_override("outline_size", 2)
	_ready_badge.visible = has_ready_product
	add_child(_ready_badge)


func set_ready_product(is_ready: bool) -> void:
	has_ready_product = is_ready
	if _ready_badge != null:
		_ready_badge.visible = is_ready


func pet_animal(player_pos: Vector2) -> void:
	if _pet_cooldown > 0.0:
		return
	_pet_cooldown = 1.6
	_facing_right = player_pos.x > global_position.x
	if _sprite != null:
		_sprite.flip_h = _facing_right
	_state = State.HAPPY
	_state_timer = 1.15
	_anim_time = 0.0

	var lines: Array = _cfg.get("sound_lines", ["♥"])
	var msg := str(lines[_rng.randi() % lines.size()])
	var parent_node := get_parent()
	if parent_node != null:
		MapVisualHelper.spawn_world_floating_text(
			parent_node,
			position + Vector2(0, _base_sprite_y - 10.0),
			"%s ♥" % msg,
			Color(1.0, 0.82, 0.88)
		)
		MapVisualHelper.spawn_pixel_burst(
			parent_node,
			position + Vector2(0, _base_sprite_y),
			Color(1.0, 0.56, 0.70),
			5
		)


func get_pet_prompt() -> String:
	return "Elus %s" % display_name


func _process(delta: float) -> void:
	_anim_time += delta
	if _ready_badge != null and _ready_badge.visible:
		_ready_badge.position.y = (_base_sprite_y - 17.0) + sin(_anim_time * 5.0) * 1.6
	if _pet_cooldown > 0.0:
		_pet_cooldown = maxf(0.0, _pet_cooldown - delta)

	_state_timer -= delta

	match _state:
		State.IDLE:
			_animate_idle()
			if _state_timer <= 0.0:
				_pick_next_behavior(false)

		State.GRAZE:
			_animate_graze()
			if _state_timer <= 0.0:
				_pick_next_behavior(false)

		State.WALK:
			_process_walk(delta)
			if _state_timer <= 0.0:
				_pick_next_behavior(false)

		State.HAPPY:
			_animate_happy()
			if _state_timer <= 0.0:
				_pick_next_behavior(false)


func _pick_next_behavior(is_initial: bool) -> void:
	var roll := _rng.randf()
	if is_initial:
		if roll < 0.45:
			_start_walk()
		elif roll < 0.78:
			_start_graze()
		else:
			_start_idle()
		return

	if _state == State.WALK:
		# Setelah berjalan, biasanya berhenti atau makan rumput sebentar
		if roll < 0.55:
			_start_graze()
		elif roll < 0.85:
			_start_idle()
		else:
			_start_walk()
	else:
		# Setelah diam/makan rumput, cenderung jalan keliling lagi
		if roll < 0.62:
			_start_walk()
		elif roll < 0.82:
			_start_graze()
		else:
			_start_idle()


func _start_idle() -> void:
	_state = State.IDLE
	_state_timer = _rng.randf_range(1.4, 3.2)
	if _rng.randf() < 0.35:
		_facing_right = not _facing_right
		if _sprite != null:
			_sprite.flip_h = _facing_right


func _start_graze() -> void:
	_state = State.GRAZE
	_state_timer = _rng.randf_range(1.8, 3.6)


func _start_walk() -> void:
	_state = State.WALK
	# Pilih titik baru di dalam padang rumput yang jaraknya cukup terasa (16..68 px)
	var best_pt := position
	for _attempt in range(6):
		var cand := Vector2(
			_rng.randf_range(wander_rect.position.x, wander_rect.end.x),
			_rng.randf_range(wander_rect.position.y, wander_rect.end.y)
		)
		var dist := position.distance_to(cand)
		if dist >= 16.0 and dist <= 72.0:
			best_pt = cand
			break
		best_pt = cand
	_target_pos = best_pt
	var speed := float(_cfg.get("speed", 16.0))
	var est_time := position.distance_to(_target_pos) / maxf(1.0, speed)
	_state_timer = clampf(est_time + 0.6, 1.2, 5.5)


func _process_walk(delta: float) -> void:
	var diff := _target_pos - position
	var dist := diff.length()
	if dist <= 2.5:
		_pick_next_behavior(false)
		return

	var dir := diff / dist
	var speed := float(_cfg.get("speed", 16.0))
	position += dir * minf(speed * delta, dist)
	position.x = clampf(position.x, wander_rect.position.x, wander_rect.end.x)
	position.y = clampf(position.y, wander_rect.position.y, wander_rect.end.y)

	if absf(dir.x) > 0.12:
		_facing_right = dir.x > 0.0
		if _sprite != null:
			_sprite.flip_h = _facing_right

	# Animasi langkah hidup: lompatan kecil + goyang badan + squash-stretch
	var hop_freq := float(_cfg.get("hop_freq", 9.0))
	var hop_h := float(_cfg.get("hop_height", 1.8))
	var waddle := float(_cfg.get("waddle_rad", 0.06))
	var phase := _anim_time * hop_freq
	var hop := absf(sin(phase)) * hop_h
	var tilt := sin(phase) * waddle
	var stretch := sin(phase * 2.0) * 0.045

	if _sprite != null:
		_sprite.position = Vector2(0.0, _base_sprite_y - hop)
		_sprite.rotation = tilt
		_sprite.scale = Vector2(
			_base_scale.x * (1.0 - stretch * 0.6),
			_base_scale.y * (1.0 + stretch)
		)
	if _shadow != null:
		var sh_scale := 1.0 - (hop / maxf(1.0, hop_h)) * 0.16
		_shadow.scale = Vector2(sh_scale, sh_scale)


func _animate_idle() -> void:
	var breath := sin(_anim_time * 2.6)
	if _sprite != null:
		_sprite.position = Vector2(0.0, _base_sprite_y + breath * 0.25)
		_sprite.rotation = lerpf(_sprite.rotation, 0.0, 0.12)
		_sprite.scale = Vector2(
			_base_scale.x * (1.0 - breath * 0.025),
			_base_scale.y * (1.0 + breath * 0.03)
		)
	if _shadow != null:
		_shadow.scale = Vector2.ONE


func _animate_graze() -> void:
	var dir_sign := 1.0 if _facing_right else -1.0
	var is_fast := bool(_cfg.get("fast_peck", false))
	var nod: float
	var dip_y: float
	if is_fast:
		# Ayam mematuk-matuk tanah cepat dengan jeda singkat
		var cycle := fmod(_anim_time * 3.8, 1.0)
		nod = sin(clampf(cycle * 2.2, 0.0, 1.0) * PI) * 0.24
		dip_y = nod * 5.0
	else:
		# Sapi & domba menunduk pelan mengunyah rumput
		var chew := 0.5 + 0.5 * sin(_anim_time * 4.5)
		nod = 0.12 + chew * 0.06
		dip_y = 1.2 + chew * 0.7

	if _sprite != null:
		_sprite.position = Vector2(dir_sign * nod * 3.5, _base_sprite_y + dip_y)
		_sprite.rotation = dir_sign * nod
		_sprite.scale = Vector2(
			_base_scale.x * (1.0 + nod * 0.12),
			_base_scale.y * (1.0 - nod * 0.15)
		)
	if _shadow != null:
		_shadow.scale = Vector2(1.04, 1.0)


func _animate_happy() -> void:
	# Lompatan kecil gembira saat dielus pemain
	var jump := absf(sin(_anim_time * 12.0)) * 4.2
	var wiggle := sin(_anim_time * 16.0) * 0.08
	if _sprite != null:
		_sprite.position = Vector2(0.0, _base_sprite_y - jump)
		_sprite.rotation = wiggle
		_sprite.scale = Vector2(
			_base_scale.x * (1.0 - jump * 0.015),
			_base_scale.y * (1.0 + jump * 0.025)
		)
	if _shadow != null:
		var sh := 1.0 - jump * 0.05
		_shadow.scale = Vector2(sh, sh)
