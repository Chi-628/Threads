extends Node
## 无头冒烟测试：验证打字、推进、选项、暂停与输入。
## 运行：godot --headless --path . res://tests/smoke_test.tscn

var _failures: Array[String] = []
var _choice_index := -1
var _finished := false


func _ready() -> void:
	DialogueManager.choice_made.connect(_on_choice)
	DialogueManager.dialogue_finished.connect(_on_finished)
	await get_tree().process_frame

	DialogueManager.start_dialogue([
		{"speaker": "测试", "text": "第一句话很长很长。", "speed": 8.0},
		{
			"speaker": "测试",
			"text": "要选一个吗？",
			"speed": 8.0,
			"choices": [
				{"text": "选项 A", "next": 2},
				{"text": "选项 B", "next": 2},
			],
		},
		{"speaker": "测试", "text": "结束。", "speed": 8.0},
	], true)

	_check(get_tree().paused, "开始对话后场景树应暂停")
	_check(DialogueManager.is_active, "对话应处于激活状态")

	var box: DialogueBox = DialogueManager._box
	_check(box._root.visible, "对话框应显示")

	await get_tree().create_timer(0.3, true).timeout
	_check(box.is_typing(), "0.3 秒后应仍在打字")
	_check(box._text.visible_characters > 0 and box._text.visible_characters < box._total,
		"应只显示了部分文字")

	await _press_accept()
	_check(not box.is_typing(), "第一次确认应显示全文")
	_check(box._text.visible_characters == -1 or box._text.visible_characters == box._total,
		"显示全文后应等于总字数")

	await _press_accept()
	await get_tree().create_timer(0.1, true).timeout
	_check(DialogueManager.current_index == 1, "第二次确认应进入下一句")

	DialogueManager.advance()  # 显示第二句全文
	await get_tree().create_timer(0.1, true).timeout
	_check(box._choices_visible, "第二句结束后应显示选项")
	_check(box._choice_buttons.size() == 2, "应有 2 个选项按钮")

	var second := box._choice_buttons[1]
	second.grab_focus()
	await _press_accept()
	_check(_choice_index == 1, "手柄/键盘确认应选择聚焦的第二个选项")
	_check(DialogueManager.current_index == 2, "应跳转到第 3 句")

	DialogueManager.advance()  # 显示最后一句全文
	await get_tree().create_timer(0.1, true).timeout
	DialogueManager.advance()  # 结束
	await get_tree().create_timer(0.5, true).timeout

	_check(_finished, "应发出 dialogue_finished")
	_check(not DialogueManager.is_busy(), "结束后不应处于 busy")
	_check(not get_tree().paused, "结束后应恢复场景树")

	if _failures.is_empty():
		print("SMOKE TEST PASSED")
		get_tree().quit(0)
	else:
		for failure in _failures:
			printerr("FAIL: ", failure)
		get_tree().quit(1)


func _press_accept() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_SPACE
	event.physical_keycode = KEY_SPACE
	event.pressed = true
	Input.parse_input_event(event)
	await get_tree().create_timer(0.1, true).timeout
	var release := InputEventKey.new()
	release.keycode = KEY_SPACE
	release.physical_keycode = KEY_SPACE
	release.pressed = false
	Input.parse_input_event(release)
	await get_tree().process_frame


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
		printerr("FAIL: ", message)


func _on_choice(index: int, _choice: Variant) -> void:
	_choice_index = index


func _on_finished() -> void:
	_finished = true
