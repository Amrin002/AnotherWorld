extends CharacterBody2D
class_name ActionEnemy

## Monster & Boss Real-Time Action RPG (AC-002 + AC-007) untuk Whispering Forest & Ancient Depths Lt.1-15.
## AI State Machine: IDLE/PATROL -> CHASE -> TELEGRAPH (zona bahaya tanah + wind-up senjata) -> ATTACK (gaya unik: slime_ram / claw_swipe / weapon_slash / heavy_smash / ranged_shot) -> HURT -> DEAD/RESPAWN.

signal hp_changed(current_hp: int, max_hp: int)
signal defeated(enemy: ActionEnemy)
signal boss_phase_changed(new_phase: int)

enum AIState { IDLE, PATROL, CHASE, TELEGRAPH, ATTACK, HURT, DEAD }

const MONSTER_CATALOG: Dictionary = {
	"forest_slime": {
		"name": "Forest Slime",
		"hp": 55,
		"atk": 9,
		"def": 2,
		"speed": 34.0,
		"aggro": 108.0,
		"range": 28.0,
		"hit_radius": 11.0,
		"exp": 18,
		"gold": 12,
		"sprite": "res://assets/sprites/custom/mobs/green_slime.png",
		"scale": 0.095,
		"tint": Color.WHITE,
		"is_boss": false,
		"telegraph_sec": 0.44,
		"attack_cd": 0.95,
		"kb_resist": 1.0,
		"attack_style": "slime_ram",
		"weapon": "",
		"weapon_scale": 0.85,
		"vfx_color": Color(0.46, 0.96, 0.44, 0.90),
	},
	"shadow_wolf": {
		"name": "Shadow Wolf",
		"hp": 80,
		"atk": 14,
		"def": 3,
		"speed": 54.0,
		"aggro": 128.0,
		"range": 25.0,
		"hit_radius": 12.0,
		"exp": 30,
		"gold": 20,
		"sprite": "res://assets/sprites/custom/mobs/goblin_warrior.png",
		"scale": 0.105,
		"tint": Color.WHITE,
		"is_boss": false,
		"telegraph_sec": 0.38,
		"attack_cd": 0.85,
		"kb_resist": 0.9,
		"attack_style": "claw_swipe",
		"weapon": "",
		"weapon_scale": 0.82,
		"vfx_color": Color(1.0, 0.36, 0.30, 0.92),
	},
	"goblin_archer": {
		"name": "Goblin Archer",
		"hp": 96,
		"atk": 14,
		"def": 4,
		"speed": 42.0,
		"aggro": 155.0,
		"range": 96.0,
		"hit_radius": 11.5,
		"exp": 42,
		"gold": 26,
		"sprite": "res://assets/sprites/custom/mobs/goblin_archer.png",
		"scale": 0.105,
		"tint": Color.WHITE,
		"is_boss": false,
		"telegraph_sec": 0.48,
		"attack_cd": 1.25,
		"kb_resist": 0.95,
		"attack_style": "ranged_shot",
		"weapon": "",
		"weapon_scale": 0.85,
		"projectile_kind": "arrow",
		"vfx_color": Color(1.0, 0.84, 0.44, 0.92),
	},
	"blue_slime": {
		"name": "Aqua Slime",
		"hp": 82,
		"atk": 12,
		"def": 4,
		"speed": 39.0,
		"aggro": 118.0,
		"range": 30.0,
		"hit_radius": 11.5,
		"exp": 32,
		"gold": 20,
		"sprite": "res://assets/sprites/custom/mobs/blue_slime.png",
		"scale": 0.102,
		"tint": Color.WHITE,
		"is_boss": false,
		"telegraph_sec": 0.42,
		"attack_cd": 0.92,
		"kb_resist": 0.95,
		"attack_style": "slime_ram",
		"weapon": "",
		"weapon_scale": 0.85,
		"vfx_color": Color(0.38, 0.86, 1.0, 0.92),
	},
	"fire_slime": {
		"name": "Ember Slime",
		"hp": 150,
		"atk": 22,
		"def": 7,
		"speed": 44.0,
		"aggro": 148.0,
		"range": 34.0,
		"hit_radius": 12.5,
		"exp": 78,
		"gold": 48,
		"sprite": "res://assets/sprites/custom/mobs/fire_slime.png",
		"scale": 0.115,
		"tint": Color.WHITE,
		"is_boss": false,
		"telegraph_sec": 0.42,
		"attack_cd": 0.95,
		"kb_resist": 0.85,
		"attack_style": "slime_ram",
		"weapon": "",
		"weapon_scale": 0.88,
		"projectile_kind": "magic_orb",
		"bonus_projectile": true,
		"vfx_color": Color(1.0, 0.46, 0.16, 0.94),
	},
	"goblin_shaman": {
		"name": "Goblin Shaman",
		"hp": 155,
		"atk": 24,
		"def": 7,
		"speed": 44.0,
		"aggro": 175.0,
		"range": 104.0,
		"hit_radius": 12.5,
		"exp": 95,
		"gold": 58,
		"sprite": "res://assets/sprites/custom/mobs/goblin_shaman.png",
		"scale": 0.118,
		"tint": Color.WHITE,
		"is_boss": false,
		"telegraph_sec": 0.48,
		"attack_cd": 1.18,
		"kb_resist": 0.86,
		"attack_style": "ranged_shot",
		"weapon": "",
		"weapon_scale": 0.95,
		"projectile_kind": "magic_orb",
		"vfx_color": Color(0.74, 0.42, 1.0, 0.94),
	},
	"cave_golem": {
		"name": "Cave Golem",
		"hp": 140,
		"atk": 18,
		"def": 6,
		"speed": 32.0,
		"aggro": 155.0,
		"range": 30.0,
		"hit_radius": 14.0,
		"exp": 55,
		"gold": 35,
		"sprite": "res://assets/sprites/custom/mobs/armored_minotaur.png",
		"scale": 0.145,
		"tint": Color.WHITE,
		"is_boss": false,
		"telegraph_sec": 0.54,
		"attack_cd": 1.10,
		"kb_resist": 0.65,
		"attack_style": "heavy_smash",
		"weapon": "",
		"weapon_scale": 1.08,
		"vfx_color": Color(0.95, 0.72, 0.40, 0.90),
	},
	"ancient_guardian": {
		"name": "Ancient Guardian",
		"hp": 320,
		"atk": 24,
		"def": 8,
		"speed": 42.0,
		"aggro": 240.0,
		"range": 36.0,
		"hit_radius": 18.0,
		"exp": 180,
		"gold": 120,
		"sprite": "res://assets/sprites/custom/mobs/dark_minotaur.png",
		"scale": 0.195,
		"tint": Color.WHITE,
		"is_boss": true,
		"telegraph_sec": 0.56,
		"attack_cd": 1.05,
		"kb_resist": 0.42,
		"attack_style": "heavy_smash",
		"weapon": "stone_club",
		"weapon_scale": 1.42,
		"vfx_color": Color(1.0, 0.58, 0.28, 0.92),
	},
	"crystal_spider": {
		"name": "Crystal Spider",
		"hp": 190,
		"atk": 24,
		"def": 7,
		"speed": 50.0,
		"aggro": 165.0,
		"range": 26.0,
		"hit_radius": 14.0,
		"exp": 85,
		"gold": 55,
		"sprite": "res://assets/sprites/custom/mobs/blue_slime.png",
		"scale": 0.15,
		"tint": Color(0.76, 0.94, 1.0),
		"is_boss": false,
		"telegraph_sec": 0.42,
		"attack_cd": 0.85,
		"kb_resist": 0.78,
		"attack_style": "claw_swipe",
		"weapon": "",
		"weapon_scale": 0.9,
		"vfx_color": Color(0.42, 0.92, 1.0, 0.92),
	},
	"obsidian_knight": {
		"name": "Obsidian Knight",
		"hp": 520,
		"atk": 34,
		"def": 11,
		"speed": 46.0,
		"aggro": 250.0,
		"range": 38.0,
		"hit_radius": 19.0,
		"exp": 320,
		"gold": 220,
		"sprite": "res://assets/sprites/custom/mobs/armored_minotaur.png",
		"scale": 0.205,
		"tint": Color(0.64, 0.64, 0.88),
		"is_boss": true,
		"telegraph_sec": 0.52,
		"attack_cd": 0.95,
		"kb_resist": 0.35,
		"attack_style": "weapon_slash",
		"weapon": "",
		"weapon_scale": 1.48,
		"vfx_color": Color(0.78, 0.44, 1.0, 0.94),
	},
	"void_stalker": {
		"name": "Void Stalker",
		"hp": 260,
		"atk": 32,
		"def": 9,
		"speed": 52.0,
		"aggro": 185.0,
		"range": 102.0,
		"hit_radius": 14.0,
		"exp": 130,
		"gold": 85,
		"sprite": "res://assets/sprites/custom/mobs/goblin_shaman.png",
		"scale": 0.15,
		"tint": Color(0.78, 0.58, 1.0),
		"is_boss": false,
		"telegraph_sec": 0.46,
		"attack_cd": 1.05,
		"kb_resist": 0.72,
		"attack_style": "ranged_shot",
		"weapon": "",
		"weapon_scale": 1.04,
		"projectile_kind": "magic_orb",
		"vfx_color": Color(0.78, 0.42, 1.0, 0.94),
	},
	"abyssal_overlord": {
		"name": "Abyssal Overlord",
		"hp": 780,
		"atk": 46,
		"def": 14,
		"speed": 50.0,
		"aggro": 260.0,
		"range": 42.0,
		"hit_radius": 20.0,
		"exp": 600,
		"gold": 450,
		"sprite": "res://assets/sprites/custom/mobs/dark_minotaur.png",
		"scale": 0.22,
		"tint": Color(1.0, 0.48, 0.62),
		"is_boss": true,
		"telegraph_sec": 0.52,
		"attack_cd": 0.90,
		"kb_resist": 0.28,
		"attack_style": "weapon_slash",
		"weapon": "abyssal_scythe",
		"weapon_scale": 1.56,
		"bonus_projectile": true,
		"vfx_color": Color(1.0, 0.24, 0.44, 0.95),
	},
}

