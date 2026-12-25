extends CharacterBody2D

## Karakter pemain lokal dengan gerakan 4 arah + Real-Time Action RPG Combat (AC-001 & AC-003).
## Mendukung Keyboard (WASD/Panah, Spasi/J/Klik Kiri Serang, 1/2/3 Quick-Slot) & Mobile TouchControls.

signal moved_network_tick(pos: Vector2, facing: String, is_moving: bool)
signal attack_performed(pos: Vector2, facing_dir: Vector2, damage: int, is_crit: bool)
signal damage_taken(amount: int, current_hp: int)
signal quick_slot_used(slot_idx: int, result: Dictionary)

@export var move_speed: float = 92.0
@export var display_name: String = "Player 1"
@export var outfit_color: Color = Color("#3a8f5c")
@export var hair_color: Color = Color("#3b2f2f")

const PLAYER_SHEET: Texture2D = preload("res://assets/sprites/mystic_woods/characters/player.png")
const DUST_SHEET: Texture2D = preload("res://assets/sprites/mystic_woods/particles/dust_particles_01.png")
const NETWORK_SEND_INTERVAL: float = 0.08  # ~12.5 Hz sesuai API_SPEC.md
const WALK_ANIM_INTERVAL: float = 0.12
const DUST_SPAWN_INTERVAL: float = 0.22

# Konstanta Real-Time Action Combat (AC-001)
const ATTACK_STAMINA_COST: float = 16.0
const ATTACK_COOLDOWN_SEC: float = 0.36
const ATTACK_ANIM_SEC: float = 0.24
const ATTACK_REACH: float = 20.0
const ATTACK_RADIUS: float = 22.0
const ATTACK_KNOCKBACK_FORCE: float = 155.0
const STAMINA_REGEN_DELAY_SEC: float = 0.55
const STAMINA_REGEN_RATE: float = 30.0
const MP_REGEN_DELAY_SEC: float = 0.85
const IFRAME_DURATION_SEC: float = 0.80

# Konstanta Skill & Magic (AC-008)
const WHIRLWIND_STAMINA_COST: float = 28.0
const WHIRLWIND_COOLDOWN_SEC: float = 4.0
const WHIRLWIND_RADIUS: float = 42.0
const FIREBALL_MP_COST: float = 22.0
const FIREBALL_COOLDOWN_SEC: float = 2.5
const HEAL_LIGHT_MP_COST: float = 28.0
const HEAL_LIGHT_COOLDOWN_SEC: float = 8.0

var facing: String = "down"
var is_moving: bool = false
var touch_direction: Vector2 = Vector2.ZERO
var combat_input_locked: bool = false
var modal_check: Callable = Callable()

var _anim_timer: float = 0.0
var _dust_timer: float = 0.0
var _step_frame: int = 0
var _net_timer: float = 0.0
var _last_sent_moving: bool = false
var _last_sent_pos: Vector2 = Vector2.ZERO

# State tempur real-time
var _attack_cooldown: float = 0.0
var _attack_anim_timer: float = 0.0
var _spin_anim_timer: float = 0.0
var _stamina_regen_delay: float = 0.0
var _mp_regen_delay: float = 0.0
var _iframe_timer: float = 0.0
var _knockback_velocity: Vector2 = Vector2.ZERO
var _attack_hitbox: Area2D = null
var _attack_hit_shape: CollisionShape2D = null
var _weapon_pivot: Node2D = null
var _weapon_sprite: Sprite2D = null
var _weapon_code: String = "wooden_sword"
var _weapon_bob_phase: float = 0.0
var _attack_swing_dir: Vector2 = Vector2.DOWN

@onready var sprite: Sprite2D = $Sprite2D
@onready var name_label: Label = $NameLabel
@onready var camera: Camera2D = $Camera2D


func _ready() -> void:
	add_to_group("local_player")
	GameState.sync_action_stats_from_character()
	name_label.text = display_name
	name_label.add_theme_font_size_override("font_size", 7)
	name_label.add_theme_color_override("font_color", Color(1.0, 1.0, 0.94))
	name_label.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.09))
	name_label.add_theme_constant_override("outline_size", 2)
	_last_sent_pos = global_position
	_add_ground_shadow()
	_setup_attack_hitbox()
	_setup_weapon_visual()
	if sprite != null:
		sprite.texture = PLAYER_SHEET
		sprite.hframes = 6
		sprite.vframes = 10
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	GameState.player_downed_changed.connect(_on_player_downed_changed)
	GameState.action_stats_changed.connect(_refresh_equipped_weapon)
	GameState.self_appearance_changed.connect(_on_self_appearance_changed)
	apply_appearance_from_gamestate()
	_refresh_sprite()
	_update_weapon_animation(0.0)


