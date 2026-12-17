class_name UpgradeEffect
extends Resource
## 单条数值改动：把 PlayerStats 的某个字段按固定值或百分比调整。
## 字段名受 UpgradeDef.STAT_LABELS 白名单约束，写错会在校验时被判定为无效词条。

enum Mode {
	FLAT,     ## 固定值加减
	PERCENT,  ## 相对当前值按比例增减
}

@export var stat: StringName = &"attack_damage"
@export var mode: Mode = Mode.PERCENT
@export var value: float = 0.1