var mob_id: String = ""
var monster_code: String = "forest_slime"
var display_name: String = "Forest Slime"
var is_boss: bool = false
var is_elite: bool = false
var dungeon_floor: int = 0
var boss_phase: int = 1
var is_enraged: bool = false
var max_hp: int = 55
var current_hp: int = 55
var attack_power: int = 9
var defense: int = 2
var move_speed: float = 34.0
var aggro_range: float = 108.0
var attack_range: float = 28.0
var hit_radius: float = 12.0
var exp_reward: int = 18
var gold_reward: int = 12
var respawn_seconds: float = 14.0
var leash_radius: float = 90.0
var home_position: Vector2 = Vector2.ZERO
var attack_style: String = "slime_ram"

var _base_tint: Color = Color.WHITE
var _base_scale: Vector2 = Vector2(0.1, 0.1)
var _telegraph_sec: float = 0.44
var _attack_cd_duration: float = 0.95
var _kb_resist: float = 1.0
var _weapon_code: String = ""
var _weapon_scale: float = 0.9
var _projectile_kind: String = "magic_orb"
var _bonus_projectile: bool = false
var _vfx_color: Color = Color(1.0, 0.45, 0.35, 0.9)

var _state: int = AIState.IDLE
var _state_timer: float = 0.0
var _attack_duration: float = 0.24
var _attack_cooldown: float = 0.0
var _patrol_target: Vector2 = Vector2.ZERO
var _attack_dir: Vector2 = Vector2.DOWN
var _attack_hit_applied: bool = false
var _attack_vfx_spawned: bool = false
var _knockback_velocity: Vector2 = Vector2.ZERO
var _hit_flash_timer: float = 0.0
var _bob_phase: float = 0.0

var _sprite: Sprite2D = null
var _shadow: Polygon2D = null
var _aura_ring: Polygon2D = null
var _collider: CollisionShape2D = null
var _name_label: Label = null
var _hp_bg: ColorRect = null
var _hp_fill: ColorRect = null
var _warn_label: Label = null
var _weapon_pivot: Node2D = null
var _weapon_sprite: Sprite2D = null
var _telegraph_node: Polygon2D = null
var _pending_kill_confirm_timer: float = 0.0


static func spawn_enemy(
	parent_node: Node,
	code: String,
	spawn_pos: Vector2,
	respawn_sec: float = 14.0,
	leash_rad: float = 90.0,
	net_mob_id: String = "",
	floor_num: int = 0,
	elite: bool = false
) -> ActionEnemy:
	var enemy := ActionEnemy.new()
	enemy.mob_id = net_mob_id
	enemy.monster_code = code
	enemy.dungeon_floor = floor_num
	enemy.is_elite = elite
	enemy.position = spawn_pos
	enemy.home_position = spawn_pos
	enemy.respawn_seconds = respawn_sec
	enemy.leash_radius = leash_rad
	parent_node.add_child(enemy)
	return enemy