func _add_ground_shadow() -> void:
	if get_node_or_null("FootShadow") != null:
		return
	var shadow := Polygon2D.new()
	shadow.name = "FootShadow"
	shadow.color = Color(0.0, 0.0, 0.0, 0.28)
	var pts := PackedVector2Array()
	for i in range(10):
		var a := float(i) * TAU / 10.0
		pts.append(Vector2(cos(a) * 6.5, sin(a) * 2.6))
	shadow.polygon = pts
	shadow.position = Vector2(0, 1.5)
	shadow.z_index = -1
	add_child(shadow)


func _setup_attack_hitbox() -> void:
	if get_node_or_null("AttackHitbox") != null:
		_attack_hitbox = get_node("AttackHitbox") as Area2D
		return
	_attack_hitbox = Area2D.new()
	_attack_hitbox.name = "AttackHitbox"
	_attack_hitbox.monitoring = false
	_attack_hitbox.monitorable = false
	_attack_hit_shape = CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = ATTACK_RADIUS
	_attack_hit_shape.shape = circle
	_attack_hitbox.add_child(_attack_hit_shape)
	add_child(_attack_hitbox)


func _setup_weapon_visual() -> void:
	if _weapon_pivot != null and is_instance_valid(_weapon_pivot):
		return
	_weapon_code = WeaponVisualHelper.normalize_player_weapon(GameState.get_equipped_weapon_code())
	var rig := WeaponVisualHelper.create_weapon_rig(self, _weapon_code, 0.68)
	_weapon_pivot = rig["pivot"] as Node2D
	_weapon_sprite = rig["sprite"] as Sprite2D


func _refresh_equipped_weapon() -> void:
	var next_code := WeaponVisualHelper.normalize_player_weapon(GameState.get_equipped_weapon_code())
	if next_code == _weapon_code and _weapon_sprite != null and _weapon_sprite.texture != null:
		return
	_weapon_code = next_code
	if _weapon_sprite != null and is_instance_valid(_weapon_sprite):
		_weapon_sprite.texture = WeaponVisualHelper.get_weapon_texture(_weapon_code)


func _update_weapon_animation(delta: float) -> void:
	if _weapon_pivot == null or _weapon_sprite == null:
		return
	if GameState.action_downed:
		_weapon_pivot.visible = false
		return
	_weapon_pivot.visible = true
	if _spin_anim_timer > 0.0:
		var p := 1.0 - (_spin_anim_timer / 0.28)
		_weapon_pivot.scale = Vector2(1.0, 1.0)
		_weapon_pivot.position = Vector2(0.0, -3.0)
		_weapon_pivot.rotation = p * TAU * 1.35
		WeaponVisualHelper.set_weapon_depth(_weapon_pivot, false)
	elif _attack_anim_timer > 0.0:
		var progress := 1.0 - (_attack_anim_timer / ATTACK_ANIM_SEC)
		WeaponVisualHelper.update_player_swing_pose(_weapon_pivot, _attack_swing_dir, progress, 2.55)
	else:
		_weapon_bob_phase += delta * (9.5 if is_moving else 3.2)
		WeaponVisualHelper.update_player_idle_pose(_weapon_pivot, _weapon_sprite, facing, _weapon_bob_phase, is_moving)


func set_character_identity(char_name: String, new_outfit: Color, new_hair: Color) -> void:
	display_name = char_name
	outfit_color = new_outfit
	hair_color = new_hair
	if is_node_ready():
		name_label.text = display_name
		_apply_tinted_appearance()
		_refresh_sprite()


func apply_customization(custom: Dictionary) -> void:
	hair_color = CharacterAppearanceHelper.resolve_hair_color(custom)
	outfit_color = CharacterAppearanceHelper.resolve_outfit_color(custom)
	if is_node_ready():
		_apply_tinted_appearance()
		_refresh_sprite()


func apply_appearance_from_gamestate() -> void:
	GameState.ensure_self_character_defaults()
	var char_name := str(GameState.self_character.get("name", display_name))
	if not char_name.is_empty():
		display_name = char_name
	var custom := GameState.get_self_customization()
	hair_color = CharacterAppearanceHelper.resolve_hair_color(custom)
	outfit_color = CharacterAppearanceHelper.resolve_outfit_color(custom)
	if is_node_ready():
		name_label.text = display_name
		_apply_tinted_appearance()
		_refresh_sprite()


