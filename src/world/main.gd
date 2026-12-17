extends Node2D
## 入口场景：装配 Room / Player / HUD，驱动一局征途的房间推进。
## 一局 = RunDirector.ROOM_COUNT 个房间；清空后先三选一词条，再进入下一间。
## 玩家血量与已获得词条跨房间保留。

const PLAYER_SCENE := preload("res://src/actors/player/player.tscn")
const ROOM_SCENE := preload("res://src/world/room.tscn")
const HUD_SCENE := preload("res://src/ui/hud.tscn")
const PICKER_SCENE := preload("res://src/ui/upgrade_picker.tscn")
const UPGRADE_POOL: UpgradePool = preload("res://src/data/resources/upgrade_pool.tres")

const CLEAR_DELAY := 1.1
const CLEAR_HEAL_RATIO := 0.2
const CHOICE_COUNT := 3

var _room: Room = null
var _player: Player = null
var _hud: Hud = null
var _picker: UpgradePicker = null
var _seed_value: int = 0
var _room_index: int = 0
var _run_over: bool = false
var _run_token: int = 0
var _upgrade_names: Array[String] = []


func _ready() -> void:
	_start_run(_resolve_seed())


func _process(_delta: float) -> void:
	if InputService.is_restart_just_pressed():
		_start_run(int(Time.get_unix_time_from_system()) & 0x7FFFFFFF)


func _resolve_seed() -> int:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			return int(arg.split("=")[1])
	return int(Time.get_unix_time_from_system()) & 0x7FFFFFFF


func _start_run(seed_value: int) -> void:
	# 先让上一次的异步流程失效，再清理节点，避免清场回调在重开瞬间继续推进
	_run_token += 1
	_clear()
	GameRNG.reset(seed_value)
	_seed_value = seed_value
	_run_over = false
	_room_index = 0

	_hud = HUD_SCENE.instantiate()
	add_child(_hud)
	_hud.set_seed(seed_value)
	_hud.set_upgrades(_upgrade_names)

	_player = PLAYER_SCENE.instantiate()
	if _player.stats == null:
		push_error("[Main] 玩家场景缺少 PlayerStats 资源")
	else:
		# 在进入场景树之前连接，确保 _ready 里发出的初始血量不丢失
		_player.hp_changed.connect(_hud.on_player_hp)
		_player.died.connect(_on_player_died)
	add_child(_player)
	_player.global_position = Vector2.ZERO
	_hud.bind_skills(_player)

	_enter_room(0)


func _enter_room(index: int) -> void:
	_room_index = index
	if _room != null:
		remove_child(_room)
		_room.queue_free()
		_room = null

	var plan := RunDirector.build_plan(index)
	_room = ROOM_SCENE.instantiate()
	_room.enemy_count_changed.connect(_hud.on_enemy_count)
	_room.all_enemies_defeated.connect(_on_room_cleared)
	add_child(_room)
	_room.setup(_player, plan)
	_hud.on_room_changed(plan, RunDirector.ROOM_COUNT)


func _clear() -> void:
	if _picker != null:
		# 唤醒可能挂在词条选择上的协程，防止重开后留下悬挂的等待
		_picker.upgrade_chosen.emit(null)
		_close_picker()
	var tree := get_tree()
	if tree != null:
		tree.paused = false
	_upgrade_names.clear()
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_room = null
	_player = null
	_hud = null


func _on_player_died() -> void:
	if _run_over:
		return
	_run_over = true
	if _hud != null:
		_hud.show_banner("战败 · 第 %d 间 · 按 R 重开" % (_room_index + 1))


func _on_room_cleared() -> void:
	if _run_over:
		return
	var cleared_index := _room_index
	var token := _run_token

	if not RunDirector.has_next(cleared_index):
		_run_over = true
		if _hud != null:
			_hud.show_banner("征途完成 · 按 R 重开")
		return

	if _hud != null:
		_hud.show_banner("第 %d 间已清空" % (cleared_index + 1))
	await get_tree().create_timer(CLEAR_DELAY).timeout

	if _aborted(token, cleared_index):
		return

	if _player != null and _player.stats != null:
		_player.heal(_player.stats.max_hp * CLEAR_HEAL_RATIO)
	if _hud != null:
		_hud.clear_banner()

	await _offer_upgrade(cleared_index)

	if _aborted(token, cleared_index):
		return
	_enter_room(cleared_index + 1)


## 弹出三选一词条并等待玩家选择。整棵树在等待期间暂停，选完恢复。
func _offer_upgrade(room_index: int) -> void:
	var choices := UpgradeRoller.roll(UPGRADE_POOL, CHOICE_COUNT, room_index)
	if choices.is_empty():
		push_warning("[Main] 第 %d 间没有可用词条，跳过本间的升级选择" % (room_index + 1))
		return

	_picker = PICKER_SCENE.instantiate()
	_picker.name = "UpgradePicker"
	add_child(_picker)

	var token := _run_token
	_picker.open(choices)
	var tree := get_tree()
	tree.paused = true

	var chosen: UpgradeDef = await _picker.upgrade_chosen

	tree = get_tree()
	if tree != null:
		tree.paused = false
	_close_picker()

	if not is_inside_tree() or _run_over or _run_token != token:
		return
	if chosen == null or _player == null or _player.stats == null:
		return

	_player.apply_upgraded_stats(UpgradeApplier.apply(_player.stats, chosen))
	_upgrade_names.append(chosen.display_name)
	if _hud != null:
		_hud.set_upgrades(_upgrade_names)


func _close_picker() -> void:
	if _picker == null:
		return
	if _picker.get_parent() == self:
		remove_child(_picker)
	_picker.queue_free()
	_picker = null


## 一次 await 之后，局面是否已经不再属于发起它的那次调用。
func _aborted(token: int, index: int) -> bool:
	return not is_inside_tree() or _run_over or _run_token != token or _room_index != index