func _ready() -> void:
	add_to_group("action_enemies")
	if home_position == Vector2.ZERO:
		home_position = position
	_bob_phase = randf() * TAU
	_apply_catalog_stats()
	_build_visuals()
	_state = AIState.IDLE
	_state_timer = randf_range(0.6, 1.8)
	hp_changed.emit(current_hp, max_hp)


func _apply_catalog_stats() -> void:
	var cfg: Dictionary = MONSTER_CATALOG.get(monster_code, MONSTER_CATALOG["forest_slime"])
	display_name = str(cfg["name"])
	max_hp = int(cfg["hp"])
	attack_power = int(cfg["atk"])
	defense = int(cfg["def"])
	move_speed = float(cfg["speed"])
	aggro_range = float(cfg["aggro"])
	attack_range = float(cfg["range"])
	hit_radius = float(cfg["hit_radius"])
	exp_reward = int(cfg["exp"])
	gold_reward = int(cfg["gold"])
	is_boss = bool(cfg["is_boss"])
	if is_boss:
		is_elite = false
	_base_tint = cfg["tint"]
	var s := float(cfg["scale"])
	_telegraph_sec = float(cfg["telegraph_sec"])
	_attack_cd_duration = float(cfg["attack_cd"])
	_kb_resist = float(cfg["kb_resist"])
	attack_style = str(cfg.get("attack_style", "slime_ram"))
	_weapon_code = str(cfg.get("weapon", ""))
	_weapon_scale = float(cfg.get("weapon_scale", 0.9))
	_projectile_kind = str(cfg.get("projectile_kind", "magic_orb"))
	_bonus_projectile = bool(cfg.get("bonus_projectile", false))
	_vfx_color = cfg.get("vfx_color", Color(1.0, 0.45, 0.35, 0.9))

	# AC-009: Scaling kesulitan progresif lantai dungeon & varian Elite
	var depth_mult := 1.0 if (is_boss or dungeon_floor <= 1) else (1.0 + float(mini(15, dungeon_floor) - 1) * 0.05)
	var hp_mult := depth_mult * (1.40 if is_elite else 1.0)
	var atk_mult := (1.0 + (depth_mult - 1.0) * 0.65) * (1.25 if is_elite else 1.0)
	var def_mult := (1.0 + (depth_mult - 1.0) * 0.50) * (1.20 if is_elite else 1.0)
	var rew_mult := (1.0 + (depth_mult - 1.0) * 0.70) * (1.50 if is_elite else 1.0)

	max_hp = maxi(10, int(round(float(max_hp) * hp_mult)))
	current_hp = max_hp
	attack_power = maxi(4, int(round(float(attack_power) * atk_mult)))
	defense = maxi(1, int(round(float(defense) * def_mult)))
	exp_reward = maxi(10, int(round(float(exp_reward) * rew_mult)))
	gold_reward = maxi(5, int(round(float(gold_reward) * rew_mult)))
	if is_elite:
		display_name = "[ELITE] %s" % display_name
		s *= 1.14
		move_speed *= 1.08
		_kb_resist *= 0.78
		_base_tint = _base_tint.lerp(Color(1.0, 0.88, 0.54), 0.25)
	_base_scale = Vector2(s, s)


func _build_visuals() -> void:
	name = "ActionEnemy_%s_%d" % [monster_code, get_instance_id() % 1000]

	# Zona bahaya tanah saat telegraph (AC-007)
	_telegraph_node = Polygon2D.new()
	_telegraph_node.name = "TelegraphZone"
	_telegraph_node.z_index = -1
	_telegraph_node.visible = false
	add_child(_telegraph_node)

	# Bayangan kaki lembut
	_shadow = Polygon2D.new()
	_shadow.color = Color(0.0, 0.0, 0.0, 0.30)
	var pts := PackedVector2Array()
	var rx := 13.0 if is_boss else 8.5
	var ry := 4.8 if is_boss else 3.2
	for i in range(10):
		var a := float(i) * TAU / 10.0
		pts.append(Vector2(cos(a) * rx, sin(a) * ry))
	_shadow.polygon = pts
	_shadow.position = Vector2(0, 6 if is_boss else 4)
	_shadow.z_index = -1
	add_child(_shadow)

	# Cincin aura Elite (emas) atau Boss Phase 2 Enrage (merah menyala)
	_aura_ring = Polygon2D.new()
	var aura_pts := PackedVector2Array()
	var arx := 18.0 if is_boss else 13.0
	var ary := 8.5 if is_boss else 6.0
	for i in range(16):
		var aa := float(i) * TAU / 16.0
		aura_pts.append(Vector2(cos(aa) * arx, sin(aa) * ary))
	_aura_ring.polygon = aura_pts
	_aura_ring.position = Vector2(0, 5 if is_boss else 3)
	_aura_ring.z_index = -1
	_aura_ring.color = Color(1.0, 0.80, 0.24, 0.34) if is_elite else Color(1.0, 0.22, 0.30, 0.42)
	_aura_ring.visible = is_elite
	add_child(_aura_ring)

	# Collider tubuh (kaki)
	_collider = CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 10.5 if is_boss else 7.0
	_collider.shape = shape
	_collider.position = Vector2(0, 2)
	add_child(_collider)

	# Sprite monster/boss
	var cfg: Dictionary = MONSTER_CATALOG.get(monster_code, MONSTER_CATALOG["forest_slime"])
	var tex_path := str(cfg["sprite"])
	_sprite = Sprite2D.new()
	if ResourceLoader.exists(tex_path):
		_sprite.texture = load(tex_path)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.scale = _base_scale
	_sprite.position = Vector2(0, -10 if is_boss else -5)
	_sprite.modulate = _base_tint
	add_child(_sprite)

	# Senjata pixel-art milik musuh jika monster bersenjata (AC-007)
	if not _weapon_code.is_empty():
		var rig := WeaponVisualHelper.create_weapon_rig(self, _weapon_code, _weapon_scale)
		_weapon_pivot = rig["pivot"] as Node2D
		_weapon_sprite = rig["sprite"] as Sprite2D

	# Label nama ber-outline
	var top_y := -34.0 if is_boss else -23.0
	_name_label = Label.new()
	_name_label.text = display_name
	_name_label.position = Vector2(-54, top_y - 11.0)
	_name_label.size = Vector2(108, 12)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.add_theme_font_size_override("font_size", 7)
	var name_col := Color(1.0, 0.84, 0.56) if is_boss else (Color(1.0, 0.88, 0.36) if is_elite else Color(1.0, 0.94, 0.88))
	_name_label.add_theme_color_override("font_color", name_col)
	_name_label.add_theme_color_override("font_outline_color", Color(0.06, 0.04, 0.08))
	_name_label.add_theme_constant_override("outline_size", 2)
	add_child(_name_label)

	# Mini HP bar di atas monster reguler (Boss memakai Boss HP Banner di HUD)
	if not is_boss:
		_hp_bg = ColorRect.new()
		_hp_bg.color = Color(0.08, 0.09, 0.12, 0.92)
		_hp_bg.position = Vector2(-13, top_y)
		_hp_bg.size = Vector2(26, 4)
		add_child(_hp_bg)

		_hp_fill = ColorRect.new()
		_hp_fill.color = Color(0.90, 0.24, 0.26)
		_hp_fill.position = Vector2(1, 1)
		_hp_fill.size = Vector2(24, 2)
		_hp_bg.add_child(_hp_fill)

	# Tanda peringatan '!' saat telegraph menyerang
	_warn_label = Label.new()
	_warn_label.text = "!"
	_warn_label.position = Vector2(-8, top_y - 22.0)
	_warn_label.size = Vector2(16, 14)
	_warn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_warn_label.add_theme_font_size_override("font_size", 10)
	_warn_label.add_theme_color_override("font_color", Color(1.0, 0.34, 0.22))
	_warn_label.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.05))
	_warn_label.add_theme_constant_override("outline_size", 2)
	_warn_label.visible = false
	add_child(_warn_label)