func _on_self_appearance_changed(custom: Dictionary) -> void:
	apply_customization(custom)


func _apply_tinted_appearance() -> void:
	if sprite == null:
		return
	sprite.texture = CharacterAppearanceHelper.get_tinted_player_sheet(outfit_color, hair_color)
	sprite.hframes = 6
	sprite.vframes = 10
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func set_camera_limits(left: int, top: int, right: int, bottom: int) -> void:
	if camera == null:
		return
	camera.limit_left = left
	camera.limit_top = top
	camera.limit_right = right
	camera.limit_bottom = bottom


func _is_combat_blocked() -> bool:
	if combat_input_locked or GameState.action_downed:
		return true
	if modal_check.is_valid() and bool(modal_check.call()):
		return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	if GameState.action_downed:
		return
	if event.is_action_pressed("quick_slot_1"):
		use_quick_slot(0)
		_mark_handled()
		return
	if event.is_action_pressed("quick_slot_2"):
		use_quick_slot(1)
		_mark_handled()
		return
	if event.is_action_pressed("quick_slot_3"):
		use_quick_slot(2)
		_mark_handled()
		return

	if _is_combat_blocked():
		return

	if event.is_action_pressed("skill_1"):
		try_use_skill("whirlwind")
		_mark_handled()
		return
	if event.is_action_pressed("skill_2"):
		try_use_skill("fireball")
		_mark_handled()
		return
	if event.is_action_pressed("skill_3"):
		try_use_skill("healing_light")
		_mark_handled()
		return

	if event.is_action_pressed("attack"):
		try_attack()
		_mark_handled()
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and not mb.is_echo():
			try_attack()
			_mark_handled()


func _mark_handled() -> void:
	if is_inside_tree() and get_viewport() != null:
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	GameState.tick_action_buffs(delta)
	GameState.tick_skill_cooldowns(delta)

	# Update timer combat & i-frames
	if _attack_cooldown > 0.0:
		_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	if _spin_anim_timer > 0.0:
		_spin_anim_timer = maxf(0.0, _spin_anim_timer - delta)
	if _stamina_regen_delay > 0.0:
		_stamina_regen_delay = maxf(0.0, _stamina_regen_delay - delta)
	else:
		GameState.regen_combat_stamina(delta, STAMINA_REGEN_RATE)
	if _mp_regen_delay > 0.0:
		_mp_regen_delay = maxf(0.0, _mp_regen_delay - delta)
	else:
		GameState.regen_action_mp(delta)

	if _iframe_timer > 0.0:
		_iframe_timer = maxf(0.0, _iframe_timer - delta)
		if sprite != null:
			var blink_on := int(floor(_iframe_timer * 18.0)) % 2 == 0
			sprite.modulate = Color(1.0, 0.52, 0.52, 0.72) if blink_on else Color(1.0, 1.0, 1.0, 0.95)
		if _iframe_timer <= 0.0 and sprite != null:
			sprite.modulate = Color.WHITE

	if _attack_anim_timer > 0.0:
		_attack_anim_timer = maxf(0.0, _attack_anim_timer - delta)
		if _attack_anim_timer <= 0.0 and _attack_hitbox != null:
			_attack_hitbox.monitoring = false

	# Jika pemain sedang tumbang (Downed 5A), hentikan gerak
	if GameState.action_downed:
		velocity = _knockback_velocity
		_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, 520.0 * delta)
		move_and_slide()
		is_moving = false
		_refresh_sprite()
		_update_weapon_animation(delta)
		_emit_network_sync(delta)
		return

	var input_dir := Vector2.ZERO if _is_combat_blocked() else _read_movement_input()
	var move_scale := 0.55 if _attack_anim_timer > 0.0 else 1.0
	velocity = (input_dir * move_speed * move_scale) + _knockback_velocity
	_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, 620.0 * delta)
	move_and_slide()

	is_moving = input_dir.length_squared() > 0.01
	if is_moving and _attack_anim_timer <= 0.0:
		_update_facing(input_dir)
		_anim_timer += delta
		if _anim_timer >= WALK_ANIM_INTERVAL:
			_anim_timer = 0.0
			_step_frame = (_step_frame + 1) % 6
			_refresh_sprite()
		_dust_timer += delta
		if _dust_timer >= DUST_SPAWN_INTERVAL:
			_dust_timer = 0.0
			_spawn_footstep_dust()
	elif _attack_anim_timer > 0.0:
		_refresh_sprite()
	elif _step_frame != 0:
		_step_frame = 0
		_anim_timer = 0.0
		_dust_timer = 0.0
		_refresh_sprite()
	else:
		_dust_timer = 0.0

	_update_weapon_animation(delta)
	_emit_network_sync(delta)


