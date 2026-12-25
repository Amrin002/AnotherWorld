extends Node2D
class_name PlayerProjectile

## Proyektil sihir Fireball pemain (AC-008): terbang lurus, jejak bara api, ledakan AoE saat mengenai monster.

var direction: Vector2 = Vector2.RIGHT
var speed: float = 185.0
var damage: int = 36
var is_crit: bool = false
var splash_radius: float = 34.0
var max_lifetime: float = 1.15
var tint: Color = Color(1.0, 0.48, 0.16)
var facing_name: String = "right"
var visual_only: bool = false

var _age: float = 0.0
var _trail_timer: float = 0.0
var _exploded: bool = false


static func spawn_fireball(
	parent_node: Node,
	start_pos: Vector2,
	dir: Vector2,
	dmg: int,
	crit: bool,
	facing_str: String,
	is_visual_only: bool = false
) -> PlayerProjectile:
	var proj := PlayerProjectile.new()
	proj.position = start_pos
	proj.direction = dir.normalized() if dir.length_squared() > 0.001 else Vector2.DOWN
	proj.damage = maxi(6, dmg)
	proj.is_crit = crit
	proj.facing_name = facing_str
	proj.visual_only = is_visual_only
	parent_node.add_child(proj)
	return proj


func _ready() -> void:
	z_index = 5
	rotation = direction.angle()
	var outer := Polygon2D.new()
	var pts_o := PackedVector2Array()
	var pts_i := PackedVector2Array()
	for i in range(10):
		var a := float(i) * TAU / 10.0
		pts_o.append(Vector2(cos(a) * 6.2, sin(a) * 5.2))
		pts_i.append(Vector2(cos(a) * 3.2, sin(a) * 2.8))
	outer.polygon = pts_o
	outer.color = Color(1.0, 0.40, 0.12, 0.94)
	add_child(outer)

	var inner := Polygon2D.new()
	inner.polygon = pts_i
	inner.color = Color(1.0, 0.94, 0.56, 0.98)
	add_child(inner)


func _physics_process(delta: float) -> void:
	if _exploded:
		return
	_age += delta
	if _age >= max_lifetime:
		_explode(null)
		return

	position += direction * speed * delta
	var pulse := 1.0 + sin(_age * 32.0) * 0.15
	scale = Vector2(pulse, pulse)

	_trail_timer += delta
	if _trail_timer >= 0.035:
		_trail_timer = 0.0
		_spawn_ember()

	for node in get_tree().get_nodes_in_group("action_enemies"):
		if not is_instance_valid(node) or not (node is Node2D):
			continue
		if node.has_method("is_alive") and not bool(node.call("is_alive")):
			continue
		var enemy := node as Node2D
		var enemy_rad := float(enemy.get("hit_radius")) if enemy.get("hit_radius") != null else 12.0
		if global_position.distance_to(enemy.global_position) <= enemy_rad + 8.0:
			_explode(enemy)
			return


func _explode(direct_enemy: Node2D) -> void:
	if _exploded:
		return
	_exploded = true

	var hit_mob_ids: Array = []
	var mob_positions: Dictionary = {}
	var hit_any := false

	if not visual_only:
		for node in get_tree().get_nodes_in_group("action_enemies"):
			if not is_instance_valid(node) or not (node is Node2D):
				continue
			if node.has_method("is_alive") and not bool(node.call("is_alive")):
				continue
			var enemy := node as Node2D
			var enemy_rad := float(enemy.get("hit_radius")) if enemy.get("hit_radius") != null else 12.0
			var dist := global_position.distance_to(enemy.global_position)
			if enemy == direct_enemy or dist <= (splash_radius + enemy_rad):
				var kb_vec := enemy.global_position - global_position
				var kb_dir := kb_vec.normalized() if kb_vec.length_squared() > 0.01 else direction
				var net_id := str(enemy.get("mob_id")) if enemy.get("mob_id") != null else ""
				if not net_id.is_empty():
					hit_mob_ids.append(net_id)
					mob_positions[net_id] = {
						"x": snappedf(enemy.global_position.x, 0.1),
						"y": snappedf(enemy.global_position.y, 0.1),
					}
				if enemy.has_method("receive_hit"):
					enemy.call("receive_hit", damage, is_crit, kb_dir, 145.0)
				hit_any = true

		if hit_any and GameState.is_ws_connected:
			var floor_num := GameState.current_dungeon_floor if GameState.current_region == "ancient_depths" else 0
			NetworkManager.send_player_skill(
				GameState.current_region,
				floor_num,
				"fireball",
				facing_name,
				global_position,
				hit_mob_ids,
				mob_positions,
				true
			)

	var host := get_parent()
	if host != null:
		var blast := Polygon2D.new()
		var pts := PackedVector2Array()
		for i in range(14):
			var a := float(i) * TAU / 14.0
			pts.append(Vector2(cos(a) * splash_radius, sin(a) * splash_radius * 0.78))
		blast.polygon = pts
		blast.color = Color(1.0, 0.46, 0.14, 0.65)
		blast.position = position
		blast.scale = Vector2(0.30, 0.30)
		blast.z_index = 4
		host.add_child(blast)
		var tw := blast.create_tween()
		tw.tween_property(blast, "scale", Vector2(1.12, 1.12), 0.18)
		tw.parallel().tween_property(blast, "modulate:a", 0.0, 0.22)
		tw.tween_callback(blast.queue_free)
		MapVisualHelper.spawn_pixel_burst(host, position, Color(1.0, 0.72, 0.22), 10)

	if hit_any and AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("crit" if is_crit else "hit")

	queue_free()


func _spawn_ember() -> void:
	var host := get_parent()
	if host == null:
		return
	var dot := ColorRect.new()
	dot.size = Vector2(3.0, 3.0)
	dot.position = position + Vector2(randf_range(-2.0, 2.0), randf_range(-2.0, 2.0)) - Vector2(1.5, 1.5)
	dot.color = Color(1.0, 0.64, 0.18, 0.75)
	dot.z_index = 4
	host.add_child(dot)
	var tw := dot.create_tween()
	tw.tween_property(dot, "modulate:a", 0.0, 0.16)
	tw.tween_callback(dot.queue_free)
