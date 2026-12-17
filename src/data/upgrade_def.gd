class_name UpgradeDef
extends Resource
## 清场后三选一的一条升级词条。
## 文字描述由 effects 自动生成，避免手写描述与实际数值不一致。

enum Rarity {
	COMMON,
	RARE,
	EPIC,
}

## 允许被词条修改的 PlayerStats 字段白名单，同时提供中文名。
const STAT_LABELS := {
	&"max_hp": "最大生命",
	&"move_speed": "移动速度",
	&"attack_damage": "攻击伤害",
	&"attack_cooldown": "攻击间隔",
	&"attack_reach": "攻击范围",
	&"knockback": "击退力",
	&"dash_speed": "冲刺速度",
	&"dash_cooldown": "冲刺冷却",
	&"invuln_after_hit": "受击无敌",
	&"skill_damage_multiplier": "技能伤害",
	&"skill_cooldown_multiplier": "技能冷却",
}

## 语义为「倍率」的字段：只允许百分比模式，且不能把冷却倍率压到 0 或负数。
const MULTIPLIER_STATS := [&"skill_damage_multiplier", &"skill_cooldown_multiplier"]

const RARITY_NAMES := {
	Rarity.COMMON: "普通",
	Rarity.RARE: "稀有",
	Rarity.EPIC: "史诗",
}

@export var id: StringName = &""
@export var display_name: String = ""
## 风味文案，纯表现层，不参与数值结算。
@export var flavor: String = ""
@export var rarity: Rarity = Rarity.COMMON
@export var effects: Array[UpgradeEffect] = []


## 由 effects 拼出的数值描述，例如「攻击伤害 +15%，攻击间隔 -10%」。
func summary() -> String:
	var parts := PackedStringArray()
	for effect in effects:
		if effect == null:
			continue
		parts.append(_format_effect(effect))
	return "，".join(parts)


func rarity_name() -> String:
	return String(RARITY_NAMES.get(rarity, "未知"))


func rarity_color() -> Color:
	match rarity:
		Rarity.EPIC:
			return Color(0.86, 0.54, 1.0)
		Rarity.RARE:
			return Color(0.44, 0.76, 1.0)
		_:
			return Color(0.84, 0.88, 0.94)


## 数据完整性检查：缺 id / 缺名字 / 没有效果 / 使用了未登记字段都算无效。
func is_valid() -> bool:
	if id == &"" or display_name == "" or effects.is_empty():
		return false
	for effect in effects:
		if effect == null or not STAT_LABELS.has(effect.stat):
			return false
		if effect.stat in MULTIPLIER_STATS:
			if effect.mode != UpgradeEffect.Mode.PERCENT:
				return false
			if effect.stat == &"skill_cooldown_multiplier" and effect.value <= -1.0:
				return false
	return true


func _format_effect(effect: UpgradeEffect) -> String:
	var label := String(STAT_LABELS.get(effect.stat, str(effect.stat)))
	if effect.mode == UpgradeEffect.Mode.FLAT:
		return "%s %+d" % [label, int(round(effect.value))]
	return "%s %+d%%" % [label, int(round(effect.value * 100.0))]