func get_facing_vector() -> Vector2:
	match facing:
		"up":
			return Vector2.UP
		"left":
			return Vector2.LEFT
		"right":
			return Vector2.RIGHT
		_:
			return Vector2.DOWN


func try_attack() -> bool:
	if _is_combat_blocked() or _attack_cooldown > 0.0:
		return false
	if not GameState.consume_combat_stamina(ATTACK_STAMINA_COST):
		_spawn_floating_notice("Stamina Habis!", Color(1.0, 0.78, 0.38))
		return false

	_attack_cooldown = ATTACK_COOLDOWN_SEC
	_attack_anim_timer = ATTACK_ANIM_SEC
	_stamina_regen_delay = STAMINA_REGEN_DELAY_SEC
	var f_dir := get_facing_vector()
	_attack_swing_dir = f_dir
	_refresh_equipped_weapon()
	_refresh_sprite()
	_update_weapon_animation(0.0)

	var hit_center := global_position + (f_dir * ATTACK_REACH)
	if _attack_hitbox != null:
		_attack_hitbox.position = f_dir * ATTACK_REACH
		_attack_hitbox.monitoring = true

	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("slash")
	_spawn_slash_arc_vfx(f_dir)

	var base_atk := GameState.get_action_attack_power()
	var crit_chance := GameState.get_action_crit_chance()
	var hit_any := false
	var last_dmg := base_atk
	var last_crit := false
	var hit_mob_ids: Array = []
	var mob_positions: Dictionary = {}

	for node in get_tree().get_nodes_in_group("action_enemies"):
		if not is_instance_valid(node) or not (node is Node2D):
			continue
		if node.has_method("is_alive") and not bool(node.call("is_alive")):
			continue
		var enemy_node := node as Node2D
		var to_enemy := enemy_node.global_position - global_position
		var dist_to_center := enemy_node.global_position.distance_to(hit_center)
		var enemy_radius := float(enemy_node.get("hit_radius")) if enemy_node.get("hit_radius") != null else 12.0
		var in_hitbox := dist_to_center <= (ATTACK_RADIUS + enemy_radius)
		var close_front := to_enemy.length() <= (ATTACK_REACH + enemy_radius + 6.0) and (to_enemy.length() < 10.0 or to_enemy.normalized().dot(f_dir) >= -0.15)
		if in_hitbox or close_front:
			var is_crit := randf() < crit_chance
			var variance := randf_range(0.90, 1.12)
			var dmg := maxi(4, int(round(float(base_atk) * variance * (1.6 if is_crit else 1.0))))
			var kb_dir := to_enemy.normalized() if to_enemy.length_squared() > 0.01 else f_dir
			var net_id := str(enemy_node.get("mob_id")) if enemy_node.get("mob_id") != null else ""
			if not net_id.is_empty():
				hit_mob_ids.append(net_id)
				mob_positions[net_id] = {
					"x": snappedf(enemy_node.global_position.x, 0.1),
					"y": snappedf(enemy_node.global_position.y, 0.1),
				}
			if enemy_node.has_method("receive_hit"):
				enemy_node.call("receive_hit", dmg, is_crit, kb_dir, ATTACK_KNOCKBACK_FORCE)
			hit_any = true
			last_dmg = dmg
			last_crit = is_crit

	if GameState.is_ws_connected:
		var floor_num := GameState.current_dungeon_floor if GameState.current_region == "ancient_depths" else 0
		NetworkManager.send_player_attack(
			GameState.current_region,
			floor_num,
			facing,
			global_position,
			hit_mob_ids,
			mob_positions
		)

	if hit_any and AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("crit" if last_crit else "hit")

	attack_performed.emit(hit_center, f_dir, last_dmg, last_crit)
	return true


