extends Node2D
## 升级词条冒烟测试（数据合法性 / Seed 复现 / 数值结算 / 界面接入）
## 运行：Godot_v4.8-stable_win64_console.exe --headless --path . res://tests/upgrade_smoke.tscn
## 退出码：0 = 全部通过，1 = 存在失败

const POOL_PATH := "res://src/data/resources/upgrade_pool.tres"
const PLAYER_STATS_PATH := "res://src/data/resources/player_zhaoyun.tres"

var _failures: Array[String] = []
var _pool: UpgradePool = null


func _ready() -> void:
	await get_tree().process_frame
	_test_pool_loaded()
	_test_defs_valid()
	_test_roll_reproducible()
	_test_roll_distinct()
	_test_roll_rarity_weighting()
	_test_applier_percent()
	_test_applier_flat()
	_test_applier_multi_effect()
	_test_applier_keeps_base_intact()
	_test_applier_clamps()
	_test_skill_upgrade_applier()
	_test_skill_cooldown_clamps()
	_test_multiplier_requires_percent()
	await _test_player_apply()
	await _test_layout_inside_viewport()
	await _test_main_offers_upgrade()
	_report()


func _check(condition: bool, case_name: String, detail: String = "") -> void:
	if condition:
		print("[PASS] ", case_name)
	else:
		_failures.append(case_name)
		print("[FAIL] ", case_name, "  ", detail)


func _base_stats() -> PlayerStats:
	return load(PLAYER_STATS_PATH) as PlayerStats


func _find_def(def_id: StringName) -> UpgradeDef:
	if _pool == null:
		return null
	for def in _pool.upgrades:
		if def != null and def.id == def_id:
			return def
	return null


func _ids(defs: Array[UpgradeDef]) -> Array:
	var out: Array = []
	for def in defs:
		out.append(String(def.id))
	return out


func _test_pool_loaded() -> void:
	_pool = load(POOL_PATH) as UpgradePool
	_check(_pool != null, "词条池资源可加载", POOL_PATH)
	if _pool == null:
		return
	_check(_pool.upgrades.size() >= 10, "词条池数量不少于 10", str(_pool.upgrades.size()))
	_check(_pool.valid_upgrades().size() == _pool.upgrades.size(), "词条池没有无效词条", str(_pool.valid_upgrades().size()))


func _test_defs_valid() -> void:
	if _pool == null:
		return
	var problems: Array[String] = []
	var seen := {}
	for def in _pool.upgrades:
		if def == null:
			problems.append("空引用")
			continue
		if not def.is_valid():
			problems.append("无效:" + String(def.id))
		if def.summary() == "":
			problems.append("无描述:" + String(def.id))
		if seen.has(def.id):
			problems.append("id 重复:" + String(def.id))
		seen[def.id] = true
	_check(problems.is_empty(), "所有词条 id 唯一、效果合法且有中文描述", str(problems))
	var epic := _find_def(&"wu_shuang")
	_check(epic != null and epic.rarity == UpgradeDef.Rarity.EPIC, "存在史诗词条无双")
	_check(epic != null and epic.rarity_name() == "史诗", "稀有度名称映射正确")


func _test_roll_reproducible() -> void:
	if _pool == null:
		return
	GameRNG.reset(20261216)
	var first := _ids(UpgradeRoller.roll(_pool, 3, 4))
	GameRNG.reset(20261216)
	var second := _ids(UpgradeRoller.roll(_pool, 3, 4))
	_check(first == second, "同 Seed 同房间抽到相同词条", "%s vs %s" % [str(first), str(second)])
	_check(first.size() == 3, "抽取数量为 3", str(first))
	var distinct := {}
	for s in range(8):
		GameRNG.reset(9000 + s)
		distinct[str(_ids(UpgradeRoller.roll(_pool, 3, 4)))] = true
	_check(distinct.size() > 1, "不同 Seed 会抽出不同组合", str(distinct.size()))


func _test_roll_distinct() -> void:
	if _pool == null:
		return
	var problem := ""
	for room in range(RunDirector.ROOM_COUNT):
		GameRNG.reset(777)
		var ids := _ids(UpgradeRoller.roll(_pool, 3, room))
		var unique := {}
		for id in ids:
			unique[id] = true
		if unique.size() != ids.size():
			problem = "第 %d 间: %s" % [room, str(ids)]
	_check(problem == "", "三选一内不出现重复词条", problem)


