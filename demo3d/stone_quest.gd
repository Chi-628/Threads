extends Node3D
## 「地要过河」这一关：
##   1. 河边有一道空气墙，过不去
##   2. 周围 30 米随机散落几块大石头，靠近按 Q 拾起
##   3. 搬到地面前的三块石位上放下（按 Q）
##   4. 三块放齐 → 演出：石头飞上河面变成踏脚石，地/化/物依次走过去
##   5. 过河后按 E 触发对话 → 空气墙消失、地消失

signal quest_finished

const RIVER_CENTER := Vector2(54.5, -138.5)
const RIVER_NORMAL := Vector2(0.7071, 0.7071)   # 垂直河、指向地所在的一侧
const RIVER_TANGENT := Vector2(-0.7071, 0.7071)  # 沿河方向

@export var stone_count := 3          # 需要几块石头
@export var spawn_extra := 3          # 额外散落几块（多出来的也可以捡）
@export var pickup_range := 2.8
@export var place_range := 3.0
@export var scatter_radius := 30.0
@export var walk_speed := 3.4

var _main: Node3D
var _player: CharacterBody3D
var _npc_di: Node3D
var _npc_hua: Node3D
var _world: Node
var _prompt: PanelContainer
var _prompt_label: RichTextLabel

var _stones: Array[Node3D] = []
var _sockets: Array[Node3D] = []
var _all_sockets: Array[Node3D] = []
var _placed: Array[Node3D] = []
var _cam_follow: Node3D      # 已放进石位的石头
var _bridge_points: Array[Vector3] = []
var _carrying: Node3D = null
var _active := false
var _cutscene := false
var _waiting_e := false
var _crossed := false
var _wall: StaticBody3D

## 过河之后的对话
const CROSS_LINES: Array = [
	{"speaker": "地", "text": "你们有没有发现，石头放下后，水流发生了变化？", "speed": 22.0},
	{"speaker": "物", "text": "这怎么了吗？", "speed": 22.0},
	{"speaker": "地", "text": "你知道地球如今的山川，究竟是如何演变来的吗？", "speed": 22.0},
	{"speaker": "地", "text": "就像这三个石头一样。", "speed": 22.0},
	{"speaker": "地", "text": "石头挡住部分水流，泥沙容易淤积，石缝也为水生小生物提供住所。", "speed": 22.0},
	{"speaker": "地", "text": "下游的那个湖泊也会因失去水源，而成为咸水湖。", "speed": 22.0},
	{"speaker": "地", "text": "湖岸旁边的一切，也会发生翻天覆地的变化。", "speed": 22.0},
	{"speaker": "地","text": "地球诞生之初，也是被千千万万个“石头”所这样改变，塑造。","speed": 22.0,
		"choices": [
			{"text": "「为什么会带来这么多一连串的反应？」", "next": 8},
			{"text": "「这会与我们无法离开地球有关吗？」", "next":9},
		],
	},
	{"speaker": "地", "text": "因为地球的地貌，一直离不开物理和化学等等其他学科的共同作用。", "speed": 22.0, "next":10},
	{"speaker": "地", "text": "或许吧，但是你们何必着急离开呢？", "speed": 22.0},
	{"speaker": "地", "text": "慢慢走吧，多看看这里美丽的风景。", "speed": 22.0},
]


## 地消失后 1 秒触发的"物 + 化"对话（占位，自己补）
const AFTER_LINES: Array = [
	{"speaker": "物", "text": "唉？地？", "speed": 22.0},
	{"speaker": "化", "text": "他怎么凭空消失了？", "speed": 22.0},
	{"speaker": "物", "text": "不对，河里面的石头怎么也都不见了？", "speed": 22.0},
]


func _ready() -> void:
	add_to_group("stone_quest")
	_main = get_parent()
	_player = get_tree().get_first_node_in_group("player") as CharacterBody3D
	_world = get_tree().get_first_node_in_group("game_world")
	_npc_di = _main.get_node_or_null("NPC_Di")
	_npc_hua = _main.get_node_or_null("NPC")
	_setup_prompt()
	_build_sockets()
	_build_air_wall()
	set_process(false)


# ---------------------------------------------------------------- 场景搭建