func try_use_skill(skill_code: String) -> bool:
	if _is_combat_blocked():
		return false

	var cd_left := GameState.get_skill_cooldown(skill_code)
	if cd_left > 0.05:
		_spawn_floating_notice("Cooldown %.1fd" % cd_left, Color(0.82, 0.88, 1.0))
		return false

	match skill_code:
		"whirlwind":
			return _cast_whirlwind_slash()
		"fireball":
			return _cast_fireball()
		"healing_light":
			return _cast_healing_light()
	return false


func _check_magic_int_requirement() -> bool:
	if GameState.can_use_magic():
		return true
	var cur_int := GameState.get_character_int()
	_spawn_floating_notice("Butuh INT >= %d! (INT: %d/%d)" % [GameState.MAGIC_MIN_INT, cur_int, GameState.MAGIC_MIN_INT], Color(1.0, 0.54, 0.36))
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("magic_locked")
	return false


func _cast_whirlwind_slash() -> bool:
	if not GameState.consume_combat_stamina(WHIRLWIND_STAMINA_COST):
		_spawn_floating_notice("Stamina Habis!", Color(1.0, 0.78, 0.38))
		return false
	GameState.set_skill_cooldown("whirlwind", WHIRLWIND_COOLDOWN_SEC)
	_stamina_regen_delay = STAMINA_REGEN_DELAY_SEC
	_spin_anim_timer = 0.28
	_attack_anim_timer = ATTACK_ANIM_SEC
	_attack_swing_dir = get_facing_vector()
	_refresh_equipped_weapon()
	_refresh_sprite()

	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("whirlwind")
	_spawn_whirlwind_vfx()

	var base_atk := GameState.get_action_attack_power()
	var crit_chance := GameState.get_action_crit_chance()
	var hit_mob_ids: Array = []
	var mob_positions: Dictionary = {}
	var hit_any := false
	var any_crit := false

	for node in get_tree().get_nodes_in_group("action_enemies"):
		if not is_instance_valid(node) or not (node is Node2D):
			continue
		if node.has_method("is_alive") and not bool(node.call("is_alive")):
			continue
		var enemy := node as Node2D
		var enemy_rad := float(enemy.get("hit_radius")) if enemy.get("hit_radius") != null else 12.0
		var to_e := enemy.global_position - global_position
		if to_e.length() <= (WHIRLWIND_RADIUS + enemy_rad):
			var is_crit := randf() < crit_chance
			var dmg := maxi(8, int(round(float(base_atk) * 1.45 * randf_range(0.92, 1.12) * (1.55 if is_crit else 1.0))))
			var kb_dir := to_e.normalized() if to_e.length_squared() > 0.01 else get_facing_vector()
			var net_id := str(enemy.get("mob_id")) if enemy.get("mob_id") != null else ""
			if not net_id.is_empty():
				hit_mob_ids.append(net_id)
				mob_positions[net_id] = {
					"x": snappedf(enemy.global_position.x, 0.1),
					"y": snappedf(enemy.global_position.y, 0.1),
				}
			if enemy.has_method("receive_hit"):
				enemy.call("receive_hit", dmg, is_crit, kb_dir, ATTACK_KNOCKBACK_FORCE * 1.35)
			hit_any = true
			any_crit = any_crit or is_crit

	if GameState.is_ws_connected:
		var floor_num := GameState.current_dungeon_floor if GameState.current_region == "ancient_depths" else 0
		NetworkManager.send_player_skill(GameState.current_region, floor_num, "whirlwind", facing, global_position, hit_mob_ids, mob_positions, false)
	if hit_any and AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("crit" if any_crit else "hit")
	return true


func _cast_fireball() -> bool:
	if not _check_magic_int_requirement():
		return false
	if not GameState.consume_action_mp(FIREBALL_MP_COST):
		_spawn_floating_notice("Mana (MP) Habis!", Color(0.45, 0.76, 1.0))
		return false
	GameState.set_skill_cooldown("fireball", FIREBALL_COOLDOWN_SEC)
	_mp_regen_delay = MP_REGEN_DELAY_SEC
	_attack_anim_timer = 0.20
	var f_dir := get_facing_vector()
	_attack_swing_dir = f_dir
	_refresh_sprite()

	if GameState.is_ws_connected:
		var floor_num := GameState.current_dungeon_floor if GameState.current_region == "ancient_depths" else 0
		NetworkManager.send_player_skill(GameState.current_region, floor_num, "fireball", facing, global_position, [], {}, false)

	var host := get_parent()
	if host != null:
		var matk := GameState.get_action_magic_power()
		var is_crit := randf() < GameState.get_action_crit_chance()
		var dmg := maxi(12, int(round(float(matk) * 1.60 * randf_range(0.94, 1.12) * (1.55 if is_crit else 1.0))))
		PlayerProjectile.spawn_fireball(host, position + (f_dir * 10.0) + Vector2(0, -4.0), f_dir, dmg, is_crit, facing)
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("fireball")
	return true


