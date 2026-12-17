class_name UpgradePicker
extends CanvasLayer
## 清场后的三选一词条界面。
## 打开前由调用方暂停整棵树；本层 process_mode = ALWAYS，暂停时仍然可操作。
## 布局全部交给容器（Margin -> VBox 居中 -> HBox），不写死任何坐标，
## 因此窗口尺寸、语言文本长度变化都不会把卡片顶出屏幕。

signal upgrade_chosen(def: UpgradeDef)

const CARD_MAX_WIDTH := 300.0
const CARD_MIN_WIDTH := 200.0
const CARD_HEIGHT := 240.0
const CARD_SEPARATION := 28
const STACK_SEPARATION := 30
const SCREEN_MARGIN := 24
const CARD_PADDING := 18.0

const FONT_CANDIDATES := [
	"C:/Windows/Fonts/msyh.ttc",
	"C:/Windows/Fonts/msyhl.ttc",
	"C:/Windows/Fonts/simhei.ttf",
	"C:/Windows/Fonts/simsun.ttc"
]

var _choices: Array[UpgradeDef] = []
var _buttons: Array[Button] = []
var _cards: HBoxContainer = null
var _font: Font = null
var _done: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = _load_ui_font()

	var root := Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0.02, 0.03, 0.05, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)

	var margin := MarginContainer.new()
	margin.name = "Margin"
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, SCREEN_MARGIN)
	root.add_child(margin)

	# 纵向居中：无论上方 HUD 还是下方留白怎么变，整块内容都居中对齐
	var stack := VBoxContainer.new()
	stack.name = "Stack"
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", STACK_SEPARATION)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(stack)

	stack.add_child(_make_label("择一而学", "Title", 40, Color(1.0, 0.88, 0.5)))

	_cards = HBoxContainer.new()
	_cards.name = "Cards"
	_cards.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards.add_theme_constant_override("separation", CARD_SEPARATION)
	_cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(_cards)

	stack.add_child(
		_make_label("方向键切换 · Enter 确认 · 也可直接用鼠标/触屏点击", "Hint", 16, Color(0.62, 0.68, 0.78))
	)

	get_viewport().size_changed.connect(_fit_cards)


## 展示给定的词条并按需建卡。必须在节点进入场景树之后调用。
func open(choices: Array[UpgradeDef]) -> void:
	_choices = choices.duplicate()
	_done = false
	for i in range(_choices.size()):
		var button := _make_card(i, _choices[i])
		_cards.add_child(button)
		_buttons.append(button)
	_fit_cards()
	if not _buttons.is_empty():
		_buttons[0].grab_focus()


## 卡片宽度按当前视口自适应：三张并排刚好占满可用宽度。
## 上限是设计尺寸 300，下限是文字可读宽度 200；窄于此下限就会重新开始溢出。
## 宽度向下取整：引擎会把小数尺寸向上取整，三张累计后可能超出可用宽度。
func _fit_cards() -> void:
	if _cards == null:
		return
	var available := get_viewport().get_visible_rect().size.x - 2.0 * SCREEN_MARGIN
	var raw := (available - 2.0 * CARD_SEPARATION) / 3.0
	var width := clampf(floorf(raw), CARD_MIN_WIDTH, CARD_MAX_WIDTH)
	var card_size := Vector2(width, CARD_HEIGHT)
	for button in _buttons:
		button.custom_minimum_size = card_size


func get_choices() -> Array[UpgradeDef]:
	return _choices.duplicate()


## 选定第 index 项。键盘确认、鼠标点击与自动化测试都走这里。
func choose_at(index: int) -> void:
	if _done or index < 0 or index >= _choices.size():
		return
	_done = true
	upgrade_chosen.emit(_choices[index])


func _make_card(index: int, def: UpgradeDef) -> Button:
	var button := Button.new()
	button.name = "Card%d" % index
	button.custom_minimum_size = Vector2(CARD_MIN_WIDTH, CARD_HEIGHT)
	button.focus_mode = Control.FOCUS_ALL
	var border := def.rarity_color()
	button.add_theme_stylebox_override("normal", _make_box(Color(0.09, 0.10, 0.13, 0.96), border, 2))
	button.add_theme_stylebox_override("hover", _make_box(Color(0.16, 0.18, 0.24, 1.0), border, 3))
	button.add_theme_stylebox_override("pressed", _make_box(Color(0.20, 0.23, 0.30, 1.0), border, 3))
	button.add_theme_stylebox_override(
		"focus", _make_box(Color(0.16, 0.18, 0.24, 1.0), Color(1.0, 0.9, 0.55), 3)
	)
	button.pressed.connect(choose_at.bind(index))

	var content := VBoxContainer.new()
	content.name = "Content"
	content.set_anchors_preset(Control.PRESET_FULL_RECT)
	content.offset_left = CARD_PADDING
	content.offset_top = CARD_PADDING
	content.offset_right = -CARD_PADDING
	content.offset_bottom = -CARD_PADDING
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 10)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(content)

	content.add_child(_make_label(def.rarity_name(), "Rarity", 15, border))
	content.add_child(_make_label(def.display_name, "Name", 30, Color(1.0, 0.96, 0.88)))
	content.add_child(_make_label(def.summary(), "Summary", 19, Color(0.86, 0.92, 1.0), true))
	if def.flavor != "":
		content.add_child(_make_label(def.flavor, "Flavor", 14, Color(0.60, 0.66, 0.76), true))
	return button


func _make_box(bg: Color, border: Color, width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(12)
	return box


func _make_label(text_value: String, node_name: String, font_size: int, color: Color, wrap: bool = false) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = text_value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if _font != null:
		label.add_theme_font_override("font", _font)
	return label


func _load_ui_font() -> Font:
	for path in FONT_CANDIDATES:
		if FileAccess.file_exists(path):
			var file := FontFile.new()
			if file.load_dynamic_font(path) == OK:
				return file
	push_warning("[UpgradePicker] 未找到系统中文字体，词条界面中文可能显示为方块")
	return null
