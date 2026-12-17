class_name Hud
extends CanvasLayer
## 战斗 HUD：血条、剩余敌人、Seed、状态横幅。
## 中文文本依赖系统字体，找不到时会 push_warning 并可能显示为方块（占位阶段已知限制）。

const FONT_CANDIDATES := [
	"C:/Windows/Fonts/msyh.ttc",
	"C:/Windows/Fonts/msyhl.ttc",
	"C:/Windows/Fonts/simhei.ttf",
	"C:/Windows/Fonts/simsun.ttc"
]

var _font: Font = null
var _root: Control = null
var _room_label: Label
var _hp_fill: ColorRect
var _hp_label: Label
var _enemy_label: Label
var _seed_label: Label
var _upgrade_label: Label
var _banner: Label
var _tracked_player: Player = null
var _skill_slots: Array[Dictionary] = []

const HP_BAR_WIDTH := 260.0
const HP_BAR_Y := 46.0
const SKILL_BAR_X := 24.0
const SKILL_BAR_Y := 648.0
const SKILL_SLOT_WIDTH := 232.0
const SKILL_SLOT_HEIGHT := 52.0
const SKILL_SLOT_GAP := 12.0
## 技能槽的键位提示（仅界面展示，实际输入走 InputService 语义动作）。
const SKILL_KEY_LABELS := ["Q", "E"]


func _ready() -> void:
	_font = _load_ui_font()
	var root := Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_root = root

	var hp_bg := ColorRect.new()
	hp_bg.color = Color(0.10, 0.11, 0.14, 0.85)
	hp_bg.position = Vector2(24, HP_BAR_Y)
	hp_bg.size = Vector2(HP_BAR_WIDTH, 20)
	root.add_child(hp_bg)

	_hp_fill = ColorRect.new()
	_hp_fill.color = Color(0.85, 0.26, 0.30)
	_hp_fill.position = Vector2(24, HP_BAR_Y)
	_hp_fill.size = Vector2(HP_BAR_WIDTH, 20)
	root.add_child(_hp_fill)

	_hp_label = _make_label(root, Vector2(24, HP_BAR_Y - 2.0), 16, Color(1, 1, 1))
	_hp_label.size = Vector2(HP_BAR_WIDTH, 24)
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_room_label = _make_label(root, Vector2(24, 18), 18, Color(1.0, 0.84, 0.42))
	_enemy_label = _make_label(root, Vector2(24, 74), 18, Color(0.85, 0.88, 0.95))
	_seed_label = _make_label(root, Vector2(24, 100), 14, Color(0.55, 0.62, 0.72))
	_upgrade_label = _make_label(root, Vector2(24, 124), 14, Color(0.78, 0.72, 0.52))

	_banner = _make_label(root, Vector2(0, 300), 34, Color(1.0, 0.92, 0.72))
	_banner.size = Vector2(1280, 48)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.text = ""


func _load_ui_font() -> Font:
	for path in FONT_CANDIDATES:
		if FileAccess.file_exists(path):
			var file := FontFile.new()
			var err := file.load_dynamic_font(path)
			if err == OK:
				return file
	push_warning("[Hud] 未找到系统中文字体，HUD 中文可能显示为方块")
	return null


