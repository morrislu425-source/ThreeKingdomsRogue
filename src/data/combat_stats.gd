class_name CombatStats
extends Resource
## 战斗单位的基础数值。玩家与敌人都从这里派生，便于统一调参。

@export var display_name: String = "无名"
@export var max_hp: float = 100.0
@export var move_speed: float = 220.0
@export var attack_damage: float = 12.0
@export var attack_cooldown: float = 0.4
@export var attack_reach: float = 46.0
@export var knockback: float = 240.0
