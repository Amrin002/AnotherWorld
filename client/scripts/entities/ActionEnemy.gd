extends CharacterBody2D
class_name ActionEnemy

## Monster & Boss Real-Time Action RPG (AC-002) untuk Whispering Forest & Ancient Depths Lt.1-15.
## AI State Machine: IDLE/PATROL -> CHASE -> TELEGRAPH (merah + '!') -> ATTACK -> HURT (knockback) -> DEAD/RESPAWN.

signal hp_changed(current_hp: int, max_hp: int)
signal defeated(enemy: ActionEnemy)

enum AIState { IDLE, PATROL, CHASE, TELEGRAPH, ATTACK, HURT, DEAD }

const MONSTER_CATALOG: Dictionary = {
	"forest_slime": {
		"name": "Forest Slime",
		"hp": 55,
		"atk": 9,
		"def": 2,
		"speed": 34.0,
		"aggro": 108.0,
		"range": 20.0,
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
	},
	"shadow_wolf": {
		"name": "Shadow Wolf",
		"hp": 80,
		"atk": 14,
		"def": 3,
		"speed": 54.0,
		"aggro": 128.0,
		"range": 22.0,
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
	},
	"cave_golem": {
		"name": "Cave Golem",
		"hp": 140,
		"atk": 18,
		"def": 6,
		"speed": 32.0,
		"aggro": 155.0,
		"range": 25.0,
		"hit_radius": 14.0,
		"exp": 55,
		"gold": 35,
		"sprite": "res://assets/sprites/custom/mobs/armored_minotaur.png",
		"scale": 0.145,
		"tint": Color.WHITE,
		"is_boss": false,
		"telegraph_sec": 0.50,
		"attack_cd": 1.05,
		"kb_resist": 0.65,
	},
	"ancient_guardian": {
		"name": "Ancient Guardian",
		"hp": 320,
		"atk": 24,
		"def": 8,
		"speed": 42.0,
		"aggro": 240.0,
		"range": 30.0,
		"hit_radius": 18.0,
		"exp": 180,
		"gold": 120,
		"sprite": "res://assets/sprites/custom/mobs/dark_minotaur.png",
		"scale": 0.195,
		"tint": Color.WHITE,
		"is_boss": true,
		"telegraph_sec": 0.54,
		"attack_cd": 1.05,
		"kb_resist": 0.42,
	},
	"crystal_spider": {
		"name": "Crystal Spider",
		"hp": 190,
		"atk": 24,
		"def": 7,
		"speed": 50.0,
		"aggro": 165.0,
		"range": 24.0,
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
	},
	"obsidian_knight": {
		"name": "Obsidian Knight",
		"hp": 520,
		"atk": 34,
		"def": 11,
		"speed": 46.0,
		"aggro": 250.0,
		"range": 32.0,
		"hit_radius": 19.0,
		"exp": 320,
		"gold": 220,
		"sprite": "res://assets/sprites/custom/mobs/armored_minotaur.png",
		"scale": 0.205,
		"tint": Color(0.64, 0.64, 0.88),
		"is_boss": true,
		"telegraph_sec": 0.50,
		"attack_cd": 0.95,
		"kb_resist": 0.35,
	},
	"void_stalker": {
		"name": "Void Stalker",
		"hp": 260,
		"atk": 32,
		"def": 9,
		"speed": 56.0,
		"aggro": 175.0,
		"range": 26.0,
		"hit_radius": 14.0,
		"exp": 130,
		"gold": 85,
		"sprite": "res://assets/sprites/custom/mobs/goblin_shaman.png",
		"scale": 0.15,
		"tint": Color(0.78, 0.58, 1.0),
		"is_boss": false,
		"telegraph_sec": 0.40,
		"attack_cd": 0.82,
		"kb_resist": 0.72,
	},
	"abyssal_overlord": {
		"name": "Abyssal Overlord",
		"hp": 780,
		"atk": 46,
		"def": 14,
		"speed": 50.0,
		"aggro": 260.0,
		"range": 35.0,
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
	},
}

