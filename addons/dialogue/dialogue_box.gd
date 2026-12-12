class_name DialogueBox
extends CanvasLayer
## 《旷野之息》风格对话框。
##
## 完全由代码构建 UI，不依赖任何 .tscn / 美术资源：
##   - 半透明深色面板 + 暖白描边，从底部滑入
##   - RichTextLabel 逐字显示（支持 BBCode）
##   - 每个字符触发轻微的音效，音高随机
##   - 选项列表，鼠标 / 键盘 / 手柄均可操作
##   - 打字中按确认键先「显示全文」，再按一次才进入下一句
##
## 一般不需要手动创建它：DialogueManager 会自动实例化并驱动。

signal typing_finished
signal advanced
signal choice_selected(index: int)

const TEXT_COLOR := Color(0.965, 0.955, 0.91)
const SPEAKER_COLOR := Color(0.96, 0.83, 0.52)
const HINT_COLOR := Color(0.74, 0.73, 0.67, 0.9)
const ACCENT := Color(0.96, 0.83, 0.52)
const PANEL_BG := Color(0.035, 0.045, 0.055, 0.88)
const PANEL_BORDER := Color(0.92, 0.88, 0.76, 0.30)
const SILENT_CHARS := " \t\r\n，。！？、；：…—－「」『』（）《》〈〉·"

## 默认打字速度（字/秒）。
@export var characters_per_second := 22.0
## 是否播放打字音效。
@export var blip_enabled := true
## 每显示多少个字播放一次音效。
@export var blip_every := 2
## 全局语速倍率，可用于设置菜单。
@export_range(0.25, 4.0, 0.05) var speed_multiplier := 1.0

var _root: Control
var _anchor: Control
var _slide: VBoxContainer
var _panel: PanelContainer
var _speaker_label: Label
var _text: RichTextLabel
var _choice_box: VBoxContainer
var _footer: HBoxContainer
var _hint: Label
var _arrow: Label
var _blip_players: Array[AudioStreamPlayer] = []
var _blip_index := 0

var _active := false
var _typing := false
var _choices_visible := false
var _choices: Array = []
var _choice_buttons: Array[Button] = []
var _revealed := 0.0
var _total := 0
var _line_speed := 0.0
var _parsed_text := ""
var _chars_since_blip := 0
var _arrow_tween: Tween
var _open_tween: Tween


func _init() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_build_ui()
	_root.hide()
	set_process(false)


# --------------------------------------------------------------------------
# 对外 API
# --------------------------------------------------------------------------

## 立即打开对话框（通常由 show_line 自动调用）。
func open() -> void:
	if _active:
		return
	_active = true
	_root.show()
	_root.modulate.a = 0.0
	_slide.position.y = 18.0
	if _open_tween and _open_tween.is_valid():
		_open_tween.kill()
	_open_tween = create_tween().set_parallel(true)
	_open_tween.tween_property(_root, "modulate:a", 1.0, 0.18)
	_open_tween.tween_property(_slide, "position:y", 0.0, 0.26) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## 播放一行对话。
## choices 可以是 ["选项一", "选项二"]，也可以是
## [{"text": "选项一", "next": 5}]，由 DialogueManager 处理跳转。
## speed <= 0 时使用默认语速。
func show_line(speaker: String, text: String, choices: Array = [], speed := 0.0) -> void:
	if not _active:
		open()

	_clear_choices()
	_speaker_label.text = speaker
	_speaker_label.visible = not speaker.is_empty()

	_text.text = text
	_text.visible_characters = 0
	_parsed_text = _text.get_parsed_text()
	_total = _text.get_total_character_count()
	_revealed = 0.0
	_line_speed = speed if speed > 0.0 else characters_per_second
	if _line_speed <= 0.0:
		_line_speed = 1.0
	_choices = choices.duplicate()
	_typing = true
	_chars_since_blip = 0
	_footer.show()
	_hint.modulate.a = 0.0
	_arrow.hide()
	_kill_arrow_tween()
	set_process(true)

	if _total <= 0:
		_finish_typing()


## 模拟按下确认键：打字中则显示全文，否则发出 advanced 信号。
func advance() -> void:
	if not _active or _choices_visible:
		return
	if _typing:
		_finish_typing()
	else:
		advanced.emit()


## 以代码方式选择某个选项（自动播放、新手引导等场景可用）。
func choose(index: int) -> void:
	if not _choices_visible:
		return
	if index < 0 or index >= _choice_buttons.size():
		return
	_on_choice_pressed(index)


