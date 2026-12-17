class_name RoomPlan
extends Resource
## 单个房间的生成计划。由 RunDirector 按 Seed 产出，Room 只负责按计划执行。

@export var index: int = 0
@export var floor: int = 1
@export var enemy_count: int = 3
@export var hp_scale: float = 1.0
@export var damage_scale: float = 1.0
@export var is_elite: bool = false
@export var is_boss: bool = false


func tag() -> String:
	if is_boss:
		return "BOSS"
	if is_elite:
		return "精英"
	return ""


func describe() -> String:
	return "第 %d 间 · 第 %d 层 · 敌人 %d" % [index + 1, floor, enemy_count]
