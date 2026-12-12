class_name TTTDialogue
extends CanvasLayer
## 模块自带的塞尔达式台词框：深色面板、逐字显示、回车/空格推进。
## 不依赖宿主项目的 DialogueManager；台词从外部 JSON 读入。

signal finished

const TEXT_COLOR := Color(0.965, 0.955, 0.91)
const SPEAKER_COLOR := Color(0.96, 0.83, 0.52)
const HINT_COLOR := Color(0.74, 0.73, 0.67, 0.9)
const ACCENT := Color(0.96, 0.83, 0.52)
const PANEL_BG := Color(0.035, 0.045, 0.055, 0.90)
const PANEL_BORDER := Color(0.92, 0.88, 0.76, 0.30)

var _root: Control
var _panel: PanelContainer
var _speaker: Label
var _text: RichTextLabel
var _hint: Label
var _arrow: Label

var _lines: Array = []
var _index := 0
var _typing := false
var _revealed := 0.0
var _total := 0
var _active := false


func _init() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_build_ui()
	_root.hide()
	set_process(false)


## 显示一组台词；没有有效台词时返回 false。
func present(lines: Array, context: Dictionary = {}) -> bool:
	var prepared: Array = []
	for entry in lines:
		var speaker := "旁白"
		var text := ""
		if entry is Dictionary:
			speaker = str(entry.get("speaker", "旁白"))
			text = str(entry.get("text", ""))
		else:
			text = str(entry)
		text = _apply_context(text, context)
		if text.is_empty():
			continue
		prepared.append({"speaker": speaker, "text": text})

	if prepared.is_empty():
		return false

	if _active:
		_root.hide()

	_lines = prepared
	_index = 0
	_active = true
	_root.show()
	_root.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(_root, "modulate:a", 1.0, 0.15)
	_show_line()
	return true


func _show_line() -> void:
	var entry: Dictionary = _lines[_index]
	_speaker.text = str(entry["speaker"])
	_speaker.visible = not _speaker.text.is_empty()
	_text.text = str(entry["text"])
	_text.visible_characters = 0
	_total = _text.get_total_character_count()
	_revealed = 0.0
	_typing = true
	_hint.modulate.a = 0.0
	_arrow.hide()
	set_process(true)

	if _total <= 0:
		_finish_typing()


func _process(delta: float) -> void:
	if not _typing:
		return
	_revealed += 38.0 * delta
	var count := mini(int(_revealed), _total)
	if count != _text.visible_characters:
		_text.visible_characters = count
	if count >= _total:
		_finish_typing()


func _finish_typing() -> void:
	_typing = false
	set_process(false)
	_text.visible_characters = -1
	_hint.modulate.a = 1.0
	_arrow.show()
	_pulse_arrow()


func _pulse_arrow() -> void:
	var tween := create_tween().set_loops()
	tween.tween_property(_arrow, "modulate:a", 0.35, 0.7)
	tween.tween_property(_arrow, "modulate:a", 1.0, 0.7)


func advance() -> void:
	if not _active:
		return
	if _typing:
		_finish_typing()
		return
	_index += 1
	if _index >= _lines.size():
		_close()
	else:
		_show_line()


func close_now() -> void:
	if _active:
		_close()


func _close() -> void:
	_active = false
	_typing = false
	set_process(false)
	_root.hide()
	_text.text = ""
	finished.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	if event.is_action_pressed("ttt_advance") or event.is_action_pressed("ui_accept"):
		advance()
		get_viewport().set_input_as_handled()


func _apply_context(text: String, context: Dictionary) -> String:
	for key in context:
		text = text.replace("{" + str(key) + "}", str(context[key]))
	return text


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = _make_theme()
	add_child(_root)

	var anchor := Control.new()
	anchor.anchor_left = 0.08
	anchor.anchor_right = 0.92
	anchor.anchor_top = 1.0
	anchor.anchor_bottom = 1.0
	anchor.offset_top = -150.0
	anchor.offset_bottom = -42.0
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(anchor)

	_panel = PanelContainer.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.add_theme_stylebox_override("panel", _panel_style())
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor.add_child(_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 34)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_right", 34)
	margin.add_theme_constant_override("margin_bottom", 18)
	_panel.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	margin.add_child(column)

	_speaker = Label.new()
	_speaker.add_theme_font_size_override("font_size", 21)
	_speaker.add_theme_color_override("font_color", SPEAKER_COLOR)
	column.add_child(_speaker)

	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	_text.custom_minimum_size = Vector2(0, 82)
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.add_theme_font_size_override("normal_font_size", 24)
	_text.add_theme_constant_override("line_separation", 7)
	_text.add_theme_color_override("default_color", TEXT_COLOR)
	column.add_child(_text)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	footer.add_theme_constant_override("separation", 8)
	column.add_child(footer)

	_hint = Label.new()
	_hint.text = "空格 / 回车 继续"
	_hint.add_theme_font_size_override("font_size", 15)
	_hint.add_theme_color_override("font_color", HINT_COLOR)
	footer.add_child(_hint)

	_arrow = Label.new()
	_arrow.text = "▼"
	_arrow.add_theme_font_size_override("font_size", 15)
	_arrow.add_theme_color_override("font_color", ACCENT)
	footer.add_child(_arrow)


func _make_theme() -> Theme:
	var font := SystemFont.new()
	font.font_names = PackedStringArray([
		"Microsoft YaHei UI", "Microsoft YaHei",
		"Noto Sans CJK SC", "Source Han Sans SC", "PingFang SC", "sans-serif",
	])
	font.allow_system_fallback = true
	var theme := Theme.new()
	theme.default_font = font
	theme.default_font_size = 22
	return theme


func _panel_style() -> StyleBoxFlat:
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