var monster_code: String = "forest_slime"
var display_name: String = "Forest Slime"
var is_boss: bool = false
var max_hp: int = 55
var current_hp: int = 55
var attack_power: int = 9
var defense: int = 2
var move_speed: float = 34.0
var aggro_range: float = 108.0
var attack_range: float = 20.0
var hit_radius: float = 12.0
var exp_reward: int = 18
var gold_reward: int = 12
var respawn_seconds: float = 14.0
var leash_radius: float = 90.0
var home_position: Vector2 = Vector2.ZERO

var _base_tint: Color = Color.WHITE
var _base_scale: Vector2 = Vector2(0.1, 0.1)
var _telegraph_sec: float = 0.44
var _attack_cd_duration: float = 0.95
var _kb_resist: float = 1.0

var _state: int = AIState.IDLE
var _state_timer: float = 0.0
var _attack_cooldown: float = 0.0
var _patrol_target: Vector2 = Vector2.ZERO
var _attack_dir: Vector2 = Vector2.DOWN
var _attack_hit_applied: bool = false
var _knockback_velocity: Vector2 = Vector2.ZERO
var _hit_flash_timer: float = 0.0
var _bob_phase: float = 0.0

var _sprite: Sprite2D = null
var _shadow: Polygon2D = null
var _collider: CollisionShape2D = null
var _name_label: Label = null
var _hp_bg: ColorRect = null
var _hp_fill: ColorRect = null
var _warn_label: Label = null


static func spawn_enemy(
	parent_node: Node,
	code: String,
	spawn_pos: Vector2,
	respawn_sec: float = 14.0,
	leash_rad: float = 90.0
) -> ActionEnemy:
	var enemy := ActionEnemy.new()
	enemy.monster_code = code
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
	current_hp = max_hp
	attack_power = int(cfg["atk"])
	defense = int(cfg["def"])
	move_speed = float(cfg["speed"])
	aggro_range = float(cfg["aggro"])
	attack_range = float(cfg["range"])
	hit_radius = float(cfg["hit_radius"])
	exp_reward = int(cfg["exp"])
	gold_reward = int(cfg["gold"])
	is_boss = bool(cfg["is_boss"])
	_base_tint = cfg["tint"]
	var s := float(cfg["scale"])
	_base_scale = Vector2(s, s)
	_telegraph_sec = float(cfg["telegraph_sec"])
	_attack_cd_duration = float(cfg["attack_cd"])
	_kb_resist = float(cfg["kb_resist"])


func _build_visuals() -> void:
	name = "ActionEnemy_%s_%d" % [monster_code, get_instance_id() % 1000]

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

	# Label nama ber-outline
	var top_y := -34.0 if is_boss else -23.0
	_name_label = Label.new()
	_name_label.text = display_name
	_name_label.position = Vector2(-44, top_y - 11.0)
	_name_label.size = Vector2(88, 12)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.add_theme_font_size_override("font_size", 7)
	_name_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.56) if is_boss else Color(1.0, 0.94, 0.88))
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
				elif dist > attack_range * 0.78:
					velocity = to_player.normalized() * move_speed
					_face_x(velocity.x)
				else:
					velocity = Vector2.ZERO
					_face_x(to_player.x)

		AIState.TELEGRAPH:
			velocity = Vector2.ZERO
			_state_timer -= delta
			if _sprite != null:
				var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.04)
				_sprite.modulate = _base_tint.lerp(Color(1.0, 0.32, 0.22), 0.45 + pulse * 0.45)
			if _state_timer <= 0.0:
				_begin_attack_lunge()

		AIState.ATTACK:
			_state_timer -= delta
			velocity = _attack_dir * (move_speed * 2.15)
			if not _attack_hit_applied and target != null and is_instance_valid(target):
				var strike_dist := global_position.distance_to(target.global_position)
				if strike_dist <= (attack_range + 10.0) and target.has_method("take_damage"):
					target.call("take_damage", attack_power, global_position)
					_attack_hit_applied = true
			if _state_timer <= 0.0:
				_attack_cooldown = _attack_cd_duration
				if _warn_label != null:
					_warn_label.visible = false
				if _sprite != null:
					_sprite.modulate = _base_tint
				_state = AIState.CHASE

		AIState.HURT:
			_state_timer -= delta
			velocity = _knockback_velocity
			_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, 560.0 * delta)
			if _state_timer <= 0.0:
				if _sprite != null:
					_sprite.modulate = _base_tint
				_state = AIState.CHASE

	move_and_slide()
	_animate_sprite_bob(delta)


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
	_face_x(_attack_dir.x)
	if _warn_label != null:
		_warn_label.visible = true


