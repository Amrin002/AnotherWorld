extends Node2D
class_name EnemyProjectile

## Proyektil musuh/Boss yang bisa dihindari (AC-007): panah goblin atau bola sihir gelap.

var direction: Vector2 = Vector2.RIGHT
var speed: float = 128.0
var damage: int = 16
var mob_id: String = ""
var kind: String = "magic_orb"  # "magic_orb" | "arrow"
var tint: Color = Color(0.80, 0.44, 1.0)
var max_lifetime: float = 2.0
var hit_radius: float = 9.0

var _age: float = 0.0
var _trail_timer: float = 0.0
var _body_poly: Polygon2D = null
var _core_poly: Polygon2D = null


static func spawn_projectile(
	parent_node: Node,
	start_pos: Vector2,
	dir: Vector2,
	dmg: int,
	source_mob_id: String = "",
	proj_kind: String = "magic_orb",
	proj_color: Color = Color(0.80, 0.44, 1.0),
	proj_speed: float = 128.0
) -> EnemyProjectile:
	var proj := EnemyProjectile.new()
	proj.position = start_pos
	proj.direction = dir.normalized() if dir.length_squared() > 0.001 else Vector2.DOWN
	proj.damage = maxi(1, dmg)
	proj.mob_id = source_mob_id
	proj.kind = proj_kind
	proj.tint = proj_color
	proj.speed = proj_speed
	parent_node.add_child(proj)
	return proj


func _ready() -> void:
	z_index = 4
	rotation = direction.angle()
	_build_visual()


func _build_visual() -> void:
	_body_poly = Polygon2D.new()
	_core_poly = Polygon2D.new()
	if kind == "arrow":
		_body_poly.polygon = PackedVector2Array([
			Vector2(-7, -1.2),
			Vector2(4, -1.2),
			Vector2(4, -3.0),
			Vector2(8, 0.0),
			Vector2(4, 3.0),
			Vector2(4, 1.2),
			Vector2(-7, 1.2),
		])
		_body_poly.color = Color(0.82, 0.62, 0.36, 0.98)
		_core_poly.polygon = PackedVector2Array([
			Vector2(4, -2.2),
			Vector2(8, 0.0),
			Vector2(4, 2.2),
		])
		_core_poly.color = Color(0.92, 0.96, 1.0, 1.0)
	else:
		var outer := PackedVector2Array()
		var inner := PackedVector2Array()
		for i in range(8):
			var a := float(i) * TAU / 8.0
			outer.append(Vector2(cos(a) * 5.2, sin(a) * 5.2))
			inner.append(Vector2(cos(a) * 2.6, sin(a) * 2.6))
		_body_poly.polygon = outer
		_body_poly.color = Color(tint.r, tint.g, tint.b, 0.88)
		_core_poly.polygon = inner
		_core_poly.color = Color(1.0, 0.96, 1.0, 0.96)
	add_child(_body_poly)
	add_child(_core_poly)


func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= max_lifetime:
		queue_free()
		return

	position += direction * speed * delta
	if kind != "arrow":
		var pulse := 1.0 + sin(_age * 24.0) * 0.14
		scale = Vector2(pulse, pulse)

	_trail_timer += delta
	if _trail_timer >= 0.05:
		_trail_timer = 0.0
		_spawn_trail_dot()

	# Cek tabrakan dengan pemain lokal
	var players := get_tree().get_nodes_in_group("local_player")
	if not players.is_empty() and is_instance_valid(players[0]) and players[0] is Node2D:
		var p := players[0] as Node2D
		if not GameState.action_downed:
			var dist := global_position.distance_to(p.global_position)
			if dist <= hit_radius + 7.5:
				if p.has_method("take_damage"):
					p.call("take_damage", damage, global_position - direction * 8.0, mob_id)
				var host := get_parent()
				if host != null:
					MapVisualHelper.spawn_pixel_burst(host, position, tint, 6)
				queue_free()
				return


func _spawn_trail_dot() -> void:
	var host := get_parent()
	if host == null:
		return
	var dot := ColorRect.new()
	dot.size = Vector2(2.5, 2.5)
	dot.position = position - Vector2(1.25, 1.25)
	dot.color = Color(tint.r, tint.g, tint.b, 0.65)
	dot.z_index = 3
	host.add_child(dot)
	var tw := dot.create_tween()
	tw.tween_property(dot, "modulate:a", 0.0, 0.16)
	tw.tween_callback(dot.queue_free)
