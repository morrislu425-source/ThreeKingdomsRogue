class_name Enemy
extends CharacterBody2D
## 敌人：追击 / 前摇 / 出招 / 收招 的简单状态机。
## 数值来自 EnemyStats 资源。

signal died(enemy: Enemy)

const LAYER_PLAYER := 2
const KNOCK_DECAY := 1600.0

enum State { IDLE, CHASE, WINDUP, RECOVER, DEAD }

@export var stats: EnemyStats

var _hp: float = 0.0
var _state: State = State.IDLE
var _timer: float = 0.0
var _target: Player = null
var _facing: Vector2 = Vector2.DOWN
var _knock_vel: Vector2 = Vector2.ZERO
var _flash: float = 0.0

@onready var _body: Polygon2D = $Body
@onready var _tip: Polygon2D = $FacingTip


func _ready() -> void:
	if stats == null:
		push_error("[Enemy] 未配置 EnemyStats 资源")
		set_physics_process(false)
		return
	_hp = stats.max_hp
	_body.color = stats.body_color


func setup(target: Player) -> void:
	_target = target


func is_alive() -> bool:
	return _state != State.DEAD


func get_hp() -> float:
	return _hp


func _physics_process(delta: float) -> void:
	if _state == State.DEAD:
		return
	_flash = maxf(0.0, _flash - delta)

	var to_target := Vector2.ZERO
	var dist := INF
	if _target != null and is_instance_valid(_target):
		to_target = _target.global_position - global_position
		dist = to_target.length()
		if dist > 0.001:
			_facing = to_target.normalized()

	match _state:
		State.IDLE:
			velocity = Vector2.ZERO
			if dist <= stats.detect_range:
				_state = State.CHASE
		State.CHASE:
			if dist <= stats.attack_reach:
				_state = State.WINDUP
				_timer = stats.attack_windup
			else:
				velocity = _facing * stats.move_speed
		State.WINDUP:
			velocity = Vector2.ZERO
			_timer -= delta
			if _timer <= 0.0:
				_strike()
				_state = State.RECOVER
				_timer = stats.attack_recovery
		State.RECOVER:
			velocity = Vector2.ZERO
			_timer -= delta
			if _timer <= 0.0:
				_state = State.CHASE

	velocity += _knock_vel
	_knock_vel = _knock_vel.move_toward(Vector2.ZERO, KNOCK_DECAY * delta)
	move_and_slide()

	_tip.rotation = _facing.angle() - PI * 0.5
	var warn := 1.0 if _state == State.WINDUP else _flash
	_body.color = stats.body_color.lerp(Color(1.0, 0.72, 0.24), clampf(warn, 0.0, 1.0))


func _strike() -> void:
	if _target == null or not is_instance_valid(_target):
		return
	var center := global_position + _facing * (stats.attack_reach * 0.6)
	var hits := CombatQuery.hit_circle(
		get_world_2d().direct_space_state, center, stats.attack_reach * 0.8, LAYER_PLAYER
	)
	CombatQuery.apply_damage(hits, stats.attack_damage, _facing, stats.knockback, self)


## 与 Player 一致的受击接口。受击会打断前摇。
func take_damage(amount: float, direction: Vector2, force: float = 240.0) -> void:
	if _state == State.DEAD:
		return
	_hp -= amount
	_flash = 0.22
	_knock_vel = direction.normalized() * force
	if _state == State.WINDUP:
		_state = State.CHASE
	if _hp <= 0.0:
		_die()


func _die() -> void:
	_state = State.DEAD
	set_physics_process(false)
	died.emit(self)
	queue_free()
