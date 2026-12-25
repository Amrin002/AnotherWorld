extends Node2D

## Visual karakter rekan co-op (Pemain ke-2) dengan lerp interpolation halus,
## animasi serangan pedang real-time (AC-004), serta pose Downed & interaksi [E] Revive Herb (5A).

@export var outfit_color: Color = Color("#3c6ea8")
@export var hair_color: Color = Color("#4a2d2d")

const PLAYER_SHEET: Texture2D = preload("res://assets/sprites/mystic_woods/characters/player.png")
const DUST_SHEET: Texture2D = preload("res://assets/sprites/mystic_woods/particles/dust_particles_01.png")
const InteractableZoneScript := preload("res://scripts/systems/InteractableZone.gd")
const INTERPOLATION_SPEED: float = 12.0
const WALK_ANIM_INTERVAL: float = 0.12
const DUST_SPAWN_INTERVAL: float = 0.24
const ATTACK_ANIM_SEC: float = 0.24

var target_position: Vector2 = Vector2.ZERO
var facing: String = "down"
var is_moving: bool = false
var is_downed: bool = false

var _anim_timer: float = 0.0
var _dust_timer: float = 0.0
var _step_frame: int = 0
var _attack_anim_timer: float = 0.0
var _spin_anim_timer: float = 0.0
var _revive_zone: Node2D = null
var _weapon_pivot: Node2D = null
var _weapon_sprite: Sprite2D = null
var _weapon_code: String = "wooden_sword"
var _weapon_bob_phase: float = 0.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var name_label: Label = $NameLabel


func _ready() -> void:
	add_to_group("remote_player")
	target_position = global_position
	if name_label != null:
		name_label.add_theme_font_size_override("font_size", 7)
		name_label.add_theme_color_override("font_color", Color(0.84, 0.96, 1.0))
		name_label.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.09))
		name_label.add_theme_constant_override("outline_size", 2)
	if get_node_or_null("FootShadow") == null:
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
	if sprite != null:
		sprite.texture = PLAYER_SHEET
		sprite.hframes = 6
		sprite.vframes = 10
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.modulate = Color.WHITE
	var rig := WeaponVisualHelper.create_weapon_rig(self, _weapon_code, 0.68)
	_weapon_pivot = rig["pivot"] as Node2D
	_weapon_sprite = rig["sprite"] as Sprite2D
	GameState.partner_appearance_changed.connect(_on_partner_appearance_changed)
	_apply_tinted_appearance()
	_refresh_sprite()
	_update_weapon_animation(0.0)


func apply_customization(custom: Dictionary) -> void:
	hair_color = CharacterAppearanceHelper.resolve_hair_color(custom)
	outfit_color = CharacterAppearanceHelper.resolve_outfit_color(custom)
	if is_node_ready():
		_apply_tinted_appearance()
		_refresh_sprite()


func _apply_tinted_appearance() -> void:
	if sprite == null:
		return
	sprite.texture = CharacterAppearanceHelper.get_tinted_player_sheet(outfit_color, hair_color)
	sprite.hframes = 6
	sprite.vframes = 10
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _on_partner_appearance_changed(partner_data: Dictionary) -> void:
	if partner_data.has("name") and name_label != null:
		name_label.text = str(partner_data["name"])
	var custom: Variant = partner_data.get("customization", null)
	if typeof(custom) == TYPE_DICTIONARY and not (custom as Dictionary).is_empty():
		apply_customization(custom as Dictionary)
	if partner_data.has("equipped_weapon") and partner_data["equipped_weapon"] != null:
		set_weapon_code(str(partner_data["equipped_weapon"]))


func apply_initial_state(data: Dictionary) -> void:
	var char_name := str(data.get("name", "Rekan"))
	if name_label != null:
		name_label.text = char_name
	var pos := Vector2(float(data.get("x", 176.0)), float(data.get("y", 152.0)))
	global_position = pos
	target_position = pos
	facing = str(data.get("facing", "down"))
	is_moving = bool(data.get("is_moving", false))
	var custom: Variant = data.get("customization", GameState.partner_state.get("customization", {}))
	if typeof(custom) == TYPE_DICTIONARY and not (custom as Dictionary).is_empty():
		apply_customization(custom as Dictionary)
	else:
		_apply_tinted_appearance()
	if data.has("equipped_weapon") and data["equipped_weapon"] != null:
		set_weapon_code(str(data["equipped_weapon"]))
	set_downed_state(bool(data.get("is_downed", false)))
	_refresh_sprite()
	_update_weapon_animation(0.0)