func _setup_prompt() -> void:
	var src := _main.get_node_or_null("HUD/Prompt") as PanelContainer
	if src == null:
		return
	_prompt = src.duplicate() as PanelContainer
	_prompt.name = "QuestPrompt"
	_prompt.visible = false
	_prompt.offset_top = -196.0
	_prompt.offset_bottom = -160.0
	_prompt.add_to_group("quest_prompt")
	_main.get_node("HUD").add_child(_prompt)
	_prompt_label = _prompt.get_node_or_null("Margin/Label") as RichTextLabel


func _show_prompt(text: String) -> void:
	if _prompt == null:
		return
	if _prompt_label != null:
		_prompt_label.text = "[center]" + text + "[/center]"
	_prompt.visible = true


func _hide_prompt() -> void:
	if _prompt != null:
		_prompt.visible = false


func _build_sockets() -> void:
	for i in stone_count:
		var offset := (i - (stone_count - 1) * 0.5) * 1.7
		var p := RIVER_CENTER + RIVER_NORMAL * 8.6 + RIVER_TANGENT * offset
		var socket := Node3D.new()
		socket.name = "Socket%d" % i
		add_child(socket)
		socket.global_position = Vector3(p.x, _ground(p.x, p.y) + 0.06, p.y)
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.34
		torus.outer_radius = 0.42
		torus.rings = 24
		ring.mesh = torus
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.88, 0.55, 0.55)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.82, 0.4)
		mat.emission_energy_multiplier = 0.7
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ring.material_override = mat
		socket.add_child(ring)
		socket.visible = false
		_sockets.append(socket)
		_all_sockets.append(socket)
		# 河面上的落点
		var b := RIVER_CENTER + RIVER_NORMAL * (2.2 - i * 2.2)
		_bridge_points.append(Vector3(b.x, 0.0, b.y))


func _build_air_wall() -> void:
	if _wall != null:
		return
	_wall = StaticBody3D.new()
	_wall.name = "RiverAirWall"
	_wall.collision_layer = 1
	_wall.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.7, 7.0, 34.0)
	cs.shape = box
	_wall.add_child(cs)
	add_child(_wall)
	var p := RIVER_CENTER + RIVER_NORMAL * 5.6
	_wall.global_position = Vector3(p.x, _ground(p.x, p.y) + 2.5, p.y)
	_wall.global_rotation.y = atan2(RIVER_TANGENT.x, RIVER_TANGENT.y)
	_wall.visible = false


func _spawn_stones() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var tries := 0
	var total := stone_count + spawn_extra
	while _stones.size() < total and tries < 400:
		tries += 1
		var ang := rng.randf() * TAU
		var r := rng.randf_range(6.0, scatter_radius)
		var x := _npc_di.global_position.x + cos(ang) * r
		var z := _npc_di.global_position.z + sin(ang) * r
		if _in_river(x, z):
			continue
		# 只在地这一侧的岸边刷，别刷到对岸（过不去也捡不到）
		if Vector2(x - RIVER_CENTER.x, z - RIVER_CENTER.y).dot(RIVER_NORMAL) < 6.0:
			continue
		var y := _ground(x, z)
		if y < -12.0:
			continue
		var too_close := false
		for s in _stones:
			if Vector2(s.global_position.x - x, s.global_position.z - z).length() < 4.0:
				too_close = true
				break
		if too_close:
			continue
		_stones.append(_make_stone(Vector3(x, y + 0.68, z)))


func _make_stone(pos: Vector3) -> Node3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var r := randf_range(0.45, 0.62)
	var cs := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = r * 0.85
	cs.shape = sphere
	body.add_child(cs)

	# 随机抖动的立方体 + 平面着色 = 棱角分明的石头
	var mi := MeshInstance3D.new()
	mi.mesh = _make_rock_mesh(r)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.46, 0.44, 0.41)
	mat.roughness = 1.0
	mi.material_override = mat
	body.add_child(mi)
	mi.rotation = Vector3(randf_range(-0.15, 0.15), randf() * TAU, randf_range(-0.15, 0.15))

	add_child(body)
	body.global_position = pos
	body.rotation.y = randf() * TAU
	body.add_to_group("quest_stone")
	return body


# ---------------------------------------------------------------- 交互

## 调试用：把整个关卡恢复到"还没开始"的状态
func reset_quest() -> void:
	if DialogueManager.is_busy():
		DialogueManager.stop_dialogue()
	_active = false
	_cutscene = false
	_waiting_e = false
	_crossed = false
	_cam_follow = null
	_carrying = null
	for s in _stones:
		if is_instance_valid(s):
			s.queue_free()
	_stones.clear()
	for s in _placed:
		if is_instance_valid(s):
			s.queue_free()
	_placed.clear()
	_sockets = _all_sockets.duplicate()
	for s in _sockets:
		if is_instance_valid(s):
			s.visible = false
			var ring := s.get_child(0)
			if ring != null:
				ring.visible = true
	_build_air_wall()
	if _player != null:
		_player.set_physics_process(true)
		_player.set_movement_enabled(true)
	_hide_prompt()
	print("StoneQuest: 已重置")


