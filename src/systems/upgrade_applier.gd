class_name UpgradeApplier
extends RefCounted
## 把词条的 effects 结算到一份 PlayerStats 副本上。
## 绝不修改传入的资源本身：.tres 在多个实例间共享，直接改会污染后续对局。

const MIN_MOVE_SPEED := 60.0
const MIN_ATTACK_DAMAGE := 1.0
const MIN_ATTACK_INTERVAL := 0.08
const MIN_ATTACK_REACH := 20.0
const MIN_DASH_SPEED := 120.0
const MIN_DASH_COOLDOWN := 0.1
const MAX_INVULN := 3.0
const MIN_SKILL_DAMAGE_MULT := 0.2
const MIN_SKILL_COOLDOWN_MULT := 0.2
const MAX_SKILL_COOLDOWN_MULT := 3.0


## 返回升级后的新 PlayerStats。base 为 null 时返回 null。
static func apply(base: PlayerStats, def: UpgradeDef) -> PlayerStats:
	if base == null:
		return null
	var result := base.duplicate() as PlayerStats
	if result == null:
		push_error("[UpgradeApplier] PlayerStats 复制失败")
		return null
	if def == null:
		return result

	for effect in def.effects:
		if effect == null:
			continue
		if not UpgradeDef.STAT_LABELS.has(effect.stat):
			push_error("[UpgradeApplier] 词条 %s 使用了未登记的字段 %s" % [def.id, str(effect.stat)])
			continue
		var current := float(result.get(effect.stat))
		var next := current + effect.value
		if effect.mode == UpgradeEffect.Mode.PERCENT:
			next = current * (1.0 + effect.value)
		result.set(effect.stat, _clamp_stat(effect.stat, next))
	return result


## 防止叠加后出现负数移速、零冷却之类的破坏性数值。
static func _clamp_stat(stat: StringName, value: float) -> float:
	match stat:
		&"max_hp":
			return maxf(1.0, value)
		&"move_speed":
			return maxf(MIN_MOVE_SPEED, value)
		&"attack_damage":
			return maxf(MIN_ATTACK_DAMAGE, value)
		&"attack_cooldown":
			return clampf(value, MIN_ATTACK_INTERVAL, 10.0)
		&"attack_reach":
			return maxf(MIN_ATTACK_REACH, value)
		&"knockback":
			return maxf(0.0, value)
		&"dash_speed":
			return maxf(MIN_DASH_SPEED, value)
		&"dash_cooldown":
			return clampf(value, MIN_DASH_COOLDOWN, 10.0)
		&"invuln_after_hit":
			return clampf(value, 0.0, MAX_INVULN)
		&"skill_damage_multiplier":
			return maxf(MIN_SKILL_DAMAGE_MULT, value)
		&"skill_cooldown_multiplier":
			return clampf(value, MIN_SKILL_COOLDOWN_MULT, MAX_SKILL_COOLDOWN_MULT)
	return value