func _test_roll_rarity_weighting() -> void:
	if _pool == null:
		return
	var common := 0
	var rare := 0
	var epic := 0
	GameRNG.reset(4242)
	for i in range(300):
		for def in UpgradeRoller.roll(_pool, 3, i):
			match def.rarity:
				UpgradeDef.Rarity.COMMON:
					common += 1
				UpgradeDef.Rarity.RARE:
					rare += 1
				_:
					epic += 1
	_check(common > rare and rare > epic, "普通/稀有/史诗出现频率递减", "普通 %d 稀有 %d 史诗 %d" % [common, rare, epic])


func _test_applier_percent() -> void:
	var base := _base_stats()
	var def := _find_def(&"po_jun")
	if base == null or def == null:
		_check(false, "破军词条与玩家数值可用")
		return
	var next := UpgradeApplier.apply(base, def)
	_check(
		next != null and is_equal_approx(next.attack_damage, base.attack_damage * 1.15),
		"百分比词条按比例提升攻击伤害",
		"%s -> %s" % [str(base.attack_damage), str(next.attack_damage if next != null else -1.0)]
	)
	_check(next != null and is_equal_approx(next.max_hp, base.max_hp), "未涉及的字段保持不变")


func _test_applier_flat() -> void:
	var base := _base_stats()
	var def := _find_def(&"tie_gu")
	if base == null or def == null:
		_check(false, "铁骨词条可用")
		return
	var next := UpgradeApplier.apply(base, def)
	_check(
		next != null and is_equal_approx(next.max_hp, base.max_hp + 40.0),
		"固定值词条直接加在生命上限上",
		"%s -> %s" % [str(base.max_hp), str(next.max_hp if next != null else -1.0)]
	)


func _test_applier_multi_effect() -> void:
	var base := _base_stats()
	var def := _find_def(&"wu_shuang")
	if base == null or def == null:
		_check(false, "无双词条可用")
		return
	var next := UpgradeApplier.apply(base, def)
	var damage_ok := next != null and is_equal_approx(next.attack_damage, base.attack_damage * 1.45)
	var interval_ok := next != null and is_equal_approx(next.attack_cooldown, base.attack_cooldown * 0.85)
	_check(damage_ok, "多效果词条第一项生效（攻击伤害）")
	_check(interval_ok, "多效果词条第二项生效（攻击间隔）")


func _test_applier_keeps_base_intact() -> void:
	var base := _base_stats()
	var def := _find_def(&"jin_gang")
	if base == null or def == null:
		_check(false, "金刚词条可用")
		return
	var hp_before := base.max_hp
	var reach_before := base.attack_reach
	UpgradeApplier.apply(base, def)
	_check(
		is_equal_approx(base.max_hp, hp_before) and is_equal_approx(base.attack_reach, reach_before),
		"结算不修改共享的 .tres 资源",
		"max_hp=%s reach=%s" % [str(base.max_hp), str(base.attack_reach)]
	)


func _test_applier_clamps() -> void:
	var base := _base_stats()
	var def := _find_def(&"lian_ji")
	if base == null or def == null:
		_check(false, "连击词条可用")
		return
	var current := base
	for i in range(80):
		current = UpgradeApplier.apply(current, def)
	_check(
		current != null and current.attack_cooldown >= UpgradeApplier.MIN_ATTACK_INTERVAL,
		"攻击间隔叠加到极限后被钳制",
		str(current.attack_cooldown if current != null else -1.0)
	)


func _test_skill_upgrade_applier() -> void:
	var base := _base_stats()
	var def := _find_def(&"zhan_yi")
	if base == null or def == null:
		_check(false, "战意词条与玩家数值可用")
		return
	var next := UpgradeApplier.apply(base, def)
	_check(
		next != null and is_equal_approx(next.skill_damage_multiplier, 1.2),
		"技能伤害词条按倍率提升技能伤害",
		str(next.skill_damage_multiplier if next != null else -1.0)
	)
	_check(
		next != null and is_equal_approx(next.skill_cooldown_multiplier, 1.0),
		"技能伤害词条不影响技能冷却倍率"
	)

	var cd_def := _find_def(&"ju_qi")
	if cd_def == null:
		_check(false, "聚气词条可用")
		return
	var cd_next := UpgradeApplier.apply(base, cd_def)
	_check(
		cd_next != null and is_equal_approx(cd_next.skill_cooldown_multiplier, 0.88),
		"技能冷却词条按比例缩短冷却",
		str(cd_next.skill_cooldown_multiplier if cd_next != null else -1.0)
	)

	var epic := _find_def(&"tian_wei")
	if epic == null:
		_check(false, "天威词条可用")
		return
	var epic_next := UpgradeApplier.apply(base, epic)
	_check(
		epic_next != null
			and is_equal_approx(epic_next.skill_damage_multiplier, 1.6)
			and is_equal_approx(epic_next.skill_cooldown_multiplier, 0.75),
		"天威双效果同时生效（技能伤害 +60% / 技能冷却 -25%）",
		"%s / %s" % [
			str(epic_next.skill_damage_multiplier if epic_next != null else -1.0),
			str(epic_next.skill_cooldown_multiplier if epic_next != null else -1.0),
		]
	)


