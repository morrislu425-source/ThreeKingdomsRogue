class_name Player
extends CharacterBody2D
## 玩家角色：移动 / 冲刺 / 方向性普攻 / 受击。
## 所有数值来自 PlayerStats 资源，输入来自 InputService。

signal hp_changed(current: float, maximum: float)
signal died

const LAYER_ENEMY := 4
const SLASH_DURATION := 0.14
const KNOCK_DECAY := 1800.0

@export var stats: PlayerStats

var _hp: float = 0.0
var _attack_cd: float = 0.0
var _invuln: float = 0.0
var _dash_time: float = 0.0
var _dash_cd: float = 0.0
var _dash_dir: Vector2 = Vector2.RIGHT
var _facing: Vector2 = Vector2.DOWN
var _knock_vel: Vector2 = Vector2.ZERO
var _slash_time: float = 0.0
var _dead: bool = false

@onready var _body: Polygon2D = $Body
@onready var _tip: Polygon2D = $FacingTip


func _ready() -> void:
	if stats == null:
		push_error("[Player] 未配置 PlayerStats 资源，角色将无法行动")
		set_physics_process(false)
		return
	_hp = stats.max_hp
	_body.color = stats.body_color
	hp_changed.emit(_hp, stats.max_hp)


func is_alive() -> bool:
	return not _dead


func get_hp() -> float:
	return _hp


func _physics_process(delta: float) -> void:
	_invuln = maxf(0.0, _invuln - delta)
	_attack_cd = maxf(0.0, _attack_cd - delta)
	_dash_cd = maxf(0.0, _dash_cd - delta)
	_dash_time = maxf(0.0, _dash_time - delta)
	_slash_time = maxf(0.0, _slash_time - delta)

	if _dead:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	var move := InputService.get_move_vector()
	if move.length() > 0.05:
		_facing = move.normalized()

	if InputService.is_dash_just_pressed():
		_try_dash(move)
	if InputService.is_attack_pressed():
		_try_attack()

	if _dash_time > 0.0:
		velocity = _dash_dir * stats.dash_speed
	else:
		velocity = move * stats.move_speed
	velocity += _knock_vel
	_knock_vel = _knock_vel.move_toward(Vector2.ZERO, KNOCK_DECAY * delta)
	move_and_slide()

	_tip.rotation = _facing.angle() - PI * 0.5
	var flicker := _invuln > 0.0 and int(_invuln * 14.0) % 2 == 0
	modulate.a = 0.45 if flicker else 1.0
	queue_redraw()


func _try_dash(move: Vector2) -> void:
	if _dash_cd > 0.0 or move.length() < 0.2:
		return
	_dash_time = stats.dash_duration
	_dash_cd = stats.dash_cooldown
	_dash_dir = move.normalized()
	_facing = _dash_dir
	_invuln = maxf(_invuln, stats.dash_duration)


func _try_attack() -> void:
	if _attack_cd > 0.0:
		return
	_attack_cd = stats.attack_cooldown
	_slash_time = SLASH_DURATION
	var center := global_position + _facing * (stats.attack_reach * 0.55)
	var hits := CombatQuery.hit_circle(
		get_world_2d().direct_space_state, center, stats.attack_reach * 0.75, LAYER_ENEMY
	)
	CombatQuery.apply_damage(hits, stats.attack_damage, _facing, stats.knockback, self)


## 统一受击接口，与 Enemy 保持一致，便于 CombatQuery 复用。
func take_damage(amount: float, direction: Vector2, force: float = 240.0) -> void:
	if _dead or _invuln > 0.0:
		return
	_hp = maxf(0.0, _hp - amount)
	_invuln = stats.invuln_after_hit
	_knock_vel = direction.normalized() * force
	hp_changed.emit(_hp, stats.max_hp)
	if _hp <= 0.0:
		_dead = true
		_body.color = Color(0.32, 0.32, 0.38)
		died.emit()


## 房间清空后的恢复。数值为原型阶段的占位值。
func heal(amount: float) -> void:
	if _dead or amount <= 0.0 or stats == null:
		return
	_hp = minf(stats.max_hp, _hp + amount)
	hp_changed.emit(_hp, stats.max_hp)


## 换上一份新的数值配置（词条升级）。
## 生命上限提升时把差额直接补进当前血量，避免升级后血条比例反而变低。
func apply_upgraded_stats(next: PlayerStats) -> void:
	if next == null or stats == null or _dead:
		return
	var previous_max := stats.max_hp
	stats = next
	var gained := maxf(0.0, next.max_hp - previous_max)
	_hp = clampf(_hp + gained, 1.0, next.max_hp)
	_body.color = next.body_color
	hp_changed.emit(_hp, next.max_hp)


func _draw() -> void:
	if _slash_time <= 0.0 or stats == null:
		return
	var t := _slash_time / SLASH_DURATION
	var base := _facing.angle()
	var spread := deg_to_rad(52.0)
	var radius := stats.attack_reach * (1.15 - 0.25 * t)
	var points := PackedVector2Array()
	points.append(Vector2.ZERO)
	var steps := 10
	for i in range(steps + 1):
		var a := base - spread + 2.0 * spread * (float(i) / float(steps))
		points.append(Vector2(cos(a), sin(a)) * radius)
	draw_colored_polygon(points, Color(1.0, 0.95, 0.72, 0.34 * t))