func is_alive() -> bool:
	return _state != AIState.DEAD


func _physics_process(delta: float) -> void:
	if _state == AIState.DEAD:
		if respawn_seconds > 0.0:
			_state_timer -= delta
			if _state_timer <= 0.0:
				_respawn()
		return

	if _attack_cooldown > 0.0:
		_attack_cooldown = maxf(0.0, _attack_cooldown - delta)

	if _hit_flash_timer > 0.0:
		_hit_flash_timer = maxf(0.0, _hit_flash_timer - delta)
		if _hit_flash_timer <= 0.0 and _state != AIState.TELEGRAPH and _sprite != null:
			_sprite.modulate = _base_tint

	if _pending_kill_confirm_timer > 0.0:
		_pending_kill_confirm_timer = maxf(0.0, _pending_kill_confirm_timer - delta)
		if _pending_kill_confirm_timer <= 0.0 and current_hp <= 1:
			if GameState.is_ws_connected and not mob_id.is_empty():
				var sync_floor := dungeon_floor if GameState.current_region == "ancient_depths" else 0
				NetworkManager.send_request_mobs_sync(GameState.current_region, sync_floor)
			else:
				current_hp = 0
				_die()
				return

	var target := _find_local_player()

	match _state:
		AIState.IDLE:
			velocity = Vector2.ZERO
			_state_timer -= delta
			if _can_aggro(target):
				_state = AIState.CHASE
			elif _state_timer <= 0.0:
				_pick_patrol_target()
				_state = AIState.PATROL
				_state_timer = randf_range(1.6, 3.0)

		AIState.PATROL:
			if _can_aggro(target):
				_state = AIState.CHASE
			else:
				var to_pt := _patrol_target - position
				if to_pt.length() <= 6.0 or _state_timer <= 0.0:
					_state = AIState.IDLE
					_state_timer = randf_range(1.0, 2.2)
					velocity = Vector2.ZERO
				else:
					velocity = to_pt.normalized() * (move_speed * 0.55)
					_state_timer -= delta
					_face_x(velocity.x)

		AIState.CHASE:
			if not _can_aggro(target):
				_state = AIState.IDLE
				_state_timer = 0.8
				velocity = Vector2.ZERO
			else:
				var to_player := target.global_position - global_position
				var dist := to_player.length()
				if dist <= attack_range and _attack_cooldown <= 0.0:
					_begin_telegraph(to_player.normalized())
				elif attack_style == "ranged_shot" and dist < attack_range * 0.48:
					# Musuh jarak jauh mundur sedikit jika pemain terlalu menempel
					velocity = -to_player.normalized() * (move_speed * 0.65)
					_face_x(to_player.x)
				elif dist > attack_range * 0.78:
					velocity = to_player.normalized() * move_speed
					_face_x(velocity.x)
				else:
					velocity = Vector2.ZERO
					_face_x(to_player.x)

		AIState.TELEGRAPH:
			velocity = Vector2.ZERO
			_state_timer -= delta
			var tele_progress := 1.0 - clampf(_state_timer / maxf(0.05, _telegraph_sec), 0.0, 1.0)
			if _sprite != null:
				var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.04)
				_sprite.modulate = _base_tint.lerp(Color(1.0, 0.36, 0.24), 0.38 + pulse * 0.42)
			_update_telegraph_visual(tele_progress)
			if _state_timer <= 0.0:
				_begin_attack_strike()

		AIState.ATTACK:
			_state_timer -= delta
			var atk_progress := 1.0 - clampf(_state_timer / maxf(0.05, _attack_duration), 0.0, 1.0)
			_step_attack_motion_and_hit(atk_progress, target)
			if _state_timer <= 0.0:
				_finish_attack_state()

		AIState.HURT:
			_state_timer -= delta
			velocity = _knockback_velocity
			_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, 560.0 * delta)
			if _state_timer <= 0.0:
				if _sprite != null:
					_sprite.modulate = _base_tint
					_sprite.rotation = 0.0
				_state = AIState.CHASE

	move_and_slide()
	_animate_body_and_weapon(delta)


func _find_local_player() -> Node2D:
	var players := get_tree().get_nodes_in_group("local_player")
	if not players.is_empty() and is_instance_valid(players[0]) and players[0] is Node2D:
		return players[0] as Node2D
	return null


func _can_aggro(target: Node2D) -> bool:
	if target == null or not is_instance_valid(target) or GameState.action_downed:
		return false
	var dist_player := global_position.distance_to(target.global_position)
	if dist_player > aggro_range:
		return false
	if not is_boss and position.distance_to(home_position) > leash_radius + 45.0:
		return false
	return true


func _pick_patrol_target() -> void:
	var angle := randf() * TAU
	var radius := randf_range(16.0, minf(48.0, leash_radius * 0.65))
	_patrol_target = home_position + Vector2(cos(angle) * radius, sin(angle) * radius)


func _face_x(vx: float) -> void:
	if _sprite != null and absf(vx) > 2.0:
		_sprite.flip_h = vx < 0.0


func _begin_telegraph(dir: Vector2) -> void:
	_state = AIState.TELEGRAPH
	_state_timer = _telegraph_sec
	_attack_dir = dir if dir.length_squared() > 0.01 else Vector2.DOWN
	_attack_hit_applied = false
	_attack_vfx_spawned = false
	_face_x(_attack_dir.x)
	if _warn_label != null:
		_warn_label.visible = true
	_setup_telegraph_shape()


