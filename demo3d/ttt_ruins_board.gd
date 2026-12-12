class_name TTTRuinsBoard
extends Node3D
## 废墟里的「物 · 数」普通黑白井字棋。

signal finished(result: String)

##   - 物 = 现有玩家角色，执黑子
##   - 数 = 现有 NPC，执白子
##   - 无学科、无道具、无匹配：靠近空格按 Q 直接放黑子
##   - 棋盘直接建在废墟中央，不切独立场景
##   - 第一次与数对话结束后由 main_3d.gd 自动进入

const CENTER_X := -26.5
const CENTER_Z := -13.5
const CELL_SIZE := 1.35
const CELL_SPACING := 1.5
const DIALOGUE_PATH := "res://demo3d/ttt_dialogues.json"

var main: Node3D
var player: Player3D
var shu: Npc3D
var hua: Npc3D
var world: GameWorld
var main_camera: Camera3D
var main_hud: CanvasLayer

var active := false
var _state := "idle" # idle / player / ai / dialogue / over
var _board := TTTBoard.new()
var _center := Vector3.ZERO
var _cell_positions: Array[Vector3] = []
var _pieces: Array[Node3D] = []

var _board_camera: Camera3D
var _hud: CanvasLayer
var _prompt: PanelContainer
var _prompt_label: Label
var _turn_label: Label
var _result_label: Label
var _hint: Label
var _world_label: Label3D
var _dialogue: TTTDialogue
var _dialogues: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _ai_tween: Tween
var _place_black_sound: AudioStreamPlayer
var _place_white_sound: AudioStreamPlayer

var _saved_player_xform: Transform3D
var _saved_player_yaw := 0.0
var _saved_shu_xform: Transform3D
var _saved_hua_xform: Transform3D
var _saved_shu_physics := true
var _saved_shu_process := true
var _saved_hua_physics := true
var _saved_hua_process := true


func _ready() -> void:
	_rng.seed = 20261211
	if main == null:
		main = get_parent()
	if not _resolve_refs():
		push_warning("TTTRuinsBoard: 缺少主场景节点引用")
		return

	_center = Vector3(CENTER_X, world.get_height(CENTER_X, CENTER_Z), CENTER_Z)
	_build_board()
	_build_label()
	_build_camera()
	_build_hud()
	_build_dialogue()
	_load_dialogues()
	_build_audio()
	_register_actions()
	set_process(true)


func _resolve_refs() -> bool:
	player = main.get_node_or_null("Player") as Player3D
	shu = main.get_node_or_null("NPC_Shu") as Npc3D
	hua = main.get_node_or_null("NPC") as Npc3D
	world = main.get_node_or_null("World") as GameWorld
	main_camera = main.get_node_or_null("CameraRig/Camera3D") as Camera3D
	main_hud = main.get_node_or_null("HUD") as CanvasLayer
	return player != null and shu != null and world != null and main_camera != null and main_hud != null


# --------------------------------------------------------------------------
# 棋盘
# --------------------------------------------------------------------------

func _build_board() -> void:
	var base := MeshInstance3D.new()
	var base_mesh := BoxMesh.new()
	base_mesh.size = Vector3(5.65, 0.14, 5.65)
	base.mesh = base_mesh
	base.position = _center + Vector3(0, 0.07, 0)
	base.material_override = _material(Color(0.24, 0.22, 0.19), 0.95)
	add_child(base)

	for index in 9:
		var row := index / 3
		var col := index % 3
		var pos := _center + Vector3(
			(col - 1) * CELL_SPACING, 0.15, (row - 1) * CELL_SPACING
		)
		_cell_positions.append(pos)

		var tile := MeshInstance3D.new()
		var tile_mesh := BoxMesh.new()
		tile_mesh.size = Vector3(CELL_SIZE, 0.08, CELL_SIZE)
		tile.mesh = tile_mesh
		tile.position = pos
		tile.material_override = _material(Color(0.52, 0.48, 0.40), 0.9)
		add_child(tile)

	# 简单网格线，让空棋盘也像棋 board
	for i in [-0.75, 0.75]:
		var v := MeshInstance3D.new()
		var vm := BoxMesh.new()
		vm.size = Vector3(0.035, 0.02, 4.65)
		v.mesh = vm
		v.position = _center + Vector3(i, 0.205, 0)
		v.material_override = _material(Color(0.18, 0.16, 0.13), 0.9)
		add_child(v)

		var h := MeshInstance3D.new()
		var hm := BoxMesh.new()
		hm.size = Vector3(4.65, 0.02, 0.035)
		h.mesh = hm
		h.position = _center + Vector3(0, 0.205, i)
		h.material_override = _material(Color(0.18, 0.16, 0.13), 0.9)
		add_child(h)