func is_active() -> bool:
	return _active


func begin() -> void:
	if _active:
		return
	_active = true
	for s in _sockets:
		s.visible = true
	_spawn_stones()
	_wall.visible = false      # 不可见的墙本来就不用 visible，这里只是保险
	set_process(true)
	_show_prompt("帮忙找 [color=#f4d47c][b]%d[/b][/color] 块大石头，搬到发光的圈里" % stone_count)


func _process(_delta: float) -> void:
	if _cutscene:
		_update_cutscene_cam()
		return
	if not _active:
		return
	if _player == null:
		return
	if _crossed:
		_update_crossed_state()
		return
	if _carrying != null:
		_carrying.global_position = _player.global_position + Vector3(0, 2.75, 0)
		var socket := _nearest_socket()
		if socket != null:
			_show_prompt("按 [color=#f4d47c][b]Q[/b][/color] 放下石头")
		else:
			_show_prompt("把石头搬到地面前发光的圈里")
		return
	_update_objective()
	var stone := _nearest_stone()
	if stone != null:
		_show_prompt("按 [color=#f4d47c][b]Q[/b][/color] 拾起石头")
	else:
		_show_prompt("附近找找大石头（%d/%d）" % [_placed.size(), stone_count])


## 过河之后：走近地提示按 E，按了才进对话
func _update_crossed_state() -> void:
	if _npc_di == null or not _npc_di.visible:
		_hide_prompt()
		return
	var d := _player.global_position.distance_to(_npc_di.global_position)
	if d <= 4.0 and not DialogueManager.is_busy():
		_waiting_e = true
		_main.call("_show_prompt", false, true)   # 先关掉主提示，避免两个「按 E」叠一起
		_show_prompt("按 [color=#f4d47c][b]E[/b][/color] 与地交谈")
	else:
		_waiting_e = false
		_hide_prompt()


func _update_objective() -> void:
	var obj := _main.get_node_or_null("HUD/Objective") as Label
	if obj == null:
		return
	if _carrying != null:
		obj.text = "目标：把石头搬进地面前的圈里"
	else:
		obj.text = "目标：找大石头   %d/%d" % [_placed.size(), stone_count]


func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_Q:
		interact()
	elif event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_E and _waiting_e:
		_after_cross_dialogue()


func interact() -> void:
	if not _active or _cutscene:
		return
	if _carrying != null:
		var socket := _nearest_socket()
		if socket != null:
			_place_into(socket)
		return
	var stone := _nearest_stone()
	if stone != null:
		_carrying = stone
		_update_objective()
		var cs := stone.get_child(0) as CollisionShape3D
		if cs != null:
			cs.disabled = true
		_game_pop(stone)


func _nearest_stone() -> Node3D:
	var best: Node3D = null
	var best_d := pickup_range
	for s in _stones:
		if s == _carrying or s in _placed:
			continue
		var d := _player.global_position.distance_to(s.global_position)
		if d < best_d:
			best_d = d
			best = s
	return best


func _nearest_socket() -> Node3D:
	var best: Node3D = null
	var best_d := place_range
	for s in _sockets:
		if s in _placed:
			continue
		var d := _player.global_position.distance_to(s.global_position)
		if d < best_d:
			best_d = d
			best = s
	return best


func _place_into(socket: Node3D) -> void:
	var stone := _carrying
	_carrying = null
	_placed.append(stone)
	_sockets.erase(socket)
	socket.get_child(0).visible = false
	var tw := create_tween()
	tw.tween_property(stone, "global_position", socket.global_position + Vector3(0, 0.55, 0), 0.25)
	# 石头放好之后就能踩上去了，把碰撞重新打开
	await tw.finished
	var cs := stone.get_child(0) as CollisionShape3D
	if cs != null:
		cs.disabled = false
	if _placed.size() >= stone_count:
		_start_bridge()


