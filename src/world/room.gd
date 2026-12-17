class_name Room
extends Node2D
## 房间：按 RoomPlan 刷怪、统计剩余敌人、全部清空时发出信号。
## 房间本身的生成计划由 RunDirector 产出，这里只负责执行，方便后续替换关卡形态。

signal all_enemies_defeated
signal enemy_count_changed(remaining: int, total: int)

const BOSS_SCALE := 1.7

@export var enemy_scene: PackedScene
@export var enemy_stats: EnemyStats
@export var enemy_count: int = 4
@export var arena_radius: float = 360.0
@export var spawn_min_radius: float = 200.0

var _player: Player = null
var _plan: RoomPlan = null
var _enemies: Array[Enemy] = []
var _total: int = 0


func setup(player: Player, plan: RoomPlan = null) -> void:
	_player = player
	_plan = plan
	if plan != null:
		enemy_count = maxi(1, plan.enemy_count)
	_total = enemy_count
	for i in range(_total):
		_spawn_enemy(i)
	enemy_count_changed.emit(_enemies.size(), _total)


func get_remaining() -> int:
	return _enemies.size()


func get_plan() -> RoomPlan:
	return _plan


func _make_stats() -> EnemyStats:
	if enemy_stats == null:
		return null
	if _plan == null:
		return enemy_stats
	var scaled: EnemyStats = enemy_stats.duplicate()
	scaled.max_hp = enemy_stats.max_hp * _plan.hp_scale
	scaled.attack_damage = enemy_stats.attack_damage * _plan.damage_scale
	if _plan.is_boss:
		scaled.body_color = Color(0.92, 0.16, 0.52)
		scaled.attack_reach = enemy_stats.attack_reach * 1.3
		scaled.move_speed = enemy_stats.move_speed * 0.85
	elif _plan.is_elite:
		scaled.body_color = enemy_stats.body_color.lerp(Color(1.0, 0.62, 0.2), 0.4)
	return scaled


func _spawn_enemy(index: int) -> void:
	if enemy_scene == null:
		push_error("[Room] 未配置 enemy_scene")
		return
	var enemy: Enemy = enemy_scene.instantiate()
	var stats := _make_stats()
	if stats != null:
		enemy.stats = stats
	if _plan != null and _plan.is_boss:
		enemy.scale = Vector2(BOSS_SCALE, BOSS_SCALE)
	var center := _player.global_position if _player != null else Vector2.ZERO
	var spawn_position := GameRNG.random_point_in_ring(center, spawn_min_radius, arena_radius - 30.0)
	enemy.name = "Enemy%d" % index
	add_child(enemy)
	enemy.global_position = spawn_position
	enemy.setup(_player)
	enemy.died.connect(_on_enemy_died)
	_enemies.append(enemy)


func _on_enemy_died(enemy: Enemy) -> void:
	_enemies.erase(enemy)
	enemy_count_changed.emit(_enemies.size(), _total)
	if _enemies.is_empty():
		all_enemies_defeated.emit()


func _draw() -> void:
	# 占位场地：几何图形，不是正式美术资源
	var floor_color := Color(0.10, 0.11, 0.14)
	var edge_color := Color(0.28, 0.38, 0.48)
	if _plan != null and _plan.is_boss:
		floor_color = Color(0.16, 0.08, 0.12)
		edge_color = Color(0.62, 0.16, 0.34)
	elif _plan != null and _plan.is_elite:
		floor_color = Color(0.14, 0.12, 0.09)
		edge_color = Color(0.62, 0.46, 0.20)

	draw_circle(Vector2.ZERO, arena_radius, floor_color)
	draw_arc(Vector2.ZERO, arena_radius, 0.0, TAU, 96, edge_color, 3.0)
	var step := 96.0
	var lines := int(arena_radius / step)
	for i in range(-lines, lines + 1):
		var offset := i * step
		var half := sqrt(maxf(0.0, arena_radius * arena_radius - offset * offset))
		draw_line(
			Vector2(offset, -half), Vector2(offset, half), Color(1.0, 1.0, 1.0, 0.035), 1.0
		)
		draw_line(
			Vector2(-half, offset), Vector2(half, offset), Color(1.0, 1.0, 1.0, 0.035), 1.0
		)