func _cast_healing_light() -> bool:
	if not _check_magic_int_requirement():
		return false
	if not GameState.consume_action_mp(HEAL_LIGHT_MP_COST):
		_spawn_floating_notice("Mana (MP) Habis!", Color(0.45, 0.76, 1.0))
		return false
	GameState.set_skill_cooldown("healing_light", HEAL_LIGHT_COOLDOWN_SEC)
	_mp_regen_delay = MP_REGEN_DELAY_SEC

	var matk := GameState.get_action_magic_power()
	var heal_amt := 28 + int(round(float(matk) * 1.15))
	var healed := GameState.heal_action_hp(heal_amt)
	_spawn_floating_notice("+%d HP (Light!)" % maxi(healed, heal_amt) if healed > 0 else "Sanctuary!", Color(0.55, 1.0, 0.74))
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("heal")
	_spawn_healing_light_vfx()

	# Gelombang cahaya juga mendorong mundur musuh yang terlalu dekat
	var hit_mob_ids: Array = []
	var mob_positions: Dictionary = {}
	for node in get_tree().get_nodes_in_group("action_enemies"):
		if not is_instance_valid(node) or not (node is Node2D):
			continue
		if node.has_method("is_alive") and not bool(node.call("is_alive")):
			continue
		var enemy := node as Node2D
		var to_e := enemy.global_position - global_position
		if to_e.length() <= 48.0 and enemy.has_method("receive_hit"):
			var push_dir := to_e.normalized() if to_e.length_squared() > 0.01 else Vector2.UP
			var net_id := str(enemy.get("mob_id")) if enemy.get("mob_id") != null else ""
			if not net_id.is_empty():
				hit_mob_ids.append(net_id)
				mob_positions[net_id] = {
					"x": snappedf(enemy.global_position.x, 0.1),
					"y": snappedf(enemy.global_position.y, 0.1),
				}
			enemy.call("receive_hit", maxi(6, int(round(float(matk) * 0.45))), false, push_dir, 175.0)

	if GameState.is_ws_connected:
		var floor_num := GameState.current_dungeon_floor if GameState.current_region == "ancient_depths" else 0
		NetworkManager.send_player_skill(GameState.current_region, floor_num, "healing_light", facing, global_position, hit_mob_ids, mob_positions, false)
	return true


func _spawn_whirlwind_vfx() -> void:
	var host := get_parent()
	if host == null:
		return
	var ring := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in range(18):
		var a := float(i) * TAU / 18.0
		pts.append(Vector2(cos(a) * WHIRLWIND_RADIUS, sin(a) * WHIRLWIND_RADIUS * 0.78))
	ring.polygon = pts
	var base_col := WeaponVisualHelper.get_trail_color(_weapon_code, Color(1.0, 0.94, 0.65, 0.85))
	ring.color = Color(base_col.r, base_col.g, base_col.b, 0.48)
	ring.position = position + Vector2(0, -3.0)
	ring.scale = Vector2(0.42, 0.42)
	ring.z_index = 4
	host.add_child(ring)
	var tw := ring.create_tween()
	tw.tween_property(ring, "scale", Vector2(1.08, 1.08), 0.16)
	tw.parallel().tween_property(ring, "rotation", PI * 0.9, 0.24)
	tw.parallel().tween_property(ring, "modulate:a", 0.0, 0.26)
	tw.tween_callback(ring.queue_free)
	MapVisualHelper.spawn_pixel_burst(host, position + Vector2(0, -3.0), base_col, 9)


func _spawn_healing_light_vfx() -> void:
	var host := get_parent()
	if host == null:
		return
	var ring := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in range(16):
		var a := float(i) * TAU / 16.0
		pts.append(Vector2(cos(a) * 44.0, sin(a) * 34.0))
	ring.polygon = pts
	ring.color = Color(0.54, 1.0, 0.78, 0.48)
	ring.position = position + Vector2(0, -2.0)
	ring.scale = Vector2(0.35, 0.35)
	ring.z_index = 4
	host.add_child(ring)
	var tw := ring.create_tween()
	tw.tween_property(ring, "scale", Vector2(1.12, 1.12), 0.28)
	tw.parallel().tween_property(ring, "modulate:a", 0.0, 0.36)
	tw.tween_callback(ring.queue_free)
	MapVisualHelper.spawn_pixel_burst(host, position + Vector2(0, -4.0), Color(0.62, 1.0, 0.80), 10)


