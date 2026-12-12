extends Control
## Demo：按 E 与「塞尔达」对话。
## 加 -- --capture 启动时，会自动截两张图用于预览。

const DEMO_LINES: Array = [
	{
		"speaker": "塞尔达",
		"text": "林克……你终于醒了。已经过去一百年了。",
		"speed": 22.0,
	},
	{
		"speaker": "塞尔达",
		"text": "灾厄盖侬还盘踞在城堡上空，吞噬着这片大陆。",
		"speed": 28.0,
	},
	{
		"speaker": "塞尔达",
		"text": "林克，你愿意再次拿起大师之剑吗？",
		"speed": 28.0,
		"choices": [
			{"text": "「我愿意。」", "next": 3},
			{"text": "「……让我再想想。」", "next": 4},
		],
	},
	{
		"speaker": "塞尔达",
		"text": "谢谢你。先去解放四神兽，然后……来城堡找我。",
		"next": 5,
		"speed": 26.0,
	},
	{
		"speaker": "塞尔达",
		"text": "我明白。等你准备好，我一直在那里。",
		"next": 5,
		"speed": 26.0,
	},
	{
		"speaker": "塞尔达",
		"text": "愿女神海利亚指引你的道路。",
		"speed": 20.0,
	},
]

@onready var _hint: Label = $Hint


func _ready() -> void:
	DialogueManager.dialogue_started.connect(_on_dialogue_started)
	DialogueManager.dialogue_finished.connect(_on_dialogue_finished)

	if "--capture" in OS.get_cmdline_user_args():
		_capture_flow.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if DialogueManager.is_busy():
		return
	if event is InputEventKey and event.pressed and not event.echo \
			and event.keycode == KEY_E:
		DialogueManager.start_dialogue(DEMO_LINES)
		get_viewport().set_input_as_handled()


func _on_dialogue_started() -> void:
	_hint.hide()


func _on_dialogue_finished() -> void:
	_hint.show()


# --------------------------------------------------------------------------
# 截图流程（仅用于生成 README 预览）
# --------------------------------------------------------------------------

func _capture_flow() -> void:
	await get_tree().create_timer(0.7).timeout
	DialogueManager.start_dialogue(DEMO_LINES)

	await get_tree().create_timer(0.75).timeout
	await _take_screenshot("res://preview_typing.png")

	await _skip_to(2)
	DialogueManager.advance()  # 显示本行全文，弹出选项
	await get_tree().create_timer(0.6).timeout
	await _take_screenshot("res://preview_choices.png")

	DialogueManager.choose(0)
	await get_tree().create_timer(0.3).timeout
	DialogueManager.advance()  # 显示下一行全文，出现「继续」箭头
	await get_tree().create_timer(0.3).timeout
	await _take_screenshot("res://preview_continue.png")

	get_tree().quit()


func _skip_to(target_index: int) -> void:
	var guard := 0
	while DialogueManager.current_index < target_index and guard < 40:
		guard += 1
		DialogueManager.advance()
		await get_tree().create_timer(0.06, true).timeout


func _take_screenshot(path: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var err := image.save_png(path)
	print("screenshot -> ", path, " (error ", err, ")")