func _setup_telegraph_shape() -> void:
	if _telegraph_node == null:
		return
	_telegraph_node.visible = true
	_telegraph_node.position = Vector2(0, 2)
	_telegraph_node.rotation = _attack_dir.angle()
	var pts := PackedVector2Array()
	match attack_style:
		"heavy_smash":
			_telegraph_node.rotation = 0.0
			var rad := 36.0 if is_boss else 27.0
			for i in range(16):
				var a := float(i) * TAU / 16.0
				pts.append(Vector2(cos(a) * rad, sin(a) * rad * 0.72))
			_telegraph_node.position = (_attack_dir * 12.0) + Vector2(0, 3)
		"slime_ram":
			var len_x := attack_range + 14.0
			pts = PackedVector2Array([
				Vector2(0, -6),
				Vector2(len_x - 6, -6),
				Vector2(len_x, 0),
				Vector2(len_x - 6, 6),
				Vector2(0, 6),
			])
		"ranged_shot":
			var aim_len := minf(attack_range + 16.0, 110.0)
			pts = PackedVector2Array([
				Vector2(4, -1.6),
				Vector2(aim_len, -1.6),
				Vector2(aim_len, 1.6),
				Vector2(4, 1.6),
			])
		_:
			# Fan/arc untuk claw_swipe dan weapon_slash
			var reach := attack_range + (12.0 if is_boss else 6.0)
			pts.append(Vector2.ZERO)
			var half_fan := 0.85 if attack_style == "weapon_slash" else 0.68
			for i in range(9):
				var a := lerpf(-half_fan, half_fan, float(i) / 8.0)
				pts.append(Vector2(cos(a) * reach, sin(a) * reach))
	_telegraph_node.polygon = pts
	_telegraph_node.color = Color(1.0, 0.24, 0.18, 0.22)


func _update_telegraph_visual(progress: float) -> void:
	if _telegraph_node == null or not _telegraph_node.visible:
		return
	var alpha := lerpf(0.18, 0.50, progress)
	_telegraph_node.color = Color(1.0, 0.24, 0.18, alpha)
	var s := lerpf(0.86, 1.04, progress)
	_telegraph_node.scale = Vector2(s, s)


func _hide_telegraph() -> void:
	if _telegraph_node != null:
		_telegraph_node.visible = false
	if _warn_label != null:
		_warn_label.visible = false


func _begin_attack_strike() -> void:
	_state = AIState.ATTACK
	_hide_telegraph()
	match attack_style:
		"slime_ram":
			_attack_duration = 0.26
		"heavy_smash":
			_attack_duration = 0.30
		"weapon_slash":
			_attack_duration = 0.26
		"ranged_shot":
			_attack_duration = 0.22
		_:
			_attack_duration = 0.22
	_state_timer = _attack_duration
	_attack_vfx_spawned = false
	_attack_hit_applied = false
	if _sprite != null:
		_sprite.modulate = Color(1.0, 0.86, 0.72)


func _step_attack_motion_and_hit(progress: float, target: Node2D) -> void:
	match attack_style:
		"slime_ram":
			# Slime meluncur cepat sambil memantul seperti tabrakan kenyal
			var boost := 2.65 if progress < 0.7 else 0.75
			velocity = _attack_dir * (move_speed * boost)
			if not _attack_vfx_spawned and progress >= 0.08:
				_attack_vfx_spawned = true
				_spawn_slime_ram_vfx()
				if AudioManager.has_method("play_named_sfx"):
					AudioManager.play_named_sfx("slime_bounce")
				if _bonus_projectile:
					_fire_enemy_projectile(int(round(float(attack_power) * 0.78)))
			if not _attack_hit_applied and progress >= 0.12 and target != null and is_instance_valid(target):
				if global_position.distance_to(target.global_position) <= (hit_radius + 14.0):
					_deal_damage_to_player(target)

		"claw_swipe":
			# Loncat singkat lalu cakar 3 goresan di depan monster
			velocity = _attack_dir * (move_speed * (1.75 if progress < 0.45 else 0.25))
			if not _attack_vfx_spawned and progress >= 0.18:
				_attack_vfx_spawned = true
				_spawn_claw_vfx()
				if AudioManager.has_method("play_named_sfx"):
					AudioManager.play_named_sfx("claw")
			if not _attack_hit_applied and progress >= 0.20 and progress <= 0.72:
				_try_hit_cone(target, attack_range + 10.0, 0.20)

		"weapon_slash":
			# Langkah mantap + ayunan tebasan senjata lebar
			velocity = _attack_dir * (move_speed * (1.25 if progress < 0.45 else 0.15))
			if not _attack_vfx_spawned and progress >= 0.18:
				_attack_vfx_spawned = true
				_spawn_weapon_slash_vfx()
				if AudioManager.has_method("play_named_sfx"):
					AudioManager.play_named_sfx("slash")
				if is_enraged:
					_fire_enemy_projectile_fan(int(round(float(attack_power) * 0.78)))
				elif _bonus_projectile:
					_fire_enemy_projectile(int(round(float(attack_power) * 0.8)))
			if not _attack_hit_applied and progress >= 0.22 and progress <= 0.75:
				_try_hit_cone(target, attack_range + (14.0 if is_boss else 9.0), -0.05)

		"heavy_smash":
			# Berhenti di tempat dan menghantam tanah (AoE shockwave + Phase 2 radial burst)
			velocity = _attack_dir * (move_speed * 0.45 if progress < 0.25 else 0.0)
			if not _attack_vfx_spawned and progress >= 0.34:
				_attack_vfx_spawned = true
				_spawn_heavy_smash_vfx()
				if AudioManager.has_method("play_named_sfx"):
					AudioManager.play_named_sfx("heavy_slam")
				if is_enraged:
					_fire_enemy_projectile_fan(int(round(float(attack_power) * 0.72)))
			if not _attack_hit_applied and progress >= 0.36 and progress <= 0.72 and target != null and is_instance_valid(target):
				var slam_center := global_position + (_attack_dir * 12.0)
				var aoe_rad := (44.0 if is_enraged else 39.0) if is_boss else 29.0
				if slam_center.distance_to(target.global_position) <= aoe_rad:
					_deal_damage_to_player(target)

		"ranged_shot":
			velocity = Vector2.ZERO
			if not _attack_vfx_spawned and progress >= 0.20:
				_attack_vfx_spawned = true
				if is_elite:
					_fire_enemy_projectile_fan(int(round(float(attack_power) * 0.85)), 2)
				else:
					_fire_enemy_projectile(attack_power)
				if AudioManager.has_method("play_named_sfx"):
					AudioManager.play_named_sfx("magic_cast" if _projectile_kind == "magic_orb" else "slash")
				_attack_hit_applied = true