func _begin_attack_lunge() -> void:
	_state = AIState.ATTACK
	_state_timer = 0.20
	if _warn_label != null:
		_warn_label.visible = false
	if _sprite != null:
		_sprite.modulate = Color(1.0, 0.72, 0.55)


func _animate_sprite_bob(delta: float) -> void:
	if _sprite == null:
		return
	var moving := velocity.length_squared() > 9.0
	var freq := 8.0 if moving else 3.2
	_bob_phase += delta * freq
	var base_y := -10.0 if is_boss else -5.0
	var amp := 1.8 if moving else 0.9
	_sprite.position.y = base_y - absf(sin(_bob_phase)) * amp
	var sx := 1.0 + sin(_bob_phase) * 0.04
	var sy := 1.0 - sin(_bob_phase) * 0.04
	_sprite.scale = Vector2(_base_scale.x * sx, _base_scale.y * sy)


func receive_hit(raw_damage: int, is_crit: bool, kb_dir: Vector2, kb_force: float) -> void:
	if _state == AIState.DEAD:
		return
	var dmg := maxi(2, raw_damage - int(floor(float(defense) * 0.35)))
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

	# Boss lebih tahan terhadap stun/knockback dibanding monster biasa
	_knockback_velocity = kb_dir * (kb_force * _kb_resist)
	if not is_boss or _state != AIState.ATTACK:
		if _warn_label != null:
			_warn_label.visible = false
		_state = AIState.HURT
		_state_timer = 0.11 if is_boss else 0.22


func _refresh_mini_hp_bar() -> void:
	if _hp_fill == null:
		return
	var ratio := clampf(float(current_hp) / float(maxi(1, max_hp)), 0.0, 1.0)
	_hp_fill.size.x = 24.0 * ratio


func _die() -> void:
	_state = AIState.DEAD
	velocity = Vector2.ZERO
	if _warn_label != null:
		_warn_label.visible = false
	if _collider != null:
		_collider.set_deferred("disabled", true)

	var drop_pot := is_boss or randf() < 0.35
	var reward := GameState.grant_action_reward(exp_reward, gold_reward, drop_pot)

	var host := get_parent()
	if host != null:
		MapVisualHelper.spawn_pixel_burst(host, position + Vector2(0, -6), Color(1.0, 0.86, 0.35), 14 if is_boss else 9)
		var reward_txt := "+%d EXP +%dG" % [exp_reward, gold_reward]
		if drop_pot:
			reward_txt += " +Pot"
		MapVisualHelper.spawn_world_floating_text(host, position + Vector2(0, -24), reward_txt, Color(0.55, 1.0, 0.62))
		if bool(reward.get("leveled_up", false)):
			MapVisualHelper.spawn_world_floating_text(host, position + Vector2(0, -36), "LEVEL UP! Lv.%d" % int(reward["level"]), Color(1.0, 0.92, 0.35))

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
	visible = true
	if _collider != null:
		_collider.set_deferred("disabled", false)
	_state = AIState.IDLE
	_state_timer = 1.0
	var host := get_parent()
	if host != null:
		MapVisualHelper.spawn_pixel_burst(host, position + Vector2(0, -6), Color(0.62, 0.95, 0.68), 6)