func _test_skill_cooldown_clamps() -> void:
	var base := _base_stats()
	var def := _find_def(&"ju_qi")
	if base == null or def == null:
		_check(false, "聚气词条可用")
		return
	var current := base
	for i in range(80):
		current = UpgradeApplier.apply(current, def)
	_check(
		current != null
			and current.skill_cooldown_multiplier >= UpgradeApplier.MIN_SKILL_COOLDOWN_MULT - 0.0001,
		"技能冷却倍率叠加到极限后被钳制",
		str(current.skill_cooldown_multiplier if current != null else -1.0)
	)


func _test_multiplier_requires_percent() -> void:
	var def := UpgradeDef.new()
	def.id = &"bad_flat"
	def.display_name = "非法固定值"
	var effect := UpgradeEffect.new()
	effect.stat = &"skill_damage_multiplier"
	effect.mode = UpgradeEffect.Mode.FLAT
	effect.value = 0.5
	def.effects.append(effect)
	_check(not def.is_valid(), "倍率型技能字段拒绝固定值模式", "FLAT 模式被错误接受")

	var bad_cd := UpgradeDef.new()
	bad_cd.id = &"bad_cd"
	bad_cd.display_name = "非法冷却"
	var cd_effect := UpgradeEffect.new()
	cd_effect.stat = &"skill_cooldown_multiplier"
	cd_effect.mode = UpgradeEffect.Mode.PERCENT
	cd_effect.value = -1.5
	bad_cd.effects.append(cd_effect)
	_check(not bad_cd.is_valid(), "技能冷却倍率拒绝压到 0 以下的数值", "value=-1.5 被错误接受")


func _test_player_apply() -> void:
	var player: Player = load("res://src/actors/player/player.tscn").instantiate()
	add_child(player)
	await get_tree().process_frame

	var max_before := player.stats.max_hp
	var hp_before := player.get_hp()
	var def := _find_def(&"tie_bi")
	if def == null:
		_check(false, "铁壁词条可用")
		player.queue_free()
		return
	player.apply_upgraded_stats(UpgradeApplier.apply(player.stats, def))
	_check(player.stats.max_hp > max_before, "词条提升玩家生命上限", "%s -> %s" % [str(max_before), str(player.stats.max_hp)])
	_check(player.get_hp() >= hp_before, "升级后当前血量不减少", "%s -> %s" % [str(hp_before), str(player.get_hp())])
	player.queue_free()
	await get_tree().process_frame