func _build_label() -> void:
	_world_label = Label3D.new()
	_world_label.text = ""
	_world_label.font = _font()
	_world_label.font_size = 44
	_world_label.pixel_size = 0.0045
	_world_label.position = _center + Vector3(0, 3.15, 0)
	_world_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_world_label.no_depth_test = true
	_world_label.outline_size = 12
	_world_label.outline_modulate = Color(0.04, 0.05, 0.04, 0.9)
	_world_label.modulate = Color(1.0, 0.94, 0.78)
	_world_label.visible = false   # 头顶的「物 · 数 棋局」也隐藏
	add_child(_world_label)


func _build_camera() -> void:
	_board_camera = Camera3D.new()
	_board_camera.position = _center + Vector3(0, 10.5, 8.5)
	_board_camera.fov = 48.0
	_board_camera.current = false
	add_child(_board_camera)
	_board_camera.look_at(_center + Vector3(0, 0, 0.6), Vector3.UP)


# --------------------------------------------------------------------------
# HUD / 台词
# --------------------------------------------------------------------------

func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 50
	_hud.visible = false
	add_child(_hud)

	var theme := Theme.new()
	theme.default_font = _font()
	theme.default_font_size = 18

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = theme
	_hud.add_child(root)

	var title := Label.new()
	title.text = "物 · 数 棋局"
	title.position = Vector2(42, 30)
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(0.97, 0.94, 0.86))
	title.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.04, 0.9))
	title.add_theme_constant_override("outline_size", 5)
	root.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "废墟 · 黑白井字棋"
	subtitle.position = Vector2(44, 70)
	subtitle.add_theme_font_size_override("font_size", 15)
	subtitle.add_theme_color_override("font_color", Color(0.86, 0.83, 0.73))
	subtitle.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.04, 0.9))
	subtitle.add_theme_constant_override("outline_size", 3)
	root.add_child(subtitle)

	var legend := Label.new()
	legend.text = "黑 = 物 · 白 = 数"
	legend.position = Vector2(44, 93)
	legend.add_theme_font_size_override("font_size", 14)
	legend.add_theme_color_override("font_color", Color(0.92, 0.88, 0.72))
	legend.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.04, 0.9))
	legend.add_theme_constant_override("outline_size", 3)
	root.add_child(legend)

	_turn_label = Label.new()
	_turn_label.text = "物 的回合"
	_turn_label.anchor_left = 1.0
	_turn_label.anchor_right = 1.0
	_turn_label.offset_left = -280.0
	_turn_label.offset_top = 34.0
	_turn_label.offset_right = -42.0
	_turn_label.offset_bottom = 68.0
	_turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_turn_label.add_theme_font_size_override("font_size", 20)
	_turn_label.add_theme_color_override("font_color", Color(0.96, 0.82, 0.48))
	_turn_label.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.04, 0.9))
	_turn_label.add_theme_constant_override("outline_size", 3)
	root.add_child(_turn_label)

	_result_label = Label.new()
	_result_label.text = ""
	_result_label.anchor_left = 0.5
	_result_label.anchor_right = 0.5
	_result_label.anchor_top = 0.5
	_result_label.anchor_bottom = 0.5
	_result_label.offset_left = -360.0
	_result_label.offset_right = 360.0
	_result_label.offset_top = -70.0
	_result_label.offset_bottom = 50.0
	_result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_result_label.add_theme_font_size_override("font_size", 58)
	_result_label.add_theme_color_override("font_color", Color(1.0, 0.87, 0.52))
	_result_label.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.04, 0.95))
	_result_label.add_theme_constant_override("outline_size", 8)
	_result_label.hide()
	root.add_child(_result_label)

	_hint = Label.new()
	_hint.text = "WASD 移动 · Q 放下黑子 · Esc 结束"
	_hint.anchor_top = 1.0
	_hint.anchor_bottom = 1.0
	_hint.offset_left = 42.0
	_hint.offset_top = -44.0
	_hint.offset_right = 640.0
	_hint.offset_bottom = -16.0
	_hint.add_theme_font_size_override("font_size", 15)
	_hint.add_theme_color_override("font_color", Color(0.92, 0.89, 0.80, 0.9))
	_hint.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.04, 0.9))
	_hint.add_theme_constant_override("outline_size", 3)
	root.add_child(_hint)

	_prompt = PanelContainer.new()
	_prompt.anchor_left = 0.5
	_prompt.anchor_right = 0.5
	_prompt.anchor_top = 1.0
	_prompt.anchor_bottom = 1.0
	_prompt.offset_left = -280.0
	_prompt.offset_right = 280.0
	_prompt.offset_top = -118.0
	_prompt.offset_bottom = -68.0
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.04, 0.05, 0.88)
	style.set_border_width_all(1)
	style.border_color = Color(0.92, 0.86, 0.70, 0.35)
	style.set_corner_radius_all(8)
	_prompt.add_theme_stylebox_override("panel", style)
	root.add_child(_prompt)

	# 对弈期间只保留中间提示，四角文字全部隐藏
	title.hide()
	subtitle.hide()
	legend.hide()
	_turn_label.hide()
	_hint.hide()

	_prompt_label = Label.new()
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_font_size_override("font_size", 17)
	_prompt_label.add_theme_color_override("font_color", Color(0.95, 0.93, 0.86))
	_prompt.add_child(_prompt_label)
	_prompt.hide()


