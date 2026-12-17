extends Node2D
## 自动化冒烟测试（自建轻量断言，不依赖第三方框架）
## 运行：Godot_v4.8-stable_win64_console.exe --headless --path . res://tests/combat_smoke.tscn
## 退出码：0 = 全部通过，1 = 存在失败

const PLAYER_SCENE := preload("res://src/actors/player/player.tscn")
const ENEMY_SCENE := preload("res://src/actors/enemy/enemy.tscn")

var _failures: Array[String] = []


func _ready() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	_test_seed_reproducible()
	await _test_combat()
	_report()


func _check(condition: bool, case_name: String, detail: String = "") -> void:
	if condition:
		print("[PASS] ", case_name)
	else:
		_failures.append(case_name)
		print("[FAIL] ", case_name, "  ", detail)


func _test_seed_reproducible() -> void:
	GameRNG.reset(12345)
	var first: Array = [
		GameRNG.randi_range(0, 999), GameRNG.randi_range(0, 999), GameRNG.randi_range(0, 999)
	]
	GameRNG.reset(12345)
	var second: Array = [
		GameRNG.randi_range(0, 999), GameRNG.randi_range(0, 999), GameRNG.randi_range(0, 999)
	]
	_check(first == second, "同 Seed 随机序列可复现", str(first) + " vs " + str(second))


func _test_combat() -> void:
	var player: Player = PLAYER_SCENE.instantiate()
	add_child(player)
	player.global_position = Vector2.ZERO

	var enemy: Enemy = ENEMY_SCENE.instantiate()
	add_child(enemy)
	enemy.global_position = Vector2(0, 46)
	enemy.setup(player)

	await get_tree().physics_frame
	await get_tree().physics_frame

	_check(player.get_hp() > 0.0, "玩家初始血量大于 0", str(player.get_hp()))
	_check(enemy.get_hp() > 0.0, "敌人初始血量大于 0", str(enemy.get_hp()))

	var enemy_hp_before := enemy.get_hp()
	player._try_attack()
	await get_tree().physics_frame
	_check(
		enemy.get_hp() < enemy_hp_before,
		"玩家普攻对敌人造成伤害",
		"%s -> %s" % [str(enemy_hp_before), str(enemy.get_hp())]
	)

	var player_hp_before := player.get_hp()
	enemy._strike()
	await get_tree().physics_frame
	_check(
		player.get_hp() < player_hp_before,
		"敌人攻击对玩家造成伤害",
		"%s -> %s" % [str(player_hp_before), str(player.get_hp())]
	)

	# 无敌帧验证：连续两次受击只结算一次
	player._invuln = 0.0
	var hp_before_iframe := player.get_hp()
	player.take_damage(5.0, Vector2.LEFT, 0.0)
	var hp_mid := player.get_hp()
	player.take_damage(5.0, Vector2.LEFT, 0.0)
	_check(
		hp_mid < hp_before_iframe and is_equal_approx(player.get_hp(), hp_mid),
		"受击后无敌帧生效（连续两次只结算一次）",
		"%s -> %s -> %s" % [str(hp_before_iframe), str(hp_mid), str(player.get_hp())]
	)

	# 连续打到死亡，验证死亡链路与信号
	var died_flag := [false]
	player.died.connect(func() -> void: died_flag[0] = true)
	for i in range(10):
		if player.get_hp() <= 0.0:
			break
		player._invuln = 0.0
		player.take_damage(25.0, Vector2.LEFT, 200.0)
		await get_tree().physics_frame
	_check(player.get_hp() <= 0.0, "玩家可被击杀", str(player.get_hp()))
	_check(died_flag[0], "玩家死亡信号已触发")


func _report() -> void:
	if _failures.is_empty():
		print("SMOKE_TEST_RESULT: ALL_PASS")
		get_tree().quit(0)
	else:
		print("SMOKE_TEST_RESULT: FAILURES=", _failures.size(), " ", str(_failures))
		get_tree().quit(1)