## 布局不越界：所有控件落在视口内，卡片内文字落在卡片内，三张卡不重叠、不压住标题与提示语。
func _test_layout_inside_viewport() -> void:
	if _pool == null:
		return
	GameRNG.reset(31337)
	var picker: UpgradePicker = load("res://src/ui/upgrade_picker.tscn").instantiate()
	add_child(picker)
	picker.open(UpgradeRoller.roll(_pool, 3, 0))
	await get_tree().process_frame
	await get_tree().process_frame

	var controls: Array[Control] = []
	_collect_controls(picker, controls)
	var view := get_viewport().get_visible_rect()
	print("[INFO] 本次布局视口 = ", view.size, "  窗口 = ", DisplayServer.window_get_size())
	var outside: Array[String] = []
	for control in controls:
		if not view.encloses(control.get_global_rect()):
			outside.append("%s %s" % [control.name, str(control.get_global_rect())])
	_check(outside.is_empty(), "词条界面所有控件都在视口内", str(outside))

	var cards := picker.get_node_or_null("Root/Margin/Stack/Cards") as Control
	_check(cards != null, "卡片行容器存在")
	if cards != null:
		var first_card := cards.get_child(0) as Control
		var expected_width := clampf(
			floorf((view.size.x - 2.0 * UpgradePicker.SCREEN_MARGIN - 2.0 * UpgradePicker.CARD_SEPARATION) / 3.0),
			UpgradePicker.CARD_MIN_WIDTH,
			UpgradePicker.CARD_MAX_WIDTH
		)
		print("[INFO] 卡片宽度 = ", first_card.size.x, "  期望 = ", expected_width)
		_check(
			first_card != null and is_equal_approx(first_card.size.x, expected_width),
			"卡片宽度按视口自适应",
			"实际 %s 期望 %s" % [str(first_card.size.x if first_card != null else -1.0), str(expected_width)]
		)

		var spill: Array[String] = []
		var previous_right := -100000.0
		for child in cards.get_children():
			var card := child as Control
			if card == null:
				continue
			if card.position.x < previous_right:
				spill.append("卡片重叠:" + String(card.name))
			previous_right = card.position.x + card.size.x
			var card_rect := card.get_global_rect()
			for inner in card.get_children():
				var inner_control := inner as Control
				if inner_control == null:
					continue
				if not card_rect.encloses(inner_control.get_global_rect()):
					spill.append("%s 超出 %s" % [inner_control.name, card.name])
		_check(spill.is_empty(), "卡片文字未溢出卡片且卡片互不重叠", str(spill))

		var title := cards.get_parent().get_node_or_null("Title") as Control
		var hint := cards.get_parent().get_node_or_null("Hint") as Control
		var ordered := true
		if title != null:
			ordered = ordered and title.get_global_rect().end.y <= cards.get_global_rect().position.y
		if hint != null:
			ordered = ordered and cards.get_global_rect().end.y <= hint.get_global_rect().position.y
		_check(ordered, "标题 / 卡片行 / 提示语纵向不重叠")

	picker.queue_free()
	await get_tree().process_frame


func _collect_controls(node: Node, out: Array[Control]) -> void:
	for child in node.get_children():
		var control := child as Control
		if control != null:
			out.append(control)
		_collect_controls(child, out)


func _test_main_offers_upgrade() -> void:
	var main: Node = load("res://src/world/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame

	var first_room := main.get_node_or_null("Room")
	if first_room == null:
		_check(false, "入口场景已生成首个房间")
		main.queue_free()
		return

	_kill_all(first_room)
	await get_tree().create_timer(1.4).timeout

	var picker := main.get_node_or_null("UpgradePicker")
	_check(picker != null, "清场后弹出三选一词条界面")
	_check(get_tree().paused, "词条界面打开时暂停游戏")
	if picker == null:
		main.queue_free()
		return

	var choices: Array = picker.get_choices()
	_check(choices.size() == 3, "词条界面提供 3 个选项", str(choices.size()))

	var player := main.get_node_or_null("Player") as Player
	var damage_before := player.stats.attack_damage if player != null else -1.0

	picker.choose_at(0)
	await get_tree().process_frame
	await get_tree().process_frame

	_check(main.get_node_or_null("UpgradePicker") == null, "选择后关闭词条界面")
	_check(not get_tree().paused, "选择后恢复游戏")
	var next_room := main.get_node_or_null("Room")
	_check(next_room != null and next_room != first_room, "选择词条后进入下一间")
	if player != null and choices.size() > 0:
		var picked: UpgradeDef = choices[0]
		var touched_damage := false
		for effect in picked.effects:
			if effect != null and effect.stat == &"attack_damage":
				touched_damage = true
		if touched_damage:
			_check(player.stats.attack_damage > damage_before, "所选词条已作用到玩家数值", "%s -> %s" % [str(damage_before), str(player.stats.attack_damage)])
		else:
			_check(player.stats.attack_damage == damage_before, "未涉及攻击伤害的词条不会改动该字段")

	main.queue_free()
	await get_tree().process_frame
	get_tree().paused = false


func _kill_all(room: Node) -> void:
	for child in room.get_children():
		if child is Enemy:
			child.take_damage(99999.0, Vector2.ZERO, 0.0)


func _report() -> void:
	if _failures.is_empty():
		print("UPGRADE_TEST_RESULT: ALL_PASS")
		get_tree().quit(0)
	else:
		print("UPGRADE_TEST_RESULT: FAILURES=", _failures.size(), " ", str(_failures))
		get_tree().quit(1)
