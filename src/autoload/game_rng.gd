extends Node
## 全局随机服务（Autoload: GameRNG）
## 规则：游戏内一切随机都必须经过这里，保证同一 Seed 可以复现问题。

var seed_value: int = 0

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	reset(int(Time.get_unix_time_from_system()))


## 用指定种子重建随机序列。重开一局时调用。
func reset(p_seed: int) -> void:
	seed_value = p_seed
	_rng.seed = p_seed


func randf_range(from: float, to: float) -> float:
	return _rng.randf_range(from, to)


func randi_range(from: int, to: int) -> int:
	return _rng.randi_range(from, to)


## 在以 center 为中心的圆环内取一个点，用于刷怪点分布。
func random_point_in_ring(center: Vector2, min_radius: float, max_radius: float) -> Vector2:
	var angle := _rng.randf_range(0.0, TAU)
	var radius := _rng.randf_range(min_radius, max_radius)
	return center + Vector2(cos(angle), sin(angle)) * radius


## 派生一条独立随机流：结果只与当前 seed 和 stream_id 有关，不依赖调用顺序。
## 适合「按索引生成」的场景（房间表、词条池等）。
func fork(stream_id: int) -> RandomNumberGenerator:
	var forked := RandomNumberGenerator.new()
	forked.seed = seed_value * 7919 + stream_id * 104729
	return forked
