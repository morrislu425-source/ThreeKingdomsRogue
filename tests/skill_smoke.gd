extends Node2D
## 主动技能冒烟测试（数据合法性 / 输入动作 / 冷却 / 命中范围 / 朝向 / 击退 / HUD 接入）
## 运行：Godot_v4.8-stable_win64_console.exe --headless --path . res://tests/skill_smoke.tscn
## 退出码：0 = 全部通过，1 = 存在失败

const PLAYER_SCENE := preload("res://src/actors/player/player.tscn")
const ENEMY_SCENE := preload("res://src/actors/enemy/enemy.tscn")
const SKILL_A_PATH := "res://src/data/resources/skills/xuan_feng_zhan.tres"
const SKILL_B_PATH := "res://src/data/resources/skills/po_zhen_ci.tres"

var _failures: Array[String] = []


func _ready() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	_test_skill_defs()
	_test_input_actions()
	_test_input_virtual_consume()
	await _test_player_skills()
	await _test_skill_upgrades_affect_cast()
	await _test_hud_binding()
	_report()


func _check(condition: bool, case_name: String, detail: String = "") -> void:
	if condition:
		print("[PASS] ", case_name)
	else:
		_failures.append(case_name)
		print("[FAIL] ", case_name, "  ", detail)


## 不调用 setup()：敌人没有目标，保持 IDLE 静止，位置完全由测试决定，结果可复现。
func _add_enemy(pos: Vector2) -> Enemy:
	var enemy: Enemy = ENEMY_SCENE.instantiate()
	add_child(enemy)
	enemy.global_position = pos
	return enemy


func _test_skill_defs() -> void:
	var a := load(SKILL_A_PATH) as SkillDef
	var b := load(SKILL_B_PATH) as SkillDef
	_check(a != null and b != null, "两个技能资源可加载")
	if a == null or b == null:
		return
	_check(a.is_valid() and b.is_valid(), "技能配置合法（id / 名称 / 冷却 / 倍率 / 半径）")
	_check(a.id != b.id, "技能 id 不重复", "%s vs %s" % [String(a.id), String(b.id)])
	_check(a.display_name != "" and b.display_name != "", "技能有中文名称")
	_check(a.describe() != "" and b.describe() != "", "技能描述非空", "%s | %s" % [a.describe(), b.describe()])
	_check(
		a.mode == SkillDef.Mode.AOE_SELF and b.mode == SkillDef.Mode.FRONT,
		"两个技能分别覆盖自身范围与前向突刺"
	)


func _test_input_actions() -> void:
	_check(
		InputMap.has_action("skill_1") and InputMap.has_action("skill_2"),
		"InputMap 已注册 skill_1 / skill_2"
	)
	_check(
		InputService.REQUIRED_ACTIONS.has("skill_1") and InputService.REQUIRED_ACTIONS.has("skill_2"),
		"InputService 必需动作包含技能动作"
	)
	_check(
		InputMap.action_get_events("skill_1").size() > 0
			and InputMap.action_get_events("skill_2").size() > 0,
		"两个技能动作都绑定了按键"
	)


func _test_input_virtual_consume() -> void:
	InputService.virtual_skill_just_pressed[0] = true
	var first := InputService.is_skill_just_pressed(0)
	var second := InputService.is_skill_just_pressed(0)
	_check(first and not second, "虚拟技能按键一次性消费", "%s / %s" % [str(first), str(second)])
	InputService.virtual_skill_just_pressed[0] = false
	InputService.virtual_skill_just_pressed[1] = false


func _test_player_skills() -> void:
	var player: Player = PLAYER_SCENE.instantiate()
	add_child(player)
	player.global_position = Vector2.ZERO
	await get_tree().physics_frame

	var defs := player.get_skills()
	_check(defs.size() == 2, "玩家默认配置 2 个主动技能", str(defs.size()))
	if defs.size() < 2:
		player.queue_free()
		return
	var def_a: SkillDef = defs[0]
	var def_b: SkillDef = defs[1]
	_check(player.is_skill_ready(0) and player.is_skill_ready(1), "开局两个技能均就绪")

	# --- 旋风斩（AOE_SELF）：左右两个近处目标 + 一个范围外目标 ---
	var near_right := _add_enemy(Vector2(60, 0))
	var near_left := _add_enemy(Vector2(-60, 0))
	var far_enemy := _add_enemy(Vector2(320, 0))
	await get_tree().physics_frame
	await get_tree().physics_frame

	var hp_r := near_right.get_hp()
	var hp_l := near_left.get_hp()
	var hp_f := far_enemy.get_hp()
	var expected_a := player.stats.attack_damage * def_a.damage_scale

	var cast_a: bool = player._try_skill(0)
	_check(cast_a, "旋风斩可释放")
	_check(
		is_equal_approx(near_right.get_hp(), hp_r - expected_a)
			and is_equal_approx(near_left.get_hp(), hp_l - expected_a),
		"旋风斩命中自身范围全部敌人并结算倍率伤害",
		"%s/%s vs %s" % [str(near_right.get_hp()), str(near_left.get_hp()), str(hp_r - expected_a)]
	)
	_check(is_equal_approx(far_enemy.get_hp(), hp_f), "旋风斩不命中范围外敌人", str(far_enemy.get_hp()))
	_check(
		near_right._knock_vel.x > 0.0 and near_left._knock_vel.x < 0.0,
		"旋风斩把敌人向外击退",
		"%s / %s" % [str(near_right._knock_vel), str(near_left._knock_vel)]
	)
	_check(
		is_equal_approx(player.get_skill_cooldown(0), def_a.cooldown) and not player.is_skill_ready(0),
		"释放后进入完整冷却并标记未就绪",
		str(player.get_skill_cooldown(0))
	)

	var hp_r_after := near_right.get_hp()
	var cast_again: bool = player._try_skill(0)
	_check(
		not cast_again and is_equal_approx(near_right.get_hp(), hp_r_after),
		"冷却期间无法再次释放",
		"cast=%s hp=%s" % [str(cast_again), str(near_right.get_hp())]
	)

	# 冷却缩短到 0.03 秒，跑几帧物理后应恢复就绪
	player._skill_cds[0] = 0.03
	for i in range(4):
		await get_tree().physics_frame
	_check(player.is_skill_ready(0), "冷却随时间递减后恢复就绪", str(player.get_skill_cooldown(0)))

	# --- 破阵突刺（FRONT）：只打朝向一侧 ---
	var front_enemy := _add_enemy(Vector2(95, 0))
	var back_enemy := _add_enemy(Vector2(-95, 0))
	await get_tree().physics_frame
	await get_tree().physics_frame
	player._facing = Vector2.RIGHT
	var front_hp_before := front_enemy.get_hp()
	var back_hp := back_enemy.get_hp()
	var expected_b := player.stats.attack_damage * def_b.damage_scale

	var cast_b: bool = player._try_skill(1)
	_check(cast_b, "破阵突刺可释放")
	_check(
		is_equal_approx(front_enemy.get_hp(), front_hp_before - expected_b),
		"破阵突刺命中朝向前方敌人",
		"%s -> %s" % [str(front_hp_before), str(front_enemy.get_hp())]
	)
	_check(is_equal_approx(back_enemy.get_hp(), back_hp), "破阵突刺不命中背后敌人", str(back_enemy.get_hp()))

	# --- 死亡后不可释放 ---
	player._skill_cds[0] = 0.0
	player._invuln = 0.0
	player.take_damage(99999.0, Vector2.LEFT, 0.0)
	_check(not player.is_alive(), "玩家已被击杀（校验死亡状态用）")
	_check(not player._try_skill(0), "死亡后无法释放技能")

	for child in get_children():
		if child is Enemy or child is Player:
			child.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame


