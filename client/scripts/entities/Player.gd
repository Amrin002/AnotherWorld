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
const IFRAME_DURATION_SEC: float = 0.80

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
var _stamina_regen_delay: float = 0.0
var _iframe_timer: float = 0.0
var _knockback_velocity: Vector2 = Vector2.ZERO
var _attack_hitbox: Area2D = null
var _attack_hit_shape: CollisionShape2D = null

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
	if sprite != null:
		sprite.texture = PLAYER_SHEET
		sprite.hframes = 6
		sprite.vframes = 10
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	GameState.player_downed_changed.connect(_on_player_downed_changed)
	_refresh_sprite()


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
	shadow.position = Vector2(0, 3)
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


func set_character_identity(char_name: String, new_outfit: Color, new_hair: Color) -> void:
	display_name = char_name
	outfit_color = new_outfit
	hair_color = new_hair
	if is_node_ready():
		name_label.text = display_name
		_refresh_sprite()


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

	# Update timer combat & i-frames
	if _attack_cooldown > 0.0:
		_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	if _stamina_regen_delay > 0.0:
		_stamina_regen_delay = maxf(0.0, _stamina_regen_delay - delta)
	else:
		GameState.regen_combat_stamina(delta, STAMINA_REGEN_RATE)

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
	_refresh_sprite()

	var f_dir := get_facing_vector()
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
			if enemy_node.has_method("receive_hit"):
				enemy_node.call("receive_hit", dmg, is_crit, kb_dir, ATTACK_KNOCKBACK_FORCE)
			hit_any = true
			last_dmg = dmg
			last_crit = is_crit

	if hit_any and AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("crit" if last_crit else "hit")

	attack_performed.emit(hit_center, f_dir, last_dmg, last_crit)
	return true


func take_damage(raw_damage: int, from_pos: Vector2) -> int:
	if _iframe_timer > 0.0 or GameState.action_downed:
		return 0
	var dmg := GameState.apply_action_damage(raw_damage)
	if dmg <= 0:
		return 0

	_iframe_timer = IFRAME_DURATION_SEC
	var push := global_position - from_pos
	var kb_dir := push.normalized() if push.length_squared() > 0.01 else -get_facing_vector()
	_knockback_velocity = kb_dir * 145.0

	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("hurt")

	var host := get_parent()
	if host != null:
		MapVisualHelper.spawn_world_floating_text(host, position + Vector2(0, -18), "-%d" % dmg, Color(1.0, 0.36, 0.36))
		MapVisualHelper.spawn_pixel_burst(host, position + Vector2(0, -6), Color(1.0, 0.35, 0.35), 6)

	damage_taken.emit(dmg, GameState.action_hp)
	_refresh_sprite()
	return dmg


func use_quick_slot(slot_idx: int) -> Dictionary:
	var result := GameState.use_quick_slot(slot_idx)
	if bool(result.get("ok", false)):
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
		MapVisualHelper.spawn_world_floating_text(host, position + Vector2(0, -22), text, color)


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
	slash.color = Color(1.0, 0.96, 0.72, 0.88)
	slash.position = position + (f_dir * 13.0) + Vector2(0, -3)
	slash.rotation = f_dir.angle()
	slash.scale = Vector2(0.75, 0.75)
	slash.z_index = 4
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
	puff.position = position + Vector2(randf_range(-2.5, 2.5), 2.5)
	puff.scale = Vector2(0.85, 0.85)
	puff.modulate = Color(1.0, 1.0, 1.0, 0.72)
	puff.z_index = -1
	host.add_child(puff)

	var tw := puff.create_tween()
	tw.tween_property(puff, "frame", 3, 0.32)
	tw.parallel().tween_property(puff, "position:y", puff.position.y - 4.0, 0.34)
	tw.parallel().tween_property(puff, "modulate:a", 0.0, 0.34)
	tw.tween_callback(puff.queue_free)
