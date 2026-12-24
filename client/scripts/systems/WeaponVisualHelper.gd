extends RefCounted
class_name WeaponVisualHelper

## Helper visual senjata pixel-art (AC-006 & AC-007) untuk Player, RemotePlayer, dan ActionEnemy.
## Mengelola katalog tekstur senjata 20x20, warna jejak tebasan, pose diam/jalan, dan animasi ayunan 3 fase.

const WEAPON_PATHS: Dictionary = {
	"wooden_sword": "res://assets/sprites/custom/weapons/wooden_sword.png",
	"iron_blade": "res://assets/sprites/custom/weapons/iron_blade.png",
	"forest_staff": "res://assets/sprites/custom/weapons/forest_staff.png",
	"ancient_relic_blade": "res://assets/sprites/custom/weapons/ancient_relic_blade.png",
	"goblin_dagger": "res://assets/sprites/custom/weapons/goblin_dagger.png",
	"goblin_bow": "res://assets/sprites/custom/weapons/goblin_bow.png",
	"shaman_staff": "res://assets/sprites/custom/weapons/shaman_staff.png",
	"stone_club": "res://assets/sprites/custom/weapons/stone_club.png",
	"obsidian_greatsword": "res://assets/sprites/custom/weapons/obsidian_greatsword.png",
	"abyssal_scythe": "res://assets/sprites/custom/weapons/abyssal_scythe.png",
}

const WEAPON_TRAIL_COLORS: Dictionary = {
	"wooden_sword": Color(1.0, 0.94, 0.72, 0.88),
	"iron_blade": Color(0.84, 0.95, 1.0, 0.90),
	"forest_staff": Color(0.42, 1.0, 0.78, 0.92),
	"ancient_relic_blade": Color(1.0, 0.88, 0.34, 0.95),
	"goblin_dagger": Color(1.0, 0.56, 0.34, 0.88),
	"goblin_bow": Color(1.0, 0.84, 0.45, 0.88),
	"shaman_staff": Color(0.76, 0.46, 1.0, 0.92),
	"stone_club": Color(0.95, 0.72, 0.42, 0.88),
	"obsidian_greatsword": Color(0.76, 0.42, 1.0, 0.94),
	"abyssal_scythe": Color(1.0, 0.24, 0.44, 0.95),
}

static var _tex_cache: Dictionary = {}


static func normalize_player_weapon(weapon_code: String) -> String:
	var clean := weapon_code.strip_edges()
	if WEAPON_PATHS.has(clean):
		return clean
	return "wooden_sword"


static func get_weapon_texture(weapon_code: String) -> Texture2D:
	var key := weapon_code if WEAPON_PATHS.has(weapon_code) else "wooden_sword"
	if _tex_cache.has(key):
		return _tex_cache[key] as Texture2D
	var path := str(WEAPON_PATHS[key])
	if ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		if tex != null:
			_tex_cache[key] = tex
			return tex
	return null


static func get_trail_color(weapon_code: String, fallback: Color = Color(1.0, 0.94, 0.72, 0.88)) -> Color:
	if WEAPON_TRAIL_COLORS.has(weapon_code):
		return WEAPON_TRAIL_COLORS[weapon_code]
	return fallback


static func create_weapon_rig(parent: Node2D, weapon_code: String, weapon_scale: float = 0.82) -> Dictionary:
	var pivot := Node2D.new()
	pivot.name = "WeaponPivot"
	pivot.z_index = 2
	parent.add_child(pivot)

	var spr := Sprite2D.new()
	spr.name = "WeaponSprite"
	spr.texture = get_weapon_texture(weapon_code)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Grip senjata ada di pojok kiri-bawah sprite 20x20 -> geser agar poros rotasi tepat di gagang
	spr.offset = Vector2(5.5, -5.5)
	spr.scale = Vector2(weapon_scale, weapon_scale)
	pivot.add_child(spr)

	return {"pivot": pivot, "sprite": spr}


static func set_rig_weapon(rig: Dictionary, weapon_code: String) -> void:
	var spr: Sprite2D = rig.get("sprite", null) as Sprite2D
	if spr != null and is_instance_valid(spr):
		spr.texture = get_weapon_texture(weapon_code)


static func update_player_idle_pose(
	pivot: Node2D,
	spr: Sprite2D,
	facing: String,
	bob_phase: float,
	is_moving: bool
) -> void:
	if pivot == null or spr == null:
		return
	var sway := sin(bob_phase) * (0.14 if is_moving else 0.05)
	var bob_y := absf(sin(bob_phase)) * (-0.9 if is_moving else -0.35)
	spr.flip_h = false
	spr.scale = Vector2(absf(spr.scale.x), absf(spr.scale.y))
	match facing:
		"right":
			pivot.position = Vector2(5.5, -3.0 + bob_y)
			pivot.rotation = 0.52 + sway
			pivot.z_index = 2
		"left":
			pivot.position = Vector2(-5.5, -3.0 + bob_y)
			pivot.rotation = -2.10 - sway
			pivot.z_index = 2
		"up":
			pivot.position = Vector2(5.0, -5.0 + bob_y)
			pivot.rotation = -0.35 + sway
			pivot.z_index = -1
		_:
			pivot.position = Vector2(5.5, -2.0 + bob_y)
			pivot.rotation = 1.18 + sway
			pivot.z_index = 2