func _make_label(parent: Control, pos: Vector2, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.position = pos
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if _font != null:
		label.add_theme_font_override("font", _font)
	parent.add_child(label)
	return label


func on_player_hp(current: float, maximum: float) -> void:
	var ratio := 0.0 if maximum <= 0.0 else clampf(current / maximum, 0.0, 1.0)
	_hp_fill.size = Vector2(HP_BAR_WIDTH * ratio, 20)
	_hp_label.text = "%d / %d" % [int(round(current)), int(round(maximum))]


func on_enemy_count(remaining: int, total: int) -> void:
	_enemy_label.text = "敌军 %d / %d" % [remaining, total]


func on_room_changed(plan: RoomPlan, total_rooms: int) -> void:
	var suffix := ""
	if plan.tag() != "":
		suffix = "  ·  " + plan.tag()
	_room_label.text = "第 %d / %d 间 · 第 %d 层%s" % [plan.index + 1, total_rooms, plan.floor, suffix]


func set_seed(seed_value: int) -> void:
	_seed_label.text = "Seed %d   ·   R 重开" % seed_value


## 本局已获得的词条名，按获取顺序展示。
func set_upgrades(names: Array[String]) -> void:
	if names.is_empty():
		_upgrade_label.text = "词条 0"
		return
	_upgrade_label.text = "词条 %d · %s" % [names.size(), " / ".join(PackedStringArray(names))]


## 绑定玩家的主动技能槽，按技能数量在左下角生成冷却条。
func bind_skills(player: Player) -> void:
	_tracked_player = player
	for entry in _skill_slots:
		var slot_node: Control = entry.get("root")
		if slot_node != null and is_instance_valid(slot_node):
			slot_node.queue_free()
	_skill_slots.clear()
	if player == null:
		return
	var defs := player.get_skills()
	for i in range(defs.size()):
		var def := defs[i]
		if def == null or not def.is_valid():
			continue
		_build_skill_slot(i, def)
	_refresh_skill_slots()


func _build_skill_slot(index: int, def: SkillDef) -> void:
	var slot := Control.new()
	slot.name = "Skill%d" % index
	slot.position = Vector2(SKILL_BAR_X + index * (SKILL_SLOT_WIDTH + SKILL_SLOT_GAP), SKILL_BAR_Y)
	slot.size = Vector2(SKILL_SLOT_WIDTH, SKILL_SLOT_HEIGHT)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(slot)

	var bg := ColorRect.new()
	bg.name = "Bg"
	bg.color = Color(0.09, 0.10, 0.13, 0.88)
	bg.size = Vector2(SKILL_SLOT_WIDTH, SKILL_SLOT_HEIGHT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(bg)

	var fill := ColorRect.new()
	fill.name = "Fill"
	fill.color = Color(def.color.r, def.color.g, def.color.b, 0.34)
	fill.size = Vector2(0.0, SKILL_SLOT_HEIGHT)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(fill)

	var label := _make_label(slot, Vector2(10, 0), 17, Color(1.0, 0.96, 0.86))
	label.name = "Label"
	label.size = Vector2(SKILL_SLOT_WIDTH - 20.0, SKILL_SLOT_HEIGHT)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	_skill_slots.append({"slot": index, "def": def, "fill": fill, "label": label, "root": slot})


func _refresh_skill_slots() -> void:
	if _tracked_player == null or not is_instance_valid(_tracked_player):
		return
	for entry in _skill_slots:
		_refresh_skill_slot(entry)


func _refresh_skill_slot(entry: Dictionary) -> void:
	var slot: int = entry["slot"]
	var def: SkillDef = entry["def"]
	var fill: ColorRect = entry["fill"]
	var label: Label = entry["label"]
	var cd := _tracked_player.get_skill_cooldown(slot)
	var ratio := _tracked_player.get_skill_cooldown_ratio(slot)
	fill.size = Vector2(SKILL_SLOT_WIDTH * ratio, SKILL_SLOT_HEIGHT)
	var key_hint := String(SKILL_KEY_LABELS[slot]) if slot < SKILL_KEY_LABELS.size() else str(slot + 1)
	if cd <= 0.0:
		label.text = "[%s] %s · 就绪" % [key_hint, def.display_name]
		label.modulate = Color(1, 1, 1, 1)
	else:
		label.text = "[%s] %s · %.1f 秒" % [key_hint, def.display_name, cd]
		label.modulate = Color(0.72, 0.76, 0.84, 1.0)


## 当前技能槽状态文本（调试与自动化测试读取）。
func get_skill_status_text(slot: int) -> String:
	for entry in _skill_slots:
		if int(entry["slot"]) == slot:
			return (entry["label"] as Label).text
	return ""


func _process(_delta: float) -> void:
	_refresh_skill_slots()


func show_banner(text_value: String) -> void:
	_banner.text = text_value


func clear_banner() -> void:
	_banner.text = ""
