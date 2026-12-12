extends Node


func _ready() -> void:
	var packed: PackedScene = load("res://opening/opening.tscn")
	var opening = packed.instantiate()
	add_child(opening)
	await get_tree().create_timer(1.0, true).timeout

	print("video=", opening._video != null, " stream=", opening._video.stream != null,
		" playing=", opening._video.is_playing(), " bgm=", opening._bgm.playing)
	var bgm_before = opening._bgm
	if opening._video == null or opening._video.stream == null:
		printerr("OPENING TEST FAIL: OGV 没有加载")
		get_tree().quit(1)
		return
	if DisplayServer.get_name() != "headless" and not opening._video.is_playing():
		printerr("OPENING TEST FAIL: OGV 没有播放")
		get_tree().quit(1)
		return

	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_SPACE
	ev.pressed = true
	Input.parse_input_event(ev)
	await get_tree().create_timer(7.0, true).timeout

	var main = opening.get_node_or_null("Main3D")
	var bgm_after = get_tree().get_first_node_in_group("bgm_player")
	var ok = main != null and bgm_after == bgm_before and bgm_before.playing
	print("main=", main != null, " bgm_same=", bgm_after == bgm_before, " playing=", bgm_before.playing)
	print("monologue=", main != null and main._intro_monologue, " dialogue=", DialogueManager.is_active)
	if not ok or main == null or not main._intro_monologue or not DialogueManager.is_active:
		printerr("OPENING TEST FAIL: 未进入睁眼后的独白")
		get_tree().quit(1)
		return

	await DialogueManager.stop_dialogue()
	await get_tree().create_timer(0.4, true).timeout
	print("after monologue can_move=", main._player.can_move, " objective=", main._objective.text)
	if not main._player.can_move or not main._objective.text.contains("化"):
		printerr("OPENING TEST FAIL: 独白后没有进入找化")
		get_tree().quit(1)
		return

	print("OPENING TEST PASSED")
	get_tree().quit(0)
