extends Node


func _ready() -> void:
	var main = load("res://demo3d/main_3d.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(1.2, true).timeout

	var label := main._prompt.get_node_or_null("Margin/Label") as RichTextLabel
	if label == null:
		printerr("PROMPT TEST FAIL: label missing")
		get_tree().quit(1)
		return

	main._ttt_auto_done = true
	main._in_range = true
	main._shu_near = false
	label.text = "SENTINEL"
	main._update_ttt_prompt()
	var near_hua_ok := label.text == "SENTINEL"

	main._in_range = false
	main._shu_near = true
	label.text = "SENTINEL"
	main._update_ttt_prompt()
	var near_shu_ok := label.text == "SENTINEL"

	main._shu_near = false
	main._ttt_auto_done = false
	label.text = "SENTINEL"
	main._update_ttt_prompt()
	var before_board_ok := label.text == "SENTINEL"

	print("near_hua=", near_hua_ok, " near_shu=", near_shu_ok, " before_board=", before_board_ok)
	if not near_hua_ok or not near_shu_ok or not before_board_ok:
		printerr("PROMPT TEST FAIL: 棋局提示覆盖了化/数")
		get_tree().quit(1)
		return

	print("PROMPT TEST PASSED")
	get_tree().quit(0)