func _try_hit_cone(target: Node2D, reach: float, min_dot: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	var to_p := target.global_position - global_position
	var dist := to_p.length()
	if dist <= reach and (dist <= 13.0 or to_p.normalized().dot(_attack_dir) >= min_dot):
		_deal_damage_to_player(target)


func _deal_damage_to_player(target: Node2D) -> void:
	if target != null and is_instance_valid(target) and target.has_method("take_damage"):
		target.call("take_damage", attack_power, global_position, mob_id)
		_attack_hit_applied = true


func _fire_enemy_projectile(dmg: int, dir_override: Vector2 = Vector2.ZERO) -> void:
	var host := get_parent()
	if host == null:
		return
	var shot_dir := dir_override if dir_override.length_squared() > 0.01 else _attack_dir
	var spawn_pt := position + (shot_dir * 12.0) + Vector2(0, -6)
	var spd := 142.0 if _projectile_kind == "arrow" else 124.0
	EnemyProjectile.spawn_projectile(host, spawn_pt, shot_dir, dmg, mob_id, _projectile_kind, _vfx_color, spd)


func _fire_enemy_projectile_fan(dmg: int, count: int = 3) -> void:
	var spread := 0.34 if count == 3 else 0.22
	if count == 2:
		_fire_enemy_projectile(dmg, _attack_dir.rotated(-spread * 0.5))
		_fire_enemy_projectile(dmg, _attack_dir.rotated(spread * 0.5))
		return
	for offset in [-1.0, 0.0, 1.0]:
		_fire_enemy_projectile(dmg, _attack_dir.rotated(offset * spread))


func _finish_attack_state() -> void:
	_attack_cooldown = _attack_cd_duration
	_hide_telegraph()
	if _sprite != null:
		_sprite.modulate = _base_tint
		_sprite.rotation = 0.0
	_state = AIState.CHASE


func _spawn_claw_vfx() -> void:
	var host := get_parent()
	if host == null:
		return
	var root := Node2D.new()
	root.position = position + (_attack_dir * 15.0) + Vector2(0, -4)
	root.rotation = _attack_dir.angle()
	root.z_index = 5
	for idx in [-1, 0, 1]:
		var streak := Polygon2D.new()
		var y_off := float(idx) * 4.8
		streak.polygon = PackedVector2Array([
			Vector2(-8, y_off - 1.2),
			Vector2(2, y_off - 2.0),
			Vector2(11, y_off),
			Vector2(2, y_off + 1.4),
			Vector2(-8, y_off + 0.8),
		])
		streak.color = _vfx_color
		root.add_child(streak)
	host.add_child(root)
	root.scale = Vector2(0.55, 0.55)
	var tw := root.create_tween()
	tw.tween_property(root, "scale", Vector2(1.25, 1.18), 0.14)
	tw.parallel().tween_property(root, "modulate:a", 0.0, 0.20)
	tw.tween_callback(root.queue_free)


func _spawn_weapon_slash_vfx() -> void:
	var host := get_parent()
	if host == null:
		return
	var scale_mult := 1.48 if is_boss else 1.05
	var slash := Polygon2D.new()
	slash.polygon = PackedVector2Array([
		Vector2(-4, -15),
		Vector2(7, -12),
		Vector2(16, -4),
		Vector2(17, 4),
		Vector2(7, 12),
		Vector2(-4, 15),
		Vector2(5, 6),
		Vector2(8, 0),
		Vector2(5, -6),
	])
	slash.color = _vfx_color
	slash.position = position + (_attack_dir * (18.0 if is_boss else 14.0)) + Vector2(0, -4)
	slash.rotation = _attack_dir.angle()
	slash.scale = Vector2(0.70, 0.70) * scale_mult
	slash.z_index = 5
	host.add_child(slash)

	var tw := slash.create_tween()
	tw.tween_property(slash, "scale", Vector2(1.30, 1.24) * scale_mult, 0.16)
	tw.parallel().tween_property(slash, "modulate:a", 0.0, 0.22)
	tw.tween_callback(slash.queue_free)


func _spawn_heavy_smash_vfx() -> void:
	var host := get_parent()
	if host == null:
		return
	var center := position + (_attack_dir * 12.0) + Vector2(0, 2)
	var ring := Polygon2D.new()
	var pts := PackedVector2Array()
	var rad := 34.0 if is_boss else 24.0
	for i in range(16):
		var a := float(i) * TAU / 16.0
		pts.append(Vector2(cos(a) * rad, sin(a) * rad * 0.70))
	ring.polygon = pts
	ring.color = Color(_vfx_color.r, _vfx_color.g, _vfx_color.b, 0.62)
	ring.position = center
	ring.scale = Vector2(0.35, 0.35)
	ring.z_index = 3
	host.add_child(ring)

	var tw := ring.create_tween()
	tw.tween_property(ring, "scale", Vector2(1.18, 1.18), 0.22)
	tw.parallel().tween_property(ring, "modulate:a", 0.0, 0.26)
	tw.tween_callback(ring.queue_free)
	MapVisualHelper.spawn_pixel_burst(host, center, _vfx_color, 10 if is_boss else 7)


func _spawn_slime_ram_vfx() -> void:
	var host := get_parent()
	if host == null:
		return
	var splash := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in range(12):
		var a := float(i) * TAU / 12.0
		pts.append(Vector2(cos(a) * 12.0, sin(a) * 7.5))
	splash.polygon = pts
	splash.color = Color(_vfx_color.r, _vfx_color.g, _vfx_color.b, 0.58)
	splash.position = position + Vector2(0, 2)
	splash.scale = Vector2(0.45, 0.45)
	splash.z_index = 2
	host.add_child(splash)

	var tw := splash.create_tween()
	tw.tween_property(splash, "scale", Vector2(1.35, 1.25), 0.20)
	tw.parallel().tween_property(splash, "modulate:a", 0.0, 0.22)
	tw.tween_callback(splash.queue_free)
	MapVisualHelper.spawn_pixel_burst(host, position, _vfx_color, 5)


func _animate_body_and_weapon(delta: float) -> void:
	if _sprite == null:
		return
	var base_y := -10.0 if is_boss else -5.0
	var facing_left := _sprite.flip_h
	var body_y := -10.0 if is_boss else -5.0
	var hand_reach := 15.0 if is_boss else 9.0

	if _state == AIState.TELEGRAPH:
		var t := 1.0 - clampf(_state_timer / maxf(0.05, _telegraph_sec), 0.0, 1.0)
		if attack_style == "slime_ram":
			# Slime memipih lebar sebelum meluncur tabrak!
			_sprite.scale = Vector2(_base_scale.x * lerpf(1.0, 1.28, t), _base_scale.y * lerpf(1.0, 0.68, t))
			_sprite.position.y = base_y + lerpf(0.0, 3.0, t)
			_sprite.rotation = 0.0
		else:
			_sprite.scale = Vector2(_base_scale.x * (1.0 + t * 0.08), _base_scale.y * (1.0 - t * 0.08))
			_sprite.position.y = base_y - t * 1.5
			_sprite.rotation = (-0.14 if not facing_left else 0.14) * t
		if _weapon_pivot != null:
			var w_mode := "windup_slash"
			if attack_style == "heavy_smash":
				w_mode = "windup_smash"
			elif attack_style == "ranged_shot":
				w_mode = "aim_ranged"
			WeaponVisualHelper.update_enemy_weapon_pose(_weapon_pivot, w_mode, facing_left, _attack_dir, t, body_y, hand_reach)
		return

	if _state == AIState.ATTACK:
		var t := 1.0 - clampf(_state_timer / maxf(0.05, _attack_duration), 0.0, 1.0)
		if attack_style == "slime_ram":
			# Slime melenting lonjong & lompat saat menerjang
			var arc := sin(t * PI)
			_sprite.scale = Vector2(_base_scale.x * (1.0 - arc * 0.14), _base_scale.y * (1.0 + arc * 0.24))
			_sprite.position.y = base_y - arc * 7.5
			_sprite.rotation = (_attack_dir.x * 0.18) * arc
		else:
			var lunge := sin(t * PI)
			_sprite.scale = Vector2(_base_scale.x * (1.0 + lunge * 0.12), _base_scale.y * (1.0 - lunge * 0.06))
			_sprite.position.y = base_y - lunge * 2.5
			_sprite.rotation = (0.18 if not facing_left else -0.18) * lunge
		if _weapon_pivot != null:
			var w_mode := "swing_slash"
			if attack_style == "heavy_smash":
				w_mode = "strike_smash"
			elif attack_style == "ranged_shot":
				w_mode = "fire_ranged"
			WeaponVisualHelper.update_enemy_weapon_pose(_weapon_pivot, w_mode, facing_left, _attack_dir, t, body_y, hand_reach)
		return

	if _state == AIState.HURT:
		_sprite.rotation = (-0.18 if not facing_left else 0.18)
		_sprite.scale = Vector2(_base_scale.x * 0.94, _base_scale.y * 1.08)
		if _weapon_pivot != null:
			WeaponVisualHelper.update_enemy_weapon_pose(_weapon_pivot, "idle", facing_left, _attack_dir, _bob_phase, body_y, hand_reach)
		return

	# Idle / Patrol / Chase bounce & rhythmic walk tilt
	var moving := velocity.length_squared() > 9.0
	var freq := 8.8 if moving else 3.2
	_bob_phase += delta * freq
	var amp := 2.2 if moving else 0.9
	_sprite.position.y = base_y - absf(sin(_bob_phase)) * amp
	var sx := 1.0 + sin(_bob_phase) * (0.06 if moving else 0.04)
	var sy := 1.0 - sin(_bob_phase) * (0.06 if moving else 0.04)
	_sprite.scale = Vector2(_base_scale.x * sx, _base_scale.y * sy)
	_sprite.rotation = sin(_bob_phase) * (0.08 if moving else 0.0)
	if _aura_ring != null and _aura_ring.visible:
		var pulse := 1.0 + sin(Time.get_ticks_msec() * (0.014 if is_enraged else 0.006)) * 0.14
		_aura_ring.scale = Vector2(pulse, pulse)
	if _weapon_pivot != null:
		WeaponVisualHelper.update_enemy_weapon_pose(_weapon_pivot, "idle", facing_left, _attack_dir, _bob_phase, body_y, hand_reach)


func receive_hit(raw_damage: int, is_crit: bool, kb_dir: Vector2, kb_force: float) -> void:
	if _state == AIState.DEAD:
		return
	var dmg := maxi(2, raw_damage - int(floor(float(defense) * 0.35)))
	var online_authoritative := GameState.is_ws_connected and not mob_id.is_empty()
	if online_authoritative:
		if current_hp - dmg <= 0:
			current_hp = 1
			_pending_kill_confirm_timer = 1.15
		else:
			current_hp = maxi(1, current_hp - dmg)
	else:
		current_hp = maxi(0, current_hp - dmg)
	_refresh_mini_hp_bar()
	hp_changed.emit(current_hp, max_hp)

	var host := get_parent()
	if host != null:
		var txt := "%d!" % dmg if is_crit else "%d" % dmg
		var col := Color(1.0, 0.90, 0.25) if is_crit else Color(1.0, 1.0, 0.96)
		MapVisualHelper.spawn_world_floating_text(host, position + Vector2(randf_range(-4, 4), -22 if is_boss else -16), txt, col)
		MapVisualHelper.spawn_pixel_burst(host, position + Vector2(0, -6), col, 8 if is_crit else 5)

	if _sprite != null:
		_sprite.modulate = Color(2.0, 2.0, 2.0, 1.0)
	_hit_flash_timer = 0.13

	if current_hp <= 0:
		_die()
		return

	_check_or_trigger_boss_phase_2()

	# Boss lebih tahan terhadap stun/knockback dibanding monster biasa
	_knockback_velocity = kb_dir * (kb_force * _kb_resist)
	if not is_boss or _state != AIState.ATTACK:
		_hide_telegraph()
		_state = AIState.HURT
		_state_timer = 0.11 if is_boss else 0.22


func _check_or_trigger_boss_phase_2(force_enrage: bool = false) -> void:
	if not is_boss or is_enraged or _state == AIState.DEAD:
		return
	if not force_enrage and current_hp > int(float(max_hp) * 0.50):
		return
	boss_phase = 2
	is_enraged = true
	attack_power = maxi(attack_power + 4, int(round(float(attack_power) * 1.25)))
	move_speed *= 1.20
	_attack_cd_duration = maxf(0.45, _attack_cd_duration * 0.75)
	_telegraph_sec = maxf(0.28, _telegraph_sec * 0.85)
	_bonus_projectile = true
	_base_tint = _base_tint.lerp(Color(1.0, 0.34, 0.42), 0.38)
	if _sprite != null:
		_sprite.modulate = _base_tint
	if _aura_ring != null:
		_aura_ring.color = Color(1.0, 0.22, 0.34, 0.48)
		_aura_ring.visible = true
	if _name_label != null:
		_name_label.text = "%s [ENRAGE]" % display_name
		_name_label.add_theme_color_override("font_color", Color(1.0, 0.36, 0.40))
	var host := get_parent()
	if host != null:
		MapVisualHelper.spawn_world_floating_text(host, position + Vector2(0, -40), "PHASE 2 ENRAGE!", Color(1.0, 0.32, 0.38))
		MapVisualHelper.spawn_pixel_burst(host, position + Vector2(0, -8), Color(1.0, 0.26, 0.38), 14)
	boss_phase_changed.emit(2)


func _refresh_mini_hp_bar() -> void:
	if _hp_fill == null:
		return
	var ratio := clampf(float(current_hp) / float(maxi(1, max_hp)), 0.0, 1.0)
	_hp_fill.size.x = 24.0 * ratio


func _die() -> void:
	_state = AIState.DEAD
	velocity = Vector2.ZERO
	_hide_telegraph()
	if _collider != null:
		_collider.set_deferred("disabled", true)

	var drop_pot := is_boss or is_elite or randf() < 0.35
	var reward := GameState.grant_action_reward(exp_reward, gold_reward, drop_pot)

	var host := get_parent()
	if host != null:
		MapVisualHelper.spawn_pixel_burst(host, position + Vector2(0, -6), Color(1.0, 0.86, 0.35), 14 if is_boss else 9)
		var reward_txt := "+%d EXP +%dG" % [exp_reward, gold_reward]
		if drop_pot:
			reward_txt += " +Pot"
		MapVisualHelper.spawn_world_floating_text(host, position + Vector2(0, -24), reward_txt, Color(0.55, 1.0, 0.62))
		if bool(reward.get("leveled_up", false)):
			MapVisualHelper.spawn_world_floating_text(host, position + Vector2(0, -36), "LEVEL UP! Lv.%d (+5 Stat)" % int(reward["level"]), Color(1.0, 0.92, 0.35))

	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("victory" if is_boss else "harvest")

	defeated.emit(self)

	if respawn_seconds > 0.0:
		visible = false
		_state_timer = respawn_seconds
	else:
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 0.0, 0.30)
		tw.tween_callback(queue_free)


