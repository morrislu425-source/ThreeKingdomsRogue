extends Node2D
## 房间流程冒烟测试（纯逻辑，不依赖渲染）
## 运行：Godot_v4.8-stable_win64_console.exe --headless --path . res://tests/run_flow_smoke.tscn
## 退出码：0 = 全部通过，1 = 存在失败

var _failures: Array[String] = []


func _ready() -> void:
	await get_tree().process_frame
	_test_room_sequence_reproducible()
	_test_room_sequence_varies_with_seed()
	_test_difficulty_progression()
	_test_boss_and_elite_placement()
	await _test_room_clear_signal()
	await _test_main_advances_room()
	_report()


func _check(condition: bool, case_name: String, detail: String = "") -> void:
	if condition:
		print("[PASS] ", case_name)
	else:
		_failures.append(case_name)
		print("[FAIL] ", case_name, "  ", detail)


func _collect(seed_value: int) -> Array:
	GameRNG.reset(seed_value)
	var out: Array = []
	for i in range(RunDirector.ROOM_COUNT):
		var plan := RunDirector.build_plan(i)
		out.append([plan.enemy_count, plan.hp_scale, plan.damage_scale, plan.is_elite, plan.is_boss])
	return out


func _test_room_sequence_reproducible() -> void:
	var a := _collect(24680)
	var b := _collect(24680)
	_check(a == b, "同 Seed 房间序列一致", str(a) + " vs " + str(b))


func _test_room_sequence_varies_with_seed() -> void:
	var a := _collect(111)
	var b := _collect(222)
	_check(a != b, "不同 Seed 房间序列不同", "两个 Seed 生成了完全相同的房间表")


func _test_difficulty_progression() -> void:
	GameRNG.reset(999)
	var first := RunDirector.build_plan(0)
	var later := RunDirector.build_plan(RunDirector.ROOM_COUNT - 2)
	_check(later.hp_scale > first.hp_scale, "血量缩放随房间推进递增", "%s -> %s" % [str(first.hp_scale), str(later.hp_scale)])
	_check(later.floor > first.floor, "楼层随房间推进递增", "%d -> %d" % [first.floor, later.floor])
	_check(first.enemy_count >= 1, "首间敌人数不小于 1", str(first.enemy_count))


func _test_boss_and_elite_placement() -> void:
	GameRNG.reset(999)
	var boss_count := 0
	var elite_count := 0
	for i in range(RunDirector.ROOM_COUNT):
		var plan := RunDirector.build_plan(i)
		if plan.is_boss:
			boss_count += 1
		if plan.is_elite:
			elite_count += 1
	_check(boss_count == 1, "整局恰好一个 BOSS 房", str(boss_count))
	_check(elite_count > 0, "整局至少一个精英房", str(elite_count))
	_check(RunDirector.build_plan(RunDirector.ROOM_COUNT - 1).is_boss, "最后一间是 BOSS 房")
	_check(not RunDirector.has_next(RunDirector.ROOM_COUNT - 1), "最后一间没有下一间")
	_check(RunDirector.has_next(0), "首间存在下一间")


func _test_room_clear_signal() -> void:
	var room: Room = load("res://src/world/room.tscn").instantiate()
	add_child(room)
	GameRNG.reset(4321)
	var plan := RunDirector.build_plan(0)
	var cleared := [false]
	room.all_enemies_defeated.connect(func() -> void: cleared[0] = true)
	room.setup(null, plan)
	_check(room.get_remaining() == plan.enemy_count, "房间按计划刷出指定数量敌人", "%d vs %d" % [room.get_remaining(), plan.enemy_count])
	_kill_all(room)
	await get_tree().process_frame
	_check(cleared[0], "清空全部敌人后发出清场信号")
	_check(room.get_remaining() == 0, "清场后剩余敌人为 0", str(room.get_remaining()))
	room.queue_free()


func _test_main_advances_room() -> void:
	var main: Node = load("res://src/world/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame

	var first_room := main.get_node_or_null("Room")
	_check(first_room != null, "入口场景已生成首个房间")
	if first_room == null:
		main.queue_free()
		return
	var room_item := first_room as Node2D
	var player_item := main.get_node_or_null("Player") as Node2D
	_check(
		room_item != null and player_item != null and room_item.z_index < player_item.z_index,
		"房间地面绘制在玩家下层（角色不会被场地圆遮挡）",
		"room z=%d player z=%d" % [
			room_item.z_index if room_item != null else 999,
			player_item.z_index if player_item != null else 999,
		]
	)

	_kill_all(first_room)
	await get_tree().create_timer(1.4).timeout

	# 清场后会先弹出三选一词条，选第一项才继续推进下一间
	var picker := main.get_node_or_null("UpgradePicker")
	if picker != null:
		picker.choose_at(0)
	await get_tree().process_frame

	var next_room := main.get_node_or_null("Room")
	_check(next_room != null and next_room != first_room, "清场后自动进入下一间")
	_check(main.get_node_or_null("Player") != null, "跨房间保留玩家实例")
	main.queue_free()
	await get_tree().process_frame
	get_tree().paused = false


func _kill_all(room: Node) -> void:
	for child in room.get_children():
		if child is Enemy:
			child.take_damage(99999.0, Vector2.ZERO, 0.0)


func _report() -> void:
	if _failures.is_empty():
		print("RUN_FLOW_TEST_RESULT: ALL_PASS")
		get_tree().quit(0)
	else:
		print("RUN_FLOW_TEST_RESULT: FAILURES=", _failures.size(), " ", str(_failures))
		get_tree().quit(1)