## 淡出并隐藏对话框（可 await）。
func close() -> void:
	if not _active:
		return
	_active = false
	_typing = false
	_choices_visible = false
	set_process(false)
	_kill_arrow_tween()
	if _open_tween and _open_tween.is_valid():
		_open_tween.kill()

	var tween := create_tween().set_parallel(true)
	tween.tween_property(_root, "modulate:a", 0.0, 0.15)
	tween.tween_property(_slide, "position:y", 12.0, 0.18) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await tween.finished
	_root.hide()
	_clear_choices()
	_text.text = ""


func is_active() -> bool:
	return _active


func is_typing() -> bool:
	return _typing


# --------------------------------------------------------------------------
# 逐字显示
# --------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not _typing:
		return

	_revealed += _line_speed * speed_multiplier * delta
	var count := min(int(_revealed), _total)
	if count != _text.visible_characters:
		_text.visible_characters = count
		_blip_for(count)

	if count >= _total:
		_finish_typing()


func _finish_typing() -> void:
	if not _typing:
		return
	_typing = false
	set_process(false)
	_text.visible_characters = -1

	if _choices.is_empty():
		_show_arrow()
	else:
		_build_choices()
		_footer.hide()

	typing_finished.emit()


func _blip_for(count: int) -> void:
	if not blip_enabled or _parsed_text.is_empty():
		return
	if count <= 0 or count > _parsed_text.length():
		return
	var ch := _parsed_text[count - 1]
	if ch.strip_edges().is_empty() or SILENT_CHARS.contains(ch):
		return
	_chars_since_blip += 1
	if _chars_since_blip >= blip_every:
		_chars_since_blip = 0
		_play_blip()


func _play_blip() -> void:
	if _blip_players.is_empty():
		return
	var player := _blip_players[_blip_index]
	_blip_index = (_blip_index + 1) % _blip_players.size()
	player.pitch_scale = randf_range(0.90, 1.10)
	player.play()


# --------------------------------------------------------------------------
# 选项
# --------------------------------------------------------------------------

func _build_choices() -> void:
	_choices_visible = true
	_choice_box.show()

	for i in _choices.size():
		var option: Variant = _choices[i]
		var label_text := ""
		if option is Dictionary:
			label_text = str(option.get("text", ""))
		else:
			label_text = str(option)

		var button := _make_choice_button(label_text)
		button.pressed.connect(_on_choice_pressed.bind(i))
		button.mouse_entered.connect(button.grab_focus)
		_choice_box.add_child(button)
		_choice_buttons.append(button)

	if not _choice_buttons.is_empty():
		_choice_buttons[0].grab_focus()


func _on_choice_pressed(index: int) -> void:
	if not _choices_visible:
		return
	_choices_visible = false
	_clear_choice_buttons()
	_choice_box.hide()
	_footer.show()
	_arrow.hide()
	choice_selected.emit(index)


func _clear_choices() -> void:
	_choices_visible = false
	_choices.clear()
	_clear_choice_buttons()
	_choice_box.hide()


func _clear_choice_buttons() -> void:
	for button in _choice_buttons:
		if is_instance_valid(button):
			if button.get_parent():
				button.get_parent().remove_child(button)
			button.queue_free()
	_choice_buttons.clear()


# --------------------------------------------------------------------------
# 输入
# --------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not _active or _choices_visible:
		return
	if event.is_action_pressed("ui_accept"):
		advance()
		get_viewport().set_input_as_handled()


func _on_panel_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT:
		if _choices_visible:
			return
		advance()
		_panel.accept_event()


# --------------------------------------------------------------------------
# UI 构建
# --------------------------------------------------------------------------