func apply_network_sync(hp_val: int, max_hp_val: int, is_alive_val: bool, enraged_val: bool = false) -> void:
	_pending_kill_confirm_timer = 0.0
	max_hp = maxi(1, max_hp_val)
	current_hp = clampi(hp_val, 0, max_hp)
	_refresh_mini_hp_bar()
	hp_changed.emit(current_hp, max_hp)
	if enraged_val and is_alive_val:
		_check_or_trigger_boss_phase_2(true)
	if not is_alive_val and _state != AIState.DEAD:
		_state = AIState.DEAD
		_hide_telegraph()
		visible = false
		if _collider != null:
			_collider.set_deferred("disabled", true)
		if respawn_seconds > 0.0:
			_state_timer = respawn_seconds
	elif is_alive_val and _state == AIState.DEAD:
		_respawn()


func apply_remote_damage(dmg: int, is_crit: bool, hp_after: int, kb_dir: Vector2, show_popup: bool = true, enraged_val: bool = false) -> void:
	if _state == AIState.DEAD:
		return
	_pending_kill_confirm_timer = 0.0
	current_hp = clampi(hp_after, 0, max_hp)
	_refresh_mini_hp_bar()
	hp_changed.emit(current_hp, max_hp)
	if enraged_val:
		_check_or_trigger_boss_phase_2(true)
	if show_popup:
		var host := get_parent()
		if host != null:
			var txt := "%d!" % dmg if is_crit else "%d" % dmg
			var col := Color(0.68, 0.94, 1.0) if not is_crit else Color(1.0, 0.90, 0.25)
			MapVisualHelper.spawn_world_floating_text(host, position + Vector2(randf_range(-4, 4), -22 if is_boss else -16), txt, col)
			MapVisualHelper.spawn_pixel_burst(host, position + Vector2(0, -6), col, 7 if is_crit else 4)
		if _sprite != null:
			_sprite.modulate = Color(2.0, 2.0, 2.0, 1.0)
		_hit_flash_timer = 0.13
		_knockback_velocity = kb_dir * (145.0 * _kb_resist)
		if not is_boss or _state != AIState.ATTACK:
			_hide_telegraph()
			_state = AIState.HURT
			_state_timer = 0.10 if is_boss else 0.18


