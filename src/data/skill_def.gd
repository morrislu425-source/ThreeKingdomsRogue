class_name SkillDef
extends Resource
## 主动技能配置。
## 伤害 = 玩家当前攻击伤害 × damage_scale，因此攻击力类词条会同步提升技能伤害。
## 文案由字段自动生成，避免「描述写的和实际数值不一致」。

enum Mode {
	AOE_SELF, ## 以自身为中心的范围伤害
	FRONT,    ## 朝当前朝向的前方范围伤害
}

@export var id: StringName = &""
@export var display_name: String = ""
@export var mode: Mode = Mode.AOE_SELF
@export var cooldown: float = 6.0
@export var damage_scale: float = 2.0
@export var radius: float = 110.0
## 仅 FRONT 模式使用：技能中心相对玩家的前移距离。
@export var forward_offset: float = 0.0
@export var knockback: float = 320.0
@export var color: Color = Color(1.0, 0.78, 0.36)


func is_valid() -> bool:
	if id == &"" or display_name == "":
		return false
	return cooldown > 0.0 and damage_scale > 0.0 and radius > 0.0 and forward_offset >= 0.0


## 技能命中圆的圆心。facing 为零向量时按向下处理，避免产生零向量。
func effect_center(origin: Vector2, facing: Vector2) -> Vector2:
	if mode == Mode.FRONT:
		var dir := facing.normalized() if facing.length() > 0.001 else Vector2.DOWN
		return origin + dir * forward_offset
	return origin


func describe() -> String:
	var shape_text := "自身范围" if mode == Mode.AOE_SELF else "前方范围"
	return "冷却 %.1f 秒 · 伤害 ×%.1f · %s %.0f" % [cooldown, damage_scale, shape_text, radius]
