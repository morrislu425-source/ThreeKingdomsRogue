class_name RunDirector
extends RefCounted
## 一局征途的房间序列生成器。
## 纯逻辑、无节点依赖，便于在 headless 下做自动化测试。
## 注意：必须在 GameRNG.reset(seed) 之后调用 build_plan，才能复现同一局的房间表。

const ROOM_COUNT := 12
const ROOMS_PER_FLOOR := 4


## 第 index 间（0 起）的房间计划。按索引派生独立随机流，不依赖调用顺序。
static func build_plan(index: int) -> RoomPlan:
	var rng := GameRNG.fork(index)
	var plan := RoomPlan.new()
	plan.index = index
	plan.floor = int(index / ROOMS_PER_FLOOR) + 1

	var is_last := index == ROOM_COUNT - 1
	plan.is_boss = is_last
	plan.is_elite = not is_last and index > 0 and (index + 1) % ROOMS_PER_FLOOR == 0

	if plan.is_boss:
		plan.enemy_count = 1
		plan.hp_scale = 6.0
		plan.damage_scale = 1.6
	elif plan.is_elite:
		plan.enemy_count = 2
		plan.hp_scale = 2.2 + 0.15 * float(plan.floor - 1)
		plan.damage_scale = 1.2
	else:
		plan.enemy_count = 2 + plan.floor + rng.randi_range(0, 1)
		plan.hp_scale = 1.0 + 0.1 * float(plan.floor - 1)
		plan.damage_scale = 1.0 + 0.05 * float(plan.floor - 1)

	return plan


## 当前房间清空后是否还有下一间。
static func has_next(index: int) -> bool:
	return index + 1 < ROOM_COUNT
