class_name PlayerStats
extends CombatStats
## 玩家数值配置。

@export var dash_speed: float = 620.0
@export var dash_duration: float = 0.14
@export var dash_cooldown: float = 0.8
@export var invuln_after_hit: float = 0.6
@export var body_color: Color = Color(0.36, 0.62, 1.0)
## 技能伤害倍率（1.0 = 原始倍率），由词条调整。
@export var skill_damage_multiplier: float = 1.0
## 技能冷却倍率（1.0 = 原始冷却，越小越快），由词条调整。
@export var skill_cooldown_multiplier: float = 1.0