func take_damage(raw_damage: int, from_pos: Vector2, mob_id: String = "") -> int:
	if _iframe_timer > 0.0 or GameState.action_downed:
		return 0
	var dmg := GameState.apply_action_damage(raw_damage)
	if dmg <= 0:
		return 0

	_iframe_timer = IFRAME_DURATION_SEC
	var push := global_position - from_pos
	var kb_dir := push.normalized() if push.length_squared() > 0.01 else -get_facing_vector()
	_knockback_velocity = kb_dir * 145.0

	if GameState.is_ws_connected and not mob_id.is_empty():
		NetworkManager.send_player_damaged(GameState.current_region, mob_id)

	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("hurt")

	var host := get_parent()
	if host != null:
		MapVisualHelper.spawn_world_floating_text(host, position + Vector2(0, -26), "-%d" % dmg, Color(1.0, 0.36, 0.36))
		MapVisualHelper.spawn_pixel_burst(host, position + Vector2(0, -8), Color(1.0, 0.35, 0.35), 6)

	damage_taken.emit(dmg, GameState.action_hp)
	_refresh_sprite()
	return dmg


func use_quick_slot(slot_idx: int) -> Dictionary:
	var item_code := ""
	if slot_idx >= 0 and slot_idx < GameState.quick_slots.size():
		item_code = str(GameState.quick_slots[slot_idx].get("code", ""))

	# Aturan 5A: Jika menggunakan Revive Herb di dekat rekan yang tumbang, bangkitkan rekan via server
	if item_code == "revive_herb" and GameState.is_ws_connected and _try_revive_nearby_partner(slot_idx):
		var rev_res := {"ok": true, "summary": "Revive Rekan!", "revive": true}
		quick_slot_used.emit(slot_idx, rev_res)
		return rev_res

	var result := GameState.use_quick_slot(slot_idx)
	if bool(result.get("ok", false)):
		if GameState.is_ws_connected and not item_code.is_empty():
			NetworkManager.send_quick_use_item(item_code)
		if AudioManager.has_method("play_named_sfx"):
			AudioManager.play_named_sfx("heal")
		var color := Color(0.45, 1.0, 0.58)
		if bool(result.get("buff_applied", false)):
			color = Color(1.0, 0.86, 0.38)
		_spawn_floating_notice(str(result.get("summary", "Digunakan!")), color)
		var host := get_parent()
		if host != null:
			MapVisualHelper.spawn_pixel_burst(host, position + Vector2(0, -6), color, 7)
	else:
		_spawn_floating_notice(str(result.get("message", "")), Color(1.0, 0.68, 0.45))
	quick_slot_used.emit(slot_idx, result)
	return result


func _try_revive_nearby_partner(slot_idx: int) -> bool:
	if slot_idx < 0 or slot_idx >= GameState.quick_slots.size():
		return false
	var slot: Dictionary = GameState.quick_slots[slot_idx]
	var qty := int(slot.get("qty", 0))
	if qty <= 0:
		return false
	for node in get_tree().get_nodes_in_group("remote_player"):
		if not is_instance_valid(node) or not (node is Node2D):
			continue
		var remote := node as Node2D
		if not remote.visible:
			continue
		if bool(remote.get("is_downed")) and global_position.distance_to(remote.global_position) <= 95.0:
			slot["qty"] = qty - 1
			GameState.quick_slots[slot_idx] = slot
			GameState.quick_slots_changed.emit()
			NetworkManager.send_player_revive()
			if AudioManager.has_method("play_named_sfx"):
				AudioManager.play_named_sfx("heal")
			_spawn_floating_notice("Revive Rekan!", Color(0.55, 1.0, 0.68))
			return true
	return false


func _on_player_downed_changed(is_downed: bool) -> void:
	if is_downed:
		_attack_anim_timer = 0.0
		_spawn_floating_notice("Tumbang!", Color(1.0, 0.35, 0.35))
	else:
		_iframe_timer = 1.0
		if sprite != null:
			sprite.modulate = Color.WHITE
	_refresh_sprite()