func apply_network_update(data: Dictionary) -> void:
	target_position = Vector2(float(data.get("x", target_position.x)), float(data.get("y", target_position.y)))
	var new_facing := str(data.get("facing", facing))
	is_moving = bool(data.get("is_moving", false))
	var custom: Variant = data.get("customization", null)
	if typeof(custom) == TYPE_DICTIONARY and not (custom as Dictionary).is_empty():
		apply_customization(custom as Dictionary)
	if data.has("is_downed"):
		set_downed_state(bool(data.get("is_downed", false)))
	if new_facing != facing:
		facing = new_facing
		_refresh_sprite()


func set_downed_state(downed: bool) -> void:
	if is_downed == downed:
		return
	is_downed = downed
	if is_downed:
		_attack_anim_timer = 0.0
		if _revive_zone == null or not is_instance_valid(_revive_zone):
			_revive_zone = InteractableZoneScript.create_zone(
				self,
				Vector2.ZERO,
				26.0,
				"Revive Rekan (Herb)",
				func():
					NetworkManager.send_player_revive()
					var host := get_parent()
					if host != null:
						MapVisualHelper.spawn_world_floating_text(host, position + Vector2(0, -24), "Revive Herb!", Color(0.55, 1.0, 0.65)),
				Vector2(0, -26)
			)
	else:
		if _revive_zone != null and is_instance_valid(_revive_zone):
			_revive_zone.queue_free()
			_revive_zone = null
	_refresh_sprite()


func set_weapon_code(code: String) -> void:
	var norm := WeaponVisualHelper.normalize_player_weapon(code)
	if norm == _weapon_code and _weapon_sprite != null and _weapon_sprite.texture != null:
		return
	_weapon_code = norm
	if _weapon_sprite != null and is_instance_valid(_weapon_sprite):
		_weapon_sprite.texture = WeaponVisualHelper.get_weapon_texture(_weapon_code)


func play_attack_animation(atk_facing: String, weapon_code: String = "") -> void:
	if is_downed:
		return
	if not atk_facing.is_empty():
		facing = atk_facing
	if not weapon_code.is_empty():
		set_weapon_code(weapon_code)
	_attack_anim_timer = ATTACK_ANIM_SEC
	_refresh_sprite()
	_update_weapon_animation(0.0)
	_spawn_remote_slash_vfx(_facing_to_vec(facing))


func play_skill_animation(skill_code: String, skill_facing: String, weapon_code: String = "") -> void:
	if is_downed:
		return
	if not skill_facing.is_empty():
		facing = skill_facing
	if not weapon_code.is_empty():
		set_weapon_code(weapon_code)
	var f_dir := _facing_to_vec(facing)
	match skill_code:
		"whirlwind":
			_spin_anim_timer = 0.28
			_attack_anim_timer = ATTACK_ANIM_SEC
			_spawn_remote_whirlwind_vfx()
			if AudioManager.has_method("play_named_sfx"):
				AudioManager.play_named_sfx("whirlwind")
		"fireball":
			_attack_anim_timer = 0.20
			var host := get_parent()
			if host != null:
				PlayerProjectile.spawn_fireball(host, position + (f_dir * 10.0) + Vector2(0, -4.0), f_dir, 0, false, facing, true)
			if AudioManager.has_method("play_named_sfx"):
				AudioManager.play_named_sfx("fireball")
		"healing_light":
			_spawn_remote_healing_light_vfx()
			if AudioManager.has_method("play_named_sfx"):
				AudioManager.play_named_sfx("heal")
		_:
			play_attack_animation(facing, weapon_code)
	_refresh_sprite()
	_update_weapon_animation(0.0)


func _facing_to_vec(f: String) -> Vector2:
	match f:
		"up":
			return Vector2.UP
		"left":
			return Vector2.LEFT
		"right":
			return Vector2.RIGHT
		_:
			return Vector2.DOWN