static func update_player_swing_pose(
	pivot: Node2D,
	dir: Vector2,
	progress: float,
	sweep_rad: float = 2.45
) -> void:
	if pivot == null:
		return
	var p := clampf(progress, 0.0, 1.0)
	var base_angle := dir.angle() + (PI * 0.25)  # Kompensasi orientasi sprite 45° ke kanan-atas
	var half_sweep := sweep_rad * 0.5
	var offset_ang: float
	if p < 0.18:
		# Fase 1: Wind-up singkat (tarik ke belakang)
		var t := p / 0.18
		offset_ang = lerpf(-half_sweep * 0.65, -half_sweep * 1.15, t)
	elif p < 0.72:
		# Fase 2: Tebasan cepat (ease-out cubic)
		var t := (p - 0.18) / 0.54
		var eased := 1.0 - pow(1.0 - t, 3.0)
		offset_ang = lerpf(-half_sweep * 1.15, half_sweep * 1.12, eased)
	else:
		# Fase 3: Follow-through settle
		var t := (p - 0.72) / 0.28
		offset_ang = lerpf(half_sweep * 1.12, half_sweep * 0.85, t)

	var reach := 7.0 if p >= 0.18 and p <= 0.78 else 5.5
	pivot.position = Vector2(0.0, -3.5) + (dir.normalized() * reach)
	pivot.rotation = base_angle + offset_ang
	pivot.z_index = -1 if dir.y < -0.5 else 3


static func update_enemy_weapon_pose(
	pivot: Node2D,
	mode: String,
	facing_left: bool,
	aim_dir: Vector2,
	phase: float,
	body_offset_y: float = -6.0,
	hand_reach: float = 9.0
) -> void:
	if pivot == null:
		return
	var side := -1.0 if facing_left else 1.0
	var dir := aim_dir.normalized() if aim_dir.length_squared() > 0.01 else Vector2(side, 0.0)
	var base_ang := dir.angle() + (PI * 0.25)

	match mode:
		"windup_slash":
			var t := clampf(phase, 0.0, 1.0)
			var pull := lerpf(-0.9, -1.65, t) * side
			pivot.position = Vector2(side * (hand_reach * 0.7), body_offset_y - 2.0 - t * 3.0)
			pivot.rotation = base_ang + pull
			pivot.z_index = 3
		"swing_slash":
			var t := clampf(phase, 0.0, 1.0)
			var eased := 1.0 - pow(1.0 - t, 3.0)
			var ang := lerpf(-1.65, 1.55, eased) * side
			pivot.position = Vector2(0.0, body_offset_y) + dir * (hand_reach * 1.05)
			pivot.rotation = base_ang + ang
			pivot.z_index = 4
		"windup_smash":
			var t := clampf(phase, 0.0, 1.0)
			pivot.position = Vector2(side * (hand_reach * 0.45), body_offset_y - 5.0 - t * 6.0)
			pivot.rotation = lerpf(-0.4, -1.45, t) * side - 0.3
			pivot.z_index = 3
		"strike_smash":
			var t := clampf(phase, 0.0, 1.0)
			var eased := 1.0 - pow(1.0 - t, 3.0)
			pivot.position = Vector2(0.0, body_offset_y + lerpf(-6.0, 4.0, eased)) + dir * (hand_reach * 1.15)
			pivot.rotation = lerpf(-1.45, 1.35, eased) * side + 0.55
			pivot.z_index = 4
		"aim_ranged":
			var t := clampf(phase, 0.0, 1.0)
			var recoil := -2.5 * t
			pivot.position = Vector2(0.0, body_offset_y - 1.0) + dir * (hand_reach + recoil)
			pivot.rotation = dir.angle() + (PI * 0.25)
			pivot.z_index = 3
		"fire_ranged":
			var t := clampf(phase, 0.0, 1.0)
			var kick := lerpf(-3.5, 1.0, t)
			pivot.position = Vector2(0.0, body_offset_y - 1.0) + dir * (hand_reach + kick)
			pivot.rotation = dir.angle() + (PI * 0.25)
			pivot.z_index = 3
		_:
			var sway := sin(phase) * 0.12
			pivot.position = Vector2(side * hand_reach, body_offset_y + 1.5 + sin(phase) * 0.8)
			pivot.rotation = (0.35 if not facing_left else -2.15) + sway
			pivot.z_index = 2