## 演出时把对话相机固定在人前方，正面拍他走过来
func _update_cutscene_cam() -> void:
	if _cam_follow == null or _main == null:
		return
	var cam = _main.get("_dialogue_cam")
	if cam == null:
		return
	var face: Vector3 = _cam_follow.global_position + Vector3(0, 0.92, 0)
	# 相机站在这条"过河方向"的前方，人朝它走过来，所以拍到的是正脸
	var ahead := face + Vector3(RIVER_NORMAL.x, 0.0, RIVER_NORMAL.y) * -6.0 + Vector3(0, 0.7, 0)
	_main.set("_cam_from", ahead)
	_main.set("_cam_target", face)
	cam.current = true


# ---------------------------------------------------------------- 演出

func _start_bridge() -> void:
	_cutscene = true
	if _main.get("_dialogue_cam") != null:
		_main.get("_dialogue_cam").current = true
	_hide_prompt()
	_player.set_movement_enabled(false)
	_player.velocity = Vector3.ZERO

	# 1) 三块石头飞上河面，排成踏脚石
	var tw := create_tween().set_parallel(true)
	for i in _placed.size():
		var target := _bridge_points[i]
		target.y = _water(target.x, target.z) + 0.25
		tw.tween_property(_placed[i], "global_position", target, 0.9).set_trans(Tween.TRANS_SINE)
	await tw.finished
	# 踏脚石一落定，河就通了
	if _wall != null:
		_wall.queue_free()
		_wall = null
	await get_tree().create_timer(0.3).timeout

	# 2) 地、化、物依次踩石头过河
	var path: Array[Vector3] = []
	for p in _bridge_points:
		path.append(Vector3(p.x, _water(p.x, p.z) + 0.75, p.z))
	var tangent := Vector3(RIVER_TANGENT.x, 0.0, RIVER_TANGENT.y)
	var inland := Vector3(-RIVER_NORMAL.x, 0.0, -RIVER_NORMAL.y)
	var far_bank := RIVER_CENTER + RIVER_NORMAL * -9.5
	var far := Vector3(far_bank.x, _ground(far_bank.x, far_bank.y) + 0.05, far_bank.y)

	# 地先过河，再往内陆多走两步，转身等他们
	await _walk_across(_npc_di, path, far + inland * 2.4)
	await get_tree().create_timer(0.35).timeout
	if _npc_di != null:
		_npc_di.rotation.y = atan2(-inland.x, -inland.z)
	await get_tree().create_timer(0.5).timeout

	# 化站左边、物站右边，沿河岸切线分开，不会和地撞在一起
	var hua_done := [false]
	var player_done := [false]
	_walk_async(_npc_hua, path, far + tangent * 2.2, hua_done)
	_walk_async(_player, path, far + tangent * -2.2, player_done)
	while not (hua_done[0] and player_done[0]):
		await get_tree().process_frame

	# 3) 过河后恢复自由活动，走近地才出现「按 E」
	if _player != null:
		var pp := _player.global_position
		var col_y := pp.y
		if _world != null and _world.has_method("get_height"):
			col_y = float(_world.call("get_height", pp.x, pp.z))
		_player.global_position = Vector3(pp.x, col_y + 0.06, pp.z)
		_player.velocity = Vector3.ZERO
		_player.set_physics_process(true)
		_player.set_movement_enabled(true)
	_cutscene = false
	_cam_follow = null
	_crossed = true
	_main.get("_camera").current = true
	_main.get("_camera").make_current()
	_hide_prompt()


func _walk_async(node: Node3D, path: Array[Vector3], landing: Vector3, flag: Array) -> void:
	await _walk_across(node, path, landing)
	flag[0] = true


func _walk_across(node: Node3D, path: Array[Vector3], landing: Vector3) -> void:
	if node == null:
		return
	node.set_physics_process(false)
	node.set_process(false)
	# 走路动作
	var ap := node.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap != null:
		ap.process_mode = Node.PROCESS_MODE_ALWAYS
		ap.speed_scale = 1.0
		if ap.has_animation("walk"):
			var wa := ap.get_animation("walk")
			if wa != null:
				wa.loop_mode = Animation.LOOP_LINEAR
			ap.play("walk", 0.2)
	# 镜头对着这个人
	_cam_follow = node
	var points: Array[Vector3] = [node.global_position]
	for p in path:
		points.append(p)
	points.append(landing)
	for i in range(points.size() - 1):
		var a: Vector3 = node.global_position
		var b: Vector3 = points[i + 1]
		var flat := Vector2(b.x - a.x, b.z - a.z).length()
		var dur := maxf(flat / walk_speed, 0.2)
		var yaw := atan2(b.x - a.x, b.z - a.z)
		if node == _player:
			node.rotation.y = yaw + PI     # 玩家模型朝 -Z
		else:
			node.rotation.y = yaw
		var tw := create_tween()
		tw.tween_method(func(t: float) -> void:
			var p := a.lerp(b, t)
			# 每帧重新贴地：陆地上踩地面，河面上踩踏脚石
			p.y = maxf(_ground(p.x, p.z) + 0.05, _water(p.x, p.z) + 0.32)
			p.y += sin(t * PI) * 0.12
			node.global_position = p
		, 0.0, 1.0, dur)
		await tw.finished
	if ap != null and ap.has_animation("idle"):
		ap.play("idle", 0.2)
	# 走完把 NPC 的跟随/朝向逻辑还回去（化要接着跟物走）
	if node != _player:
		node.set_physics_process(true)
		node.set_process(true)