func _physics_process(delta: float) -> void:
	global_position = global_position.lerp(target_position, minf(1.0, delta * INTERPOLATION_SPEED))

	if _spin_anim_timer > 0.0:
		_spin_anim_timer = maxf(0.0, _spin_anim_timer - delta)

	if _attack_anim_timer > 0.0:
		_attack_anim_timer = maxf(0.0, _attack_anim_timer - delta)
		_refresh_sprite()
		_update_weapon_animation(delta)
		return

	if is_downed:
		_refresh_sprite()
		_update_weapon_animation(delta)
		return

	var still_gliding := global_position.distance_squared_to(target_position) > 1.5
	if visible and (is_moving or still_gliding):
		_anim_timer += delta
		if _anim_timer >= WALK_ANIM_INTERVAL:
			_anim_timer = 0.0
			_step_frame = (_step_frame + 1) % 6
			_refresh_sprite()
		_dust_timer += delta
		if _dust_timer >= DUST_SPAWN_INTERVAL:
			_dust_timer = 0.0
			_spawn_footstep_dust()
	elif _step_frame != 0:
		_step_frame = 0
		_anim_timer = 0.0
		_dust_timer = 0.0
		_refresh_sprite()
	else:
		_dust_timer = 0.0

	_update_weapon_animation(delta)


func _update_weapon_animation(delta: float) -> void:
	if _weapon_pivot == null or _weapon_sprite == null:
		return
	if is_downed:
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
		WeaponVisualHelper.update_player_swing_pose(_weapon_pivot, _facing_to_vec(facing), progress, 2.55)
	else:
		var moving_now := is_moving or (global_position.distance_squared_to(target_position) > 1.5)
		_weapon_bob_phase += delta * (9.5 if moving_now else 3.2)
		WeaponVisualHelper.update_player_idle_pose(_weapon_pivot, _weapon_sprite, facing, _weapon_bob_phase, moving_now)


func _spawn_remote_slash_vfx(f_dir: Vector2) -> void:
	var host := get_parent()
	if host == null:
		return
	var slash := Polygon2D.new()
	slash.polygon = PackedVector2Array([
		Vector2(-3, -12),
		Vector2(5, -9),
		Vector2(12, -3),
		Vector2(13, 3),
		Vector2(5, 9),
		Vector2(-3, 12),
		Vector2(4, 5),
		Vector2(5, 0),
		Vector2(4, -5),
	])
	slash.color = WeaponVisualHelper.get_trail_color(_weapon_code, Color(0.68, 0.92, 1.0, 0.80))
	slash.position = position + (f_dir * 10.0) + Vector2(0, -4.0)
	slash.rotation = f_dir.angle()
	slash.scale = Vector2(0.75, 0.75)
	slash.z_index = 0
	host.add_child(slash)

	var tw := slash.create_tween()
	tw.tween_property(slash, "scale", Vector2(1.18, 1.12), 0.14)
	tw.parallel().tween_property(slash, "modulate:a", 0.0, 0.16)
	tw.tween_callback(slash.queue_free)


func _spawn_remote_whirlwind_vfx() -> void:
	var host := get_parent()
	if host == null:
		return
	var ring := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in range(18):
		var a := float(i) * TAU / 18.0
		pts.append(Vector2(cos(a) * 42.0, sin(a) * 32.0))
	ring.polygon = pts
	var base_col := WeaponVisualHelper.get_trail_color(_weapon_code, Color(0.68, 0.92, 1.0, 0.80))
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
	MapVisualHelper.spawn_pixel_burst(host, position + Vector2(0, -3.0), base_col, 8)


func _spawn_remote_healing_light_vfx() -> void:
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
	MapVisualHelper.spawn_pixel_burst(host, position + Vector2(0, -4.0), Color(0.62, 1.0, 0.80), 9)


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
	puff.scale = Vector2(0.8, 0.8)
	puff.modulate = Color(0.85, 0.95, 1.0, 0.65)
	puff.z_index = -1
	host.add_child(puff)

	var tw := puff.create_tween()
	tw.tween_property(puff, "frame", 3, 0.30)
	tw.parallel().tween_property(puff, "position:y", puff.position.y - 3.5, 0.32)
	tw.parallel().tween_property(puff, "modulate:a", 0.0, 0.32)
	tw.tween_callback(puff.queue_free)


func _refresh_sprite() -> void:
	if sprite == null:
		return
	if is_downed:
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

	var moving_now := is_moving or (global_position.distance_squared_to(target_position) > 1.5)
	var row := 3 if moving_now else 0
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