func apply_remote_kill(reward_override: Dictionary = {}) -> void:
	if _state == AIState.DEAD:
		return
	_pending_kill_confirm_timer = 0.0
	current_hp = 0
	_refresh_mini_hp_bar()
	hp_changed.emit(0, max_hp)
	_state = AIState.DEAD
	velocity = Vector2.ZERO
	_hide_telegraph()
	if _collider != null:
		_collider.set_deferred("disabled", true)

	var host := get_parent()
	if host != null:
		MapVisualHelper.spawn_pixel_burst(host, position + Vector2(0, -6), Color(1.0, 0.86, 0.35), 14 if is_boss else 9)
		if not reward_override.is_empty():
			var exp_g := int(reward_override.get("exp", exp_reward))
			var gold_g := int(reward_override.get("gold", gold_reward))
			MapVisualHelper.spawn_world_floating_text(host, position + Vector2(0, -24), "+%d EXP +%dG" % [exp_g, gold_g], Color(0.55, 1.0, 0.62))
			if bool(reward_override.get("leveled_up", false)):
				MapVisualHelper.spawn_world_floating_text(host, position + Vector2(0, -36), "LEVEL UP! Lv.%d (+5 Stat)" % int(reward_override.get("new_level", 2)), Color(1.0, 0.92, 0.35))

	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("victory" if is_boss else "harvest")

	defeated.emit(self)

	if respawn_seconds > 0.0:
		visible = false
		_state_timer = respawn_seconds
	else:
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 0.0, 0.30)
		tw.tween_callback(queue_free)


func _respawn() -> void:
	position = home_position
	current_hp = max_hp
	_refresh_mini_hp_bar()
	hp_changed.emit(current_hp, max_hp)
	modulate = Color.WHITE
	if _sprite != null:
		_sprite.modulate = _base_tint
		_sprite.rotation = 0.0
	_hide_telegraph()
	visible = true
	if _collider != null:
		_collider.set_deferred("disabled", false)
	_state = AIState.IDLE
	_state_timer = 1.0
	var host := get_parent()
	if host != null:
		MapVisualHelper.spawn_pixel_burst(host, position + Vector2(0, -6), Color(0.62, 0.95, 0.68), 6)