func _test_skill_upgrades_affect_cast() -> void:
	var player: Player = PLAYER_SCENE.instantiate()
	add_child(player)
	player.global_position = Vector2.ZERO
	await get_tree().physics_frame

	var defs := player.get_skills()
	var def_a: SkillDef = defs[0] if not defs.is_empty() else null
	var dmg_upgrade := load("res://src/data/resources/upgrades/zhan_yi.tres") as UpgradeDef
	var cd_upgrade := load("res://src/data/resources/upgrades/ju_qi.tres") as UpgradeDef
	if def_a == null or dmg_upgrade == null or cd_upgrade == null:
		_check(false, "技能与技能词条资源可用")
		player.queue_free()
		return

	var upgraded := UpgradeApplier.apply(player.stats, dmg_upgrade)
	upgraded = UpgradeApplier.apply(upgraded, cd_upgrade)
	player.apply_upgraded_stats(upgraded)

	var enemy := _add_enemy(Vector2(60, 0))
	await get_tree().physics_frame
	await get_tree().physics_frame
	var hp_before := enemy.get_hp()
	var expected_damage := (
		player.stats.attack_damage * def_a.damage_scale * player.stats.skill_damage_multiplier
	)
	var cast_ok: bool = player._try_skill(0)
	_check(cast_ok, "带技能词条后仍可释放技能")
	_check(
		is_equal_approx(enemy.get_hp(), hp_before - expected_damage),
		"技能伤害词条实际放大技能伤害",
		"%s -> %s (期望伤害 %s)" % [str(hp_before), str(enemy.get_hp()), str(expected_damage)]
	)
	_check(
		is_equal_approx(
			player.get_skill_cooldown(0), def_a.cooldown * player.stats.skill_cooldown_multiplier
		),
		"技能冷却词条实际缩短冷却时间",
		"%s vs %s" % [
			str(player.get_skill_cooldown(0)),
			str(def_a.cooldown * player.stats.skill_cooldown_multiplier),
		]
	)
	_check(
		is_equal_approx(player.get_skill_cooldown_ratio(0), 1.0),
		"HUD 冷却比例按缩短后的冷却计算",
		str(player.get_skill_cooldown_ratio(0))
	)

	for child in get_children():
		if child is Enemy or child is Player:
			child.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame


func _test_hud_binding() -> void:
	var main: Node = load("res://src/world/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame

	var hud := main.get_node_or_null("Hud") as Hud
	var player := main.get_node_or_null("Player") as Player
	_check(hud != null and player != null, "入口场景包含 Hud 与 Player")
	if hud == null or player == null:
		main.queue_free()
		return

	var text_ready := hud.get_skill_status_text(0)
	_check(
		text_ready.contains("旋风斩") and text_ready.contains("就绪"),
		"HUD 技能栏初始显示技能名与就绪",
		text_ready
	)
	_check(
		hud.get_skill_status_text(1).contains("破阵突刺"),
		"HUD 第二个技能槽显示破阵突刺",
		hud.get_skill_status_text(1)
	)

	player._try_skill(0)
	await get_tree().process_frame
	await get_tree().process_frame
	var text_cd := hud.get_skill_status_text(0)
	_check(
		text_cd.contains("旋风斩") and not text_cd.contains("就绪"),
		"释放后 HUD 切换为冷却读秒",
		text_cd
	)

	main.queue_free()
	await get_tree().process_frame
	get_tree().paused = false


func _report() -> void:
	if _failures.is_empty():
		print("SKILL_TEST_RESULT: ALL_PASS")
		get_tree().quit(0)
	else:
		print("SKILL_TEST_RESULT: FAILURES=", _failures.size(), " ", str(_failures))
		get_tree().quit(1)