func _build_ui() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = _make_theme()
	add_child(_root)

	# 底部预留区域，面板在其中自适应高度、向上生长
	_anchor = Control.new()
	_anchor.name = "Anchor"
	_anchor.anchor_left = 0.08
	_anchor.anchor_right = 0.92
	_anchor.anchor_top = 1.0
	_anchor.anchor_bottom = 1.0
	_anchor.offset_top = -300.0
	_anchor.offset_bottom = -18.0
	_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_anchor)

	_slide = VBoxContainer.new()
	_slide.name = "Slide"
	_slide.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_slide.alignment = BoxContainer.ALIGNMENT_END
	_slide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor.add_child(_slide)

	_panel = PanelContainer.new()
	_panel.name = "Panel"
	_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel.add_theme_stylebox_override("panel", _make_panel_style())
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.gui_input.connect(_on_panel_gui_input)
	_slide.add_child(_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 38)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_right", 38)
	margin.add_theme_constant_override("margin_bottom", 12)
	_panel.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	margin.add_child(column)

	_speaker_label = Label.new()
	_speaker_label.add_theme_font_size_override("font_size", 21)
	_speaker_label.add_theme_color_override("font_color", SPEAKER_COLOR)
	column.add_child(_speaker_label)

	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	_text.custom_minimum_size = Vector2(0, 34)
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.add_theme_font_size_override("normal_font_size", 25)
	_text.add_theme_constant_override("line_separation", 6)
	_text.add_theme_color_override("default_color", TEXT_COLOR)
	column.add_child(_text)

	_choice_box = VBoxContainer.new()
	_choice_box.add_theme_constant_override("separation", 4)
	_choice_box.hide()
	column.add_child(_choice_box)

	_footer = HBoxContainer.new()
	_footer.alignment = BoxContainer.ALIGNMENT_END
	_footer.add_theme_constant_override("separation", 8)
	column.add_child(_footer)

	_hint = Label.new()
	_hint.text = "空格 / A 继续"
	_hint.add_theme_font_size_override("font_size", 15)
	_hint.add_theme_color_override("font_color", HINT_COLOR)
	_footer.add_child(_hint)

	_arrow = Label.new()
	_arrow.text = "▼"
	_arrow.add_theme_font_size_override("font_size", 15)
	_arrow.add_theme_color_override("font_color", ACCENT)
	_arrow.custom_minimum_size = Vector2(18, 18)
	_arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_footer.add_child(_arrow)

	_build_audio()


func _make_theme() -> Theme:
	var font := SystemFont.new()
	font.font_names = PackedStringArray([
		"Microsoft YaHei UI", "Microsoft YaHei",
		"Noto Sans CJK SC", "Source Han Sans SC", "PingFang SC",
		"WenQuanYi Micro Hei", "sans-serif",
	])
	font.allow_system_fallback = true

	var theme := Theme.new()
	theme.default_font = font
	theme.default_font_size = 24
	return theme


func _make_panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_BG
	style.set_border_width_all(1)
	style.border_color = PANEL_BORDER
	style.set_corner_radius_all(10)
	style.shadow_color = Color(0, 0, 0, 0.45)
	style.shadow_size = 18
	style.shadow_offset = Vector2(0, 6)
	style.set_content_margin_all(0)
	return style


func _make_choice_button(label_text: String) -> Button:
	var button := Button.new()
	button.text = label_text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(0, 38)
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 23)
	button.add_theme_color_override("font_color", Color(0.86, 0.85, 0.80))
	button.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	button.add_theme_color_override("font_focus_color", Color(1, 1, 1))
	button.add_theme_color_override("font_pressed_color", Color(1, 1, 1))

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(1, 1, 1, 0.0)
	normal.set_corner_radius_all(6)
	normal.content_margin_left = 18
	normal.content_margin_right = 12

	var highlighted := normal.duplicate() as StyleBoxFlat
	highlighted.bg_color = Color(0.96, 0.83, 0.52, 0.14)
	highlighted.border_width_left = 3
	highlighted.border_color = ACCENT

	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", highlighted)
	button.add_theme_stylebox_override("focus", highlighted)
	button.add_theme_stylebox_override("pressed", highlighted)
	return button


# --------------------------------------------------------------------------
# 小箭头与音效
# --------------------------------------------------------------------------

func _show_arrow() -> void:
	_hint.modulate.a = 1.0
	_arrow.show()
	_arrow.modulate.a = 1.0
	_kill_arrow_tween()
	_arrow_tween = create_tween().set_loops()
	_arrow_tween.tween_property(_arrow, "modulate:a", 0.35, 0.65) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_arrow_tween.tween_property(_arrow, "modulate:a", 1.0, 0.65) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _kill_arrow_tween() -> void:
	if _arrow_tween and _arrow_tween.is_valid():
		_arrow_tween.kill()


func _build_audio() -> void:
	var stream := _make_blip_stream()
	for i in 5:
		var player := AudioStreamPlayer.new()
		player.stream = stream
		player.volume_db = -16.0
		add_child(player)
		_blip_players.append(player)


## 程序化生成一个 38ms 的「嘀」声，省去音频素材。
func _make_blip_stream() -> AudioStreamWAV:
	var rate := 22050
	var duration := 0.038
	var frames := int(rate * duration)
	var data := PackedByteArray()
	data.resize(frames * 2)

	for i in frames:
		var t := float(i) / float(rate)
		var env := exp(-t * 90.0) * (1.0 - exp(-t * 900.0))
		var sample := sin(TAU * 1046.5 * t) * 0.6 + sin(TAU * 2093.0 * t) * 0.2
		var value := int(clampf(sample * env * 0.5, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, value)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	return wav
