extends Area2D

## Konverter titik spawn monster di peta menjadi ActionEnemy real-time (AC-002).
## Mempertahankan kompatibilitas scene lama (WhisperingForest.tscn) tanpa memecahkan node editor.

@export var monster_code: String = "forest_slime"
@export var display_name: String = "Forest Slime"
@export var body_color: Color = Color("#66bb6a")
@export var respawn_seconds: float = 14.0
@export var leash_radius: float = 90.0

const ActionEnemyScript := preload("res://scripts/entities/ActionEnemy.gd")


func _ready() -> void:
	monitoring = false
	monitorable = false
	visible = false
	call_deferred("_replace_with_action_enemy")


func _replace_with_action_enemy() -> void:
	var host := get_parent()
	if host != null:
		var net_id := "wf_%s" % monster_code
		if name == "SlimeSpawn":
			net_id = "wf_slime_1"
		elif name == "WolfSpawn":
			net_id = "wf_wolf_1"
		ActionEnemyScript.spawn_enemy(host, monster_code, position, respawn_seconds, leash_radius, net_id)
	queue_free()
