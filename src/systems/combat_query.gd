class_name CombatQuery
extends RefCounted
## 一次性命中查询工具。
## 使用同步 shape query 而不是 Area2D 信号：同一帧内结果确定，便于自动化测试。

## 在 center 处以 radius 为半径查询碰撞体，返回命中字典数组（取 collider 字段）。
static func hit_circle(
	space_state: PhysicsDirectSpaceState2D,
	center: Vector2,
	radius: float,
	mask: int,
	max_results: int = 16
) -> Array:
	if space_state == null:
		return []
	var shape := CircleShape2D.new()
	shape.radius = maxf(1.0, radius)
	var params := PhysicsShapeQueryParameters2D.new()
	params.shape = shape
	params.transform = Transform2D(0.0, center)
	params.collision_mask = mask
	params.collide_with_bodies = true
	params.collide_with_areas = false
	return space_state.intersect_shape(params, max_results)


## 对命中结果批量结算伤害，跳过没有 take_damage 接口的对象与自身。
static func apply_damage(
	hits: Array,
	damage: float,
	direction: Vector2,
	force: float,
	ignore: Object = null
) -> int:
	var applied := 0
	for hit in hits:
		var other = hit.get("collider")
		if other == null or other == ignore:
			continue
		if not other.has_method("take_damage"):
			continue
		other.call("take_damage", damage, direction, force)
		applied += 1
	return applied


## 与 apply_damage 相同，但击退方向按「origin → 目标」逐个计算，用于以自身为中心的范围技能。
static func apply_damage_radial(
	hits: Array,
	damage: float,
	origin: Vector2,
	force: float,
	ignore: Object = null
) -> int:
	var applied := 0
	for hit in hits:
		var other = hit.get("collider")
		if other == null or other == ignore:
			continue
		if not other.has_method("take_damage"):
			continue
		var dir := Vector2.ZERO
		if other is Node2D:
			var offset: Vector2 = other.global_position - origin
			if offset.length() > 0.001:
				dir = offset.normalized()
		other.call("take_damage", damage, dir, force)
		applied += 1
	return applied
