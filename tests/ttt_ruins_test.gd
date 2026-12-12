extends Node

var _failures: Array[String] = []
var _main: Node3D
var _game


func _ready() -> void:
	var packed: PackedScene = load("res://demo3d/main_3d.tscn")
	_main = packed.instantiate()
	add_child(_main)
	await get_tree().create_timer(1.4, true).timeout

	_main._shu_done = true
	_main._debug_jump(9)
	await get_tree().create_timer(0.5, true).timeout

	_game = _main._ruins_ttt
	_check(_game != null, "应创建废墟棋局")
	if _game == null:
		_finish()
		return

	# 模拟第一次与数对话结束：应自动进入棋局，不用按 F
	_main._on_shu_talked()
	await get_tree().create_timer(0.6, true).timeout
	_check(_game.active, "第一次与数对话结束后应自动进入棋局")
	_check(_main._ttt_mode, "主场景应进入棋局模式")
	_check(_game._board_camera.current, "应切换到棋盘相机")
	_check(_game._place_black_sound != null and _game._place_black_sound.stream != null,
		"应有黑子落子音效")
	_check(_game._place_white_sound != null and _game._place_white_sound.stream != null,
		"应有白子落子音效")

	# E 在棋局里不应再触发主场景交互/暂停
	await _tap_key(KEY_E)
	await get_tree().create_timer(0.2, true).timeout
	_check(not get_tree().paused, "棋局里按 E 不应暂停游戏")
	_check(not DialogueManager.is_active, "棋局里按 E 不应打开主场景对话")

	# 走到 0 号空格，按 Q 直接放黑子
	_game.player.global_position = _game._cell_positions[0] + Vector3(0, 0.3, 0)
	await get_tree().create_timer(0.15, true).timeout
	await _tap_key(KEY_Q)
	await get_tree().create_timer(0.25, true).timeout
	_check(_game._board.mark_at(0) == "P", "按 Q 应直接在 0 号格放黑子")
	_check(_game._pieces.size() >= 1, "应生成黑子")

	# 等 AI 放白子
	await get_tree().create_timer(4.0, true).timeout
	var ai_count := 0
	for i in 9:
		if _game._board.mark_at(i) == "A":
			ai_count += 1
	_check(ai_count == 1, "数应在 4 秒内放下一枚白子")
	_check(_game._pieces.size() >= 2, "应生成白子")

	# 对局结束后先在屏幕上显示胜负，然后自动触发「去找语」剧情对话
	_game._finish_game("win")
	await get_tree().create_timer(0.3, true).timeout
	_check(_game._result_label.visible, "对局结束先在屏幕上显示胜负")
	_check(_game._result_label.text.contains("物 胜"), "应显示物胜")
	await get_tree().create_timer(1.5, true).timeout
	_check(not _game.active, "结果展示后应自动退出棋盘")
	_check(not _main._ttt_mode, "结果展示后主场景应恢复")
	_check(DialogueManager.is_active, "结果展示后应自动触发与数的找语对话")

	await DialogueManager.stop_dialogue()
	await get_tree().create_timer(0.4, true).timeout
	_check(_main._objective_override == "目标：寻找语", "对话结束后目标应变成寻找语")
	_check(_main._show_yu_distance, "对话结束后应显示语的距离")

	_finish()


func _finish() -> void:
	if _failures.is_empty():
		print("TTT RUINS TEST PASSED")
		get_tree().quit(0)
	else:
		for f in _failures:
			printerr("FAIL: ", f)
		get_tree().quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
		printerr("FAIL: ", message)


func _tap_key(keycode: int) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	event.pressed = true
	Input.parse_input_event(event)
	await get_tree().create_timer(0.08, true).timeout
	event.pressed = false
	Input.parse_input_event(event)
	await get_tree().process_frame