func _spawn_floating_notice(text: String, color: Color) -> void:
	if text.is_empty():
		return
	var host := get_parent()
	if host != null:
		MapVisualHelper.spawn_world_floating_text(host, position + Vector2(0, -28), text, color)


func _spawn_slash_arc_vfx(f_dir: Vector2) -> void:
	var host := get_parent()
	if host == null:
		return
	var slash := Polygon2D.new()
	slash.polygon = PackedVector2Array([
		Vector2(-3, -13),
		Vector2(6, -10),
		Vector2(13, -3),
		Vector2(14, 3),
		Vector2(6, 10),
		Vector2(-3, 13),
		Vector2(4, 5),
		Vector2(6, 0),
		Vector2(4, -5),
	])
	slash.color = WeaponVisualHelper.get_trail_color(_weapon_code, Color(1.0, 0.96, 0.72, 0.88))
	slash.position = position + (f_dir * 10.0) + Vector2(0, -4.0)
	slash.rotation = f_dir.angle()
	slash.scale = Vector2(0.75, 0.75)
	slash.z_index = 0
	host.add_child(slash)

	var tw := slash.create_tween()
	tw.tween_property(slash, "scale", Vector2(1.22, 1.15), 0.14)
	tw.parallel().tween_property(slash, "modulate:a", 0.0, 0.16)
	tw.tween_callback(slash.queue_free)


func _read_movement_input() -> Vector2:
	if touch_direction.length_squared() > 0.01:
		return touch_direction.normalized()
	return Input.get_vector("move_left", "move_right", "move_up", "move_down")


func _update_facing(dir: Vector2) -> void:
	var new_facing := facing
	if absf(dir.x) > absf(dir.y):
		new_facing = "right" if dir.x > 0.0 else "left"
	else:
		new_facing = "down" if dir.y > 0.0 else "up"

	if new_facing != facing:
		facing = new_facing
		_refresh_sprite()


func _refresh_sprite() -> void:
	if sprite == null:
		return
	if GameState.action_downed:
		sprite.flip_h = (facing == "left")
		sprite.frame_coords = Vector2i(2, 9)
		return

	if _attack_anim_timer > 0.0:
		var progress := 1.0 - (_attack_anim_timer / ATTACK_ANIM_SEC)
		var col := clampi(int(floor(progress * 4.0)), 0, 3)
		var atk_row := 6
		match facing:
			"down":
				atk_row = 6
				sprite.flip_h = false
			"right":
				atk_row = 7
				sprite.flip_h = false
			"left":
				atk_row = 7
				sprite.flip_h = true
			"up":
				atk_row = 8
				sprite.flip_h = false
		sprite.frame_coords = Vector2i(col, atk_row)
		return

	var row := 3 if is_moving else 0
	match facing:
		"down":
			sprite.flip_h = false
		"right":
			row += 1
			sprite.flip_h = false
		"left":
			row += 1
			sprite.flip_h = true
		"up":
			row += 2
			sprite.flip_h = false
	sprite.frame_coords = Vector2i(_step_frame % 6, row)


func _emit_network_sync(delta: float) -> void:
	_net_timer += delta
	if _net_timer < NETWORK_SEND_INTERVAL:
		return

	var pos_changed := global_position.distance_squared_to(_last_sent_pos) > 0.25
	var state_changed := is_moving != _last_sent_moving
	if pos_changed or state_changed:
		_net_timer = 0.0
		_last_sent_pos = global_position
		_last_sent_moving = is_moving
		moved_network_tick.emit(global_position, facing, is_moving)


func _spawn_footstep_dust() -> void:
	var host := get_parent()
	if host == null:
		return
	var puff := Sprite2D.new()
	puff.texture = DUST_SHEET
	puff.hframes = 4
	puff.vframes = 1
	puff.frame = 0
	puff.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	puff.position = position + Vector2(randf_range(-2.5, 2.5), 1.5)
	puff.scale = Vector2(0.85, 0.85)
	puff.modulate = Color(1.0, 1.0, 1.0, 0.72)
	puff.z_index = -1
	host.add_child(puff)

	var tw := puff.create_tween()
	tw.tween_property(puff, "frame", 3, 0.32)
	tw.parallel().tween_property(puff, "position:y", puff.position.y - 4.0, 0.34)
	tw.parallel().tween_property(puff, "modulate:a", 0.0, 0.34)
	tw.tween_callback(puff.queue_free)