func _after_cross_dialogue() -> void:
	_waiting_e = false
	_cutscene = false
	_cam_follow = null
	_hide_prompt()
	if _main != null and _main.has_method("_start_dialogue_with") and _npc_di != null:
		_main.call("_start_dialogue_with", _npc_di, CROSS_LINES)
		DialogueManager.dialogue_finished.connect(_on_cross_dialogue_finished, CONNECT_ONE_SHOT)
	else:
		_on_cross_dialogue_finished()


## 对话结束：空气墙消失、地消失、交还操作权
func _on_cross_dialogue_finished() -> void:
	if _wall != null:
		_wall.queue_free()
		_wall = null
	if _npc_di != null:
		_npc_di.visible = false
		_npc_di.collision_layer = 0
		_npc_di.set_physics_process(false)
	if _player != null:
		_player.set_physics_process(true)
		_player.set_movement_enabled(true)

	# 地消失 1 秒后，物和化聊两句（内容你补）
	await get_tree().create_timer(1.0).timeout
	if _main != null and _main.has_method("_start_dialogue_with") and _npc_hua != null:
		_main.call("_start_dialogue_with", _npc_hua, AFTER_LINES)
		DialogueManager.dialogue_finished.connect(que_finished_safe, CONNECT_ONE_SHOT)
	else:
		que_finished_safe()


func que_finished_safe() -> void:
	# 河里的踏脚石、没搬完的石头全部消失
	for s in _placed:
		if is_instance_valid(s):
			s.queue_free()
	_placed.clear()
	for s in _stones:
		if is_instance_valid(s):
			s.queue_free()
	_stones.clear()
	if _carrying != null and is_instance_valid(_carrying):
		_carrying.queue_free()
	_carrying = null
	quest_finished.emit()


# ---------------------------------------------------------------- 小工具

func _ground(x: float, z: float) -> float:
	if _world != null and _world.has_method("get_visual_height"):
		return float(_world.call("get_visual_height", x, z))
	return 0.0


func _water(x: float, z: float) -> float:
	if _world != null and _world.has_method("get_water_level"):
		return float(_world.call("get_water_level", x, z))
	return -3.7656


func _in_river(x: float, z: float) -> bool:
	return _water(x, z) > -9999.0


func _game_pop(node: Node3D) -> void:
	var tw := create_tween()
	tw.tween_property(node, "scale", Vector3.ONE * 1.15, 0.08)
	tw.tween_property(node, "scale", Vector3.ONE, 0.08)


## 生成一块不规则的石头：8 个角随机抖动 + 平面着色
func _make_rock_mesh(r: float) -> ArrayMesh:
	var pts: Array[Vector3] = []
	for i in 8:
		var v := Vector3(
			-1.0 if (i & 1) == 0 else 1.0,
			-1.0 if (i & 2) == 0 else 1.0,
			-1.0 if (i & 4) == 0 else 1.0
		) * r * 0.72
		v += Vector3(
			randf_range(-0.22, 0.22),
			randf_range(-0.22, 0.22),
			randf_range(-0.22, 0.22)
		) * r
		pts.append(v)
	var faces := [
		[0, 2, 3], [0, 3, 1],
		[4, 5, 7], [4, 7, 6],
		[0, 1, 5], [0, 5, 4],
		[2, 6, 7], [2, 7, 3],
		[0, 4, 6], [0, 6, 2],
		[1, 3, 7], [1, 7, 5],
	]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for f in faces:
		for idx in f:
			st.add_vertex(pts[idx])
	st.generate_normals()
	return st.commit()