func _build_dialogue() -> void:
	_dialogue = TTTDialogue.new()
	_dialogue.name = "TTTDialogue"
	add_child(_dialogue)


func _load_dialogues() -> void:
	if not FileAccess.file_exists(DIALOGUE_PATH):
		push_warning("TTTRuinsBoard: 找不到台词文件 " + DIALOGUE_PATH)
		return
	var file := FileAccess.open(DIALOGUE_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		_dialogues = parsed


func _show_event(event: String, context: Dictionary = {}) -> void:
	var lines: Array = _dialogues.get(event, [])
	await _show_event_lines(event, lines, context)


func _show_event_lines(event: String, lines: Array, context: Dictionary) -> void:
	if lines.is_empty():
		return
	var previous := _state
	_state = "dialogue"
	player.set_movement_enabled(false)
	if _dialogue.present(lines, context):
		await _dialogue.finished
	_state = previous
	if active and _state == "player":
		player.set_movement_enabled(true)


# --------------------------------------------------------------------------
# 进出
# --------------------------------------------------------------------------

func can_start() -> bool:
	if active or player == null:
		return false
	return Vector2(player.global_position.x - _center.x, player.global_position.z - _center.z).length() <= 4.2


func start_board() -> void:
	if active:
		return
	active = true
	main._ttt_mode = true

	_saved_player_xform = player.global_transform
	_saved_player_yaw = player.camera_yaw
	_saved_shu_xform = shu.global_transform
	_saved_hua_xform = hua.global_transform if hua != null else Transform3D.IDENTITY
	_saved_shu_physics = shu.is_physics_processing()
	_saved_shu_process = shu.is_processing()
	_saved_hua_physics = hua.is_physics_processing() if hua != null else false
	_saved_hua_process = hua.is_processing() if hua != null else false

	shu.start_following(null)
	shu.set_physics_process(false)
	shu.set_process(false)
	var shu_area := shu.get_node_or_null("InteractArea") as Area3D
	if shu_area:
		shu_area.monitoring = false
	if hua != null:
		hua.start_following(null)
		hua.set_physics_process(false)
		hua.set_process(false)

	_player_move_to(_center + Vector3(0, 0, 3.05))
	player.camera_yaw = 0.0
	player.set_movement_enabled(true)
	player.velocity = Vector3.ZERO

	shu.global_position = Vector3(
		_center.x, world.get_height(_center.x, _center.z - 3.05), _center.z - 3.05
	)
	shu.rotation.y = 0.0
	if hua != null:
		hua.global_position = Vector3(
			_center.x - 4.6, world.get_height(_center.x - 4.6, _center.z + 1.4), _center.z + 1.4
		)
		hua.rotation.y = -PI * 0.5

	main_camera.current = false
	_board_camera.current = true
	main_hud.visible = false
	_hud.visible = true
	_world_label.hide()
	_result_label.hide()
	_clear_board()
	_begin_player_turn()

	if _has_lines("start"):
		await _show_event("start", {})


func exit_board() -> void:
	if not active:
		return
	if _ai_tween and _ai_tween.is_valid():
		_ai_tween.kill()
	if _dialogue != null:
		_dialogue.close_now()
	_clear_board()

	player.global_transform = _saved_player_xform
	player.camera_yaw = _saved_player_yaw
	player.velocity = Vector3.ZERO
	player.set_movement_enabled(true)

	shu.global_transform = _saved_shu_xform
	shu.set_physics_process(_saved_shu_physics)
	shu.set_process(_saved_shu_process)
	var shu_area := shu.get_node_or_null("InteractArea") as Area3D
	if shu_area:
		shu_area.monitoring = true

	if hua != null:
		hua.global_transform = _saved_hua_xform
		hua.set_physics_process(_saved_hua_physics)
		hua.set_process(_saved_hua_process)
		hua.start_following(player)

	_board_camera.current = false
	main_camera.current = true
	_hud.visible = false
	main_hud.visible = true
	_world_label.show()
	if _result_label:
		_result_label.hide()

	active = false
	main._ttt_mode = false
	_state = "idle"


# --------------------------------------------------------------------------
# 回合 / 直接落子
# --------------------------------------------------------------------------

func _begin_player_turn() -> void:
	_state = "player"
	if active:
		player.set_movement_enabled(true)
	_set_turn("物 的回合")
	_prompt.hide()


func try_interact() -> void:
	if not active or _state != "player":
		return
	var cell := _nearest_empty_cell()
	if cell < 0:
		return
	await _place_player(cell)


func _place_player(index: int) -> void:
	var ai_wins := _board.immediate_win_cells("A")
	var blocked := ai_wins.has(index)

	_board.place(index, "P")
	_spawn_stone(index, true)

	if _board.winner() == "P":
		_finish_game("win")
		return
	if _board.is_full():
		_finish_game("draw")
		return

	if blocked:
		await _show_event("blocked", {})
	if not active:
		return
	_start_ai_turn()


func _start_ai_turn() -> void:
	if _board.winner() != "" or _board.is_full():
		return
	_state = "ai"
	player.set_movement_enabled(false)
	_set_turn("数 的回合")
	await get_tree().create_timer(0.35, true).timeout
	if not active:
		return

	var player_wins := _board.immediate_win_cells("P")
	var ai_wins := _board.immediate_win_cells("A")
	var cell := -1
	var ai_blocked := false

	if not ai_wins.is_empty():
		cell = ai_wins[0]
	elif not player_wins.is_empty():
		cell = player_wins[0]
		ai_blocked = true
	else:
		cell = _choose_normal_move()

	if cell < 0:
		_finish_game("draw")
		return

	var stone := _make_stone(false)
	add_child(stone)
	stone.position = shu.global_position + Vector3(0, 1.0, 0)
	_pieces.append(stone)
	var target := _cell_positions[cell] + Vector3(0, 0.2, 0)
	shu.rotation.y = atan2(target.x - shu.global_position.x, target.z - shu.global_position.z)
	_ai_tween = create_tween()
	_ai_tween.tween_property(stone, "position", target, 0.45) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await _ai_tween.finished
	if not active:
		return

	_board.place(cell, "A")
	if _place_white_sound:
		_place_white_sound.play()

	if _board.winner() == "A":
		_finish_game("lose")
		return
	if _board.is_full():
		_finish_game("draw")
		return

	if ai_blocked:
		await _show_event("ai_blocked", {})
	if not active:
		return
	_begin_player_turn()


func _choose_normal_move() -> int:
	var free := _board.available_cells()
	if free.is_empty():
		return -1
	if free.has(4):
		return 4
	var corners := [0, 2, 6, 8]
	var free_corners := corners.filter(func(i): return free.has(i))
	if not free_corners.is_empty():
		return free_corners[_rng.randi_range(0, free_corners.size() - 1)]
	return free[_rng.randi_range(0, free.size() - 1)]


func _finish_game(result: String) -> void:
	_state = "over"
	player.set_movement_enabled(false)
	_set_turn("物 胜" if result == "win" else ("数 胜" if result == "lose" else "平局"))
	_hint.text = "对局结束 · 与数交谈"
	_show_result(result)
	await get_tree().create_timer(1.1, true).timeout
	if not active:
		return
	_hide_result()
	finished.emit(result)


func _show_result(result: String) -> void:
	if _result_label == null:
		return
	_result_label.text = "物 胜" if result == "win" else ("数 胜" if result == "lose" else "平局")
	_result_label.modulate.a = 0.0
	_result_label.show()
	var tw := create_tween()
	tw.tween_property(_result_label, "modulate:a", 1.0, 0.18)


func _hide_result() -> void:
	if _result_label:
		_result_label.hide()


func get_post_lines(result: String) -> Array:
	return _dialogues.get("post_" + result, [])

# --------------------------------------------------------------------------
# 棋子 / 提示
# --------------------------------------------------------------------------

func _process(_delta: float) -> void:
	if not active:
		if _world_label and player:
			var d := Vector2(
				player.global_position.x - _center.x,
				player.global_position.z - _center.z
			).length()
			_world_label.visible = d < 12.0
		return

	if player:
		var p := player.global_position
		p.x = clampf(p.x, _center.x - 5.4, _center.x + 5.4)
		p.z = clampf(p.z, _center.z - 4.2, _center.z + 4.2)
		player.global_position = p
	_update_prompt()


func _update_prompt() -> void:
	if _state != "player":
		_prompt.hide()
		return
	var cell := _nearest_cell()
	if cell < 0:
		_prompt.hide()
		return
	if _board.can_place(cell):
		_prompt_label.text = "Q 在这里放黑子"
	else:
		_prompt_label.text = "这里已经有棋子"
	_prompt.show()


func _nearest_empty_cell() -> int:
	var cell := _nearest_cell()
	if cell >= 0 and _board.can_place(cell):
		return cell
	return -1


func _nearest_cell() -> int:
	var best := -1
	var best_d := 2.65
	for i in _cell_positions.size():
		var pos := _cell_positions[i]
		var d := Vector2(
			player.global_position.x - pos.x,
			player.global_position.z - pos.z
		).length()
		if d < best_d:
			best_d = d
			best = i
	return best


func _set_turn(text: String) -> void:
	if _turn_label:
		_turn_label.text = text


func _spawn_stone(index: int, is_black: bool) -> void:
	var stone := _make_stone(is_black)
	add_child(stone)
	stone.position = _cell_positions[index] + Vector3(0, 0.2, 0)
	_pieces.append(stone)
	if is_black and _place_black_sound:
		_place_black_sound.play()


func _make_stone(is_black: bool) -> Node3D:
	var stone := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.27
	mesh.height = 0.34
	mesh.radial_segments = 20
	mesh.rings = 8
	stone.mesh = mesh
	stone.scale = Vector3(1.0, 0.55, 1.0)
	stone.material_override = _material(
		Color(0.045, 0.045, 0.04) if is_black else Color(0.93, 0.92, 0.88),
		0.35 if is_black else 0.5
	)
	return stone


func _clear_board() -> void:
	for piece in _pieces:
		if is_instance_valid(piece):
			piece.queue_free()
	_pieces.clear()
	_board.reset()


func _has_lines(event: String) -> bool:
	var lines: Array = _dialogues.get(event, [])
	return not lines.is_empty()


func _player_move_to(target: Vector3) -> void:
	player.global_position = Vector3(target.x, world.get_height(target.x, target.z), target.z)
	player.rotation.y = 0.0
	player.velocity = Vector3.ZERO


# --------------------------------------------------------------------------
# 输入 / 小工具
# --------------------------------------------------------------------------

func _register_actions() -> void:
	_add_key("ttt_advance", KEY_SPACE)
	_add_key("ttt_advance", KEY_ENTER)
	_add_button("ttt_advance", JOY_BUTTON_A)


func _build_audio() -> void:
	_place_black_sound = _make_sound_player(620.0, 0.075)
	_place_white_sound = _make_sound_player(930.0, 0.065)


func _make_sound_player(freq: float, duration: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = _make_click(freq, duration)
	player.volume_db = -7.0
	add_child(player)
	return player


func _make_click(freq: float, duration: float) -> AudioStreamWAV:
	var rate := 22050
	var count := int(rate * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t := float(i) / float(rate)
		var env := exp(-t * 42.0)
		var sample := sin(TAU * freq * t) * 0.55
		sample += sin(TAU * freq * 2.05 * t) * 0.18
		sample *= env
		var v := int(clampf(sample, -1.0, 1.0) * 30000.0)
		var uv := v & 0xFFFF
		data[i * 2] = uv & 0xFF
		data[i * 2 + 1] = (uv >> 8) & 0xFF

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = false
	stream.data = data
	return stream


func _add_key(action: String, keycode: int) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for event in InputMap.action_get_events(action):
		if event is InputEventKey and event.physical_keycode == keycode:
			return
	var key := InputEventKey.new()
	key.physical_keycode = keycode
	InputMap.action_add_event(action, key)


func _add_button(action: String, button_index: int) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for event in InputMap.action_get_events(action):
		if event is InputEventJoypadButton and event.button_index == button_index:
			return
	var button := InputEventJoypadButton.new()
	button.button_index = button_index
	InputMap.action_add_event(action, button)


func _font() -> SystemFont:
	var font := SystemFont.new()
	font.font_names = PackedStringArray([
		"Microsoft YaHei UI", "Microsoft YaHei",
		"Noto Sans CJK SC", "Source Han Sans SC", "PingFang SC", "sans-serif",
	])
	font.allow_system_fallback = true
	return font


func _material(color: Color, roughness := 0.9, metallic := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material
