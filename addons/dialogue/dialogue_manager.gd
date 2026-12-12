extends Node
## 对话流程管理器（Autoload: DialogueManager）
##
## 用法：
##   DialogueManager.start_dialogue([
##       {"speaker": "塞尔达", "text": "林克……你终于醒了。"},
##       {"speaker": "塞尔达", "text": "要出发了吗？", "choices": [
##           {"text": "「出发。」", "next": 3},
##           {"text": "「再等等。」"},
##       ]},
##   ])
##
## 每一行的字段：
##   speaker  : String  说话人，留空则隐藏名字
##   text     : String  正文，支持 BBCode
##   speed    : float   可选，本行打字速度（字/秒）
##   choices  : Array   可选，选项；元素为 String 或 {"text": String, "next": int}
##   next     : int     可选，本行结束后跳转到第几条（默认下一条）
##
## 信号：dialogue_started / line_changed / choice_made / dialogue_finished

signal dialogue_started
signal line_changed(index: int)
signal choice_made(index: int, choice: Variant)
signal dialogue_finished

const DialogueBoxScript := preload("res://addons/dialogue/dialogue_box.gd")

## 是否正在播放对话（淡出阶段也为 false，见 is_busy）。
var is_active := false
## 当前行索引，可用于分支或存档。
var current_index := 0

var _box: DialogueBox
var _lines: Array = []
var _pause_game := true
var _was_paused := false
var _ending := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_box = DialogueBoxScript.new()
	_box.name = "DialogueBox"
	add_child(_box)
	_box.advanced.connect(_on_advanced)
	_box.choice_selected.connect(_on_choice_selected)


## 开始一段对话。pause_game 为 true 时会暂停场景树（对话框本身始终运行）。
func start_dialogue(lines: Array, pause_game := true) -> void:
	if is_busy():
		push_warning("DialogueManager: 已有一段对话正在进行。")
		return
	if lines.is_empty():
		return

	_lines = lines
	current_index = 0
	_pause_game = pause_game
	_was_paused = get_tree().paused
	is_active = true
	_ending = false

	if pause_game:
		get_tree().paused = true

	_box.open()
	_present()
	dialogue_started.emit()


## 程序化推进（等同于按下确认键）。
func advance() -> void:
	if is_active:
		_box.advance()


## 程序化选择选项。
func choose(index: int) -> void:
	if is_active:
		_box.choose(index)


## 立即结束当前对话（会等待淡出动画）。
func stop_dialogue() -> void:
	if _ending or not is_active:
		return
	is_active = false
	_ending = true
	await _box.close()
	_restore_pause()
	_lines = []
	_ending = false
	dialogue_finished.emit()


func is_busy() -> bool:
	return is_active or _ending


# --------------------------------------------------------------------------
# 内部流程
# --------------------------------------------------------------------------

func _present() -> void:
	if current_index < 0 or current_index >= _lines.size():
		_finish()
		return

	var line: Dictionary = _lines[current_index]
	_box.show_line(
		str(line.get("speaker", "")),
		str(line.get("text", "")),
		line.get("choices", []),
		float(line.get("speed", 0.0))
	)
	line_changed.emit(current_index)


func _on_advanced() -> void:
	if not is_active:
		return
	var line: Dictionary = _lines[current_index]
	if line.has("next"):
		current_index = int(line["next"])
	else:
		current_index += 1
	_present()


func _on_choice_selected(index: int) -> void:
	if not is_active:
		return

	var line: Dictionary = _lines[current_index]
	var choices: Array = line.get("choices", [])
	if index < 0 or index >= choices.size():
		return

	var choice: Variant = choices[index]
	choice_made.emit(index, choice)

	var next_index := current_index + 1
	if choice is Dictionary and choice.has("next"):
		next_index = int(choice["next"])
	elif line.has("next"):
		next_index = int(line["next"])

	current_index = next_index
	_present()


func _finish() -> void:
	if _ending:
		return
	_ending = true
	is_active = false

	await _box.close()
	_restore_pause()
	_lines = []
	_ending = false
	dialogue_finished.emit()


func _restore_pause() -> void:
	if _pause_game:
		get_tree().paused = _was_paused
	_pause_game = false
