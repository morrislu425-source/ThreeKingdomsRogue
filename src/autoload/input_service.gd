extends Node
## 输入服务（Autoload: InputService）
## 规则：业务代码只读语义动作，不直接判断按键。
## 未来接入手柄/触屏时，只需在此追加映射或注入虚拟输入，不改业务代码。

const MOVE_LEFT := "move_left"
const MOVE_RIGHT := "move_right"
const MOVE_UP := "move_up"
const MOVE_DOWN := "move_down"
const ATTACK := "attack"
const DASH := "dash"
const SKILL_1 := "skill_1"
const SKILL_2 := "skill_2"
const RESTART := "restart"

## 技能槽顺序，索引即技能槽编号。
const SKILL_ACTIONS := [SKILL_1, SKILL_2]

const REQUIRED_ACTIONS := [
	MOVE_LEFT, MOVE_RIGHT, MOVE_UP, MOVE_DOWN, ATTACK, DASH, SKILL_1, SKILL_2, RESTART
]

## 触屏虚拟摇杆注入的位移向量（-1..1），默认零。接虚拟摇杆时写这个值。
var virtual_move: Vector2 = Vector2.ZERO
## 触屏按钮的「持续按住」状态。
var virtual_attack_pressed: bool = false
## 触屏按钮的「本帧刚按下」一次性标记，读取后自动清零。
var virtual_attack_just_pressed: bool = false
var virtual_dash_just_pressed: bool = false
## 触屏技能按钮的「本帧刚按下」一次性标记，读取后自动清零。索引对应技能槽。
var virtual_skill_just_pressed: Array[bool] = [false, false]


func _ready() -> void:
	var missing := []
	for action in REQUIRED_ACTIONS:
		if not InputMap.has_action(action):
			missing.append(action)
	if not missing.is_empty():
		push_error("[InputService] InputMap 缺少动作：%s" % str(missing))
		assert(false, "InputMap 配置缺失，请检查 project.godot 的 [input] 段")


## 归一化后的移动向量，保证斜向不加速。
func get_move_vector() -> Vector2:
	var combined := Input.get_vector(MOVE_LEFT, MOVE_RIGHT, MOVE_UP, MOVE_DOWN) + virtual_move
	if combined.length() > 1.0:
		combined = combined.normalized()
	return combined


func is_attack_pressed() -> bool:
	return Input.is_action_pressed(ATTACK) or virtual_attack_pressed


func is_attack_just_pressed() -> bool:
	var pressed := Input.is_action_just_pressed(ATTACK) or virtual_attack_just_pressed
	virtual_attack_just_pressed = false
	return pressed


func is_dash_just_pressed() -> bool:
	var pressed := Input.is_action_just_pressed(DASH) or virtual_dash_just_pressed
	virtual_dash_just_pressed = false
	return pressed


## 技能槽 slot（0 起始）是否本帧刚按下。读取后虚拟注入标记自动清零。
func is_skill_just_pressed(slot: int) -> bool:
	if slot < 0 or slot >= SKILL_ACTIONS.size():
		return false
	var pressed := Input.is_action_just_pressed(SKILL_ACTIONS[slot])
	if slot < virtual_skill_just_pressed.size():
		pressed = pressed or virtual_skill_just_pressed[slot]
		virtual_skill_just_pressed[slot] = false
	return pressed


func is_restart_just_pressed() -> bool:
	return Input.is_action_just_pressed(RESTART)
