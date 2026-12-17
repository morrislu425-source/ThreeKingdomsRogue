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
var _room_label: Label
var _hp_fill: ColorRect
var _hp_label: Label
var _enemy_label: Label
var _seed_label: Label
var _upgrade_label: Label
var _banner: Label

const HP_BAR_WIDTH := 260.0
const HP_BAR_Y := 46.0


func _ready() -> void:
	_font = _load_ui_font()
	var root := Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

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


func show_banner(text_value: String) -> void:
	_banner.text = text_value


func clear_banner() -> void:
	_banner.text = ""
