class_name Player3D
extends CharacterBody3D
## 3D 玩家：相机相对的 WASD 移动、走路/待机动画。
## 对话期间由 Main3D 调用 set_movement_enabled(false)。

@export var move_speed := 5.2
@export var acceleration := 24.0
@export var turn_speed := 14.0
@export var jump_velocity := 5.2
## 动画里走路循环对应的速度，用来把 walk 的播放速度匹配到实际移速。
@export var walk_cycle_speed := 2.6
## 在水里游泳的水平速度
@export var swim_speed := 3.0
## 浮在水面时，脚底比水面低多少（负数 = 脚在水下）
@export var float_offset := -0.35
## 浮力弹簧强度：越大越快浮上来
@export var buoyancy := 3.4
## 水里按空格上浮的速度
@export var swim_up_speed := 2.4
## 走路脚步声（从草地录音里切出来的 4 个真实脚步，随机播），停下/腾空/游泳都不响
@export var footstep_sounds: Array[AudioStream] = [
	preload("res://assets/audio/footstep_grass_1.wav"),
	preload("res://assets/audio/footstep_grass_2.wav"),
	preload("res://assets/audio/footstep_grass_3.wav"),
	preload("res://assets/audio/footstep_grass_4.wav"),
]
## 两步之间的间隔（秒），跑起来会按速度自动变密
@export var footstep_interval := 0.42
@export var footstep_volume_db := -14.0
## 入水时的水花音效（掉进湖里/河里触发一次）
@export var splash_sound: AudioStream = preload("res://assets/audio/water_splash.wav")
@export var splash_volume_db := -8.0
## 在水里游动时的划水声（每隔一会儿响一次）
@export var swim_stroke_sound: AudioStream = preload("res://assets/audio/water_stroke.wav")
@export var swim_stroke_interval := 0.85
@export var swim_stroke_volume_db := -17.0

## 摄像机水平朝向（弧度），由 Main3D 每帧写入，用于相机相对移动。
var camera_yaw := 0.0
var can_move := true

var _anim: AnimationPlayer
var _current_anim := ""
var _model_base_y := 0.93
var _world: GameWorld = null
var _step_player: AudioStreamPlayer
var _step_t := 0.0
var _splash_player: AudioStreamPlayer
var _stroke_player: AudioStreamPlayer
var _stroke_t := 0.0
var _was_in_water := false
var _water_level := -10000.0
var _in_water := false

@onready var _model_pivot: Node3D = $ModelPivot


func _ready() -> void:
	_register_move_actions()
	_model_base_y = _model_pivot.position.y + 0.38   # 球心抬高，避免下半截埋进草地
	safe_margin = 0.02
	floor_snap_length = 0.45
	floor_max_angle = deg_to_rad(60.0)
	_setup_animations()
	_world = _find_world()
	_setup_footsteps()
	_setup_splash()
	_setup_swim_stroke()


func _physics_process(delta: float) -> void:
	_update_water()

	if _in_water:
		_apply_buoyancy(delta)
	elif not is_on_floor():
		velocity.y -= 25.0 * delta
	else:
		velocity.y = 0.0

	if can_move and not _in_water and is_on_floor() and Input.is_action_just_pressed("jump"):
		velocity.y = jump_velocity

	var direction := Vector3.ZERO
	if can_move:
		var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		direction = Vector3(input.x, 0.0, input.y)
		if direction.length_squared() > 0.0001:
			direction = direction.rotated(Vector3.UP, camera_yaw).normalized()

	var speed := swim_speed if _in_water else move_speed
	var target := direction * speed
	velocity.x = move_toward(velocity.x, target.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, target.z, acceleration * delta)

	if direction.length_squared() > 0.0001:
		# 模型默认面朝 -Z（GLB 已在 ModelPivot 里纠正朝向）
		var target_yaw := atan2(-direction.x, -direction.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-turn_speed * delta))

	move_and_slide()
	_align_model_to_ground(delta)
	var planar_speed := Vector2(velocity.x, velocity.z).length()
	_update_animation(planar_speed)
	_update_footsteps(delta, planar_speed)
	_update_swim_stroke(delta, planar_speed)


# ── 脚步声：只在站立走路/跑动时触发，停下、腾空、游泳都不响 ──
func _setup_footsteps() -> void:
	if footstep_sounds.is_empty():
		return
	_step_player = AudioStreamPlayer.new()
	_step_player.name = "FootstepPlayer"
	_step_player.volume_db = footstep_volume_db
	_step_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_step_player)


func _update_footsteps(delta: float, planar_speed: float) -> void:
	if _step_player == null:
		return
	var walking := can_move and is_on_floor() and not _in_water and planar_speed > 0.6
	if not walking:
		_step_t = 0.0
		return
	# 走得越快，步频越高
	var rate := clampf(planar_speed / maxf(move_speed, 0.1), 0.55, 1.6)
	_step_t += delta * rate
	if _step_t >= footstep_interval:
		_step_t = 0.0
		_step_player.stream = footstep_sounds.pick_random()
		_step_player.pitch_scale = randf_range(0.96, 1.04)
		_step_player.volume_db = footstep_volume_db + randf_range(-1.5, 1.0)
		_step_player.play()


# ── 入水水花 ──
func _setup_splash() -> void:
	if splash_sound == null:
		return
	_splash_player = AudioStreamPlayer.new()
	_splash_player.name = "SplashPlayer"
	_splash_player.stream = splash_sound
	_splash_player.volume_db = splash_volume_db
	_splash_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_splash_player)


func _setup_swim_stroke() -> void:
	if swim_stroke_sound == null:
		return
	_stroke_player = AudioStreamPlayer.new()
	_stroke_player.name = "SwimStrokePlayer"
	_stroke_player.stream = swim_stroke_sound
	_stroke_player.volume_db = swim_stroke_volume_db
	_stroke_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_stroke_player)


## 在水里并且真的在游（有水平位移）才出手，站着泡着不响
func _update_swim_stroke(delta: float, planar_speed: float) -> void:
	if _stroke_player == null:
		return
	var swimming := can_move and _in_water and planar_speed > 0.4
	if not swimming:
		_stroke_t = 0.0
		return
	var rate := clampf(planar_speed / maxf(swim_speed, 0.1), 0.6, 1.5)
	_stroke_t += delta * rate
	if _stroke_t >= swim_stroke_interval:
		_stroke_t = 0.0
		_stroke_player.pitch_scale = randf_range(0.88, 1.02)
		_stroke_player.volume_db = swim_stroke_volume_db + randf_range(-1.5, 1.5)
		_stroke_player.play()


func _play_splash() -> void:
	if _splash_player == null:
		return
	# 落水越猛越响
	var impact := clampf(absf(velocity.y) / 9.0, 0.0, 1.0)
	_splash_player.volume_db = lerpf(splash_volume_db - 8.0, splash_volume_db + 2.0, impact)
	_splash_player.pitch_scale = randf_range(0.95, 1.05)
	_splash_player.play()


# ── 水：查询脚下水面高度，判断是否泡在水里 ──
func _find_world() -> GameWorld:
	var n := get_tree().get_first_node_in_group("game_world")
	if n is GameWorld:
		return n
	var p := get_parent()
	if p != null:
		var w := p.get_node_or_null("World")
		if w is GameWorld:
			return w
	return null


func _update_water() -> void:
	if _world == null:
		_water_level = -10000.0
		_in_water = false
		return
	_water_level = _world.get_water_level(global_position.x, global_position.z)
	# 带迟滞：入水要低于水面 0.1m，出水要高过水面 0.6m，避免贴水面时反复开关
	if global_position.y < _water_level + 0.10:
		_in_water = true
	elif global_position.y > _water_level + 0.60:
		_in_water = false
	# 刚入水的一瞬间播一次水花，扑通得越狠越响
	if _in_water and not _was_in_water:
		_play_splash()
	_was_in_water = _in_water


func _apply_buoyancy(delta: float) -> void:
	var target := _water_level + float_offset
	var diff := target - global_position.y
	# 用"目标上浮速度"而不是直接加速度：离水面越远越快，接近水面收敛，不会来回弹
	var want := clampf(diff * buoyancy, -3.2, 3.2)
	velocity.y = lerpf(velocity.y, want, 1.0 - exp(-7.0 * delta))
	# 水阻
	velocity.y *= 1.0 - minf(2.5 * delta, 0.6)
	# 空格上浮
	if can_move and Input.is_action_pressed("jump"):
		velocity.y = maxf(velocity.y, swim_up_speed)


## 让模型脚底比碰撞体略高一点，并根据坡度抬高，避免脚/裙摆插进地形。
## 保险：如果站到了视觉地面以下（悬空草地的空心区域），把人顶回地面
func _push_out_of_ground() -> void:
	if _world == null:
		return
	var gh: float = _world.visual_delta(0.0, 0.0)  # 占位，实际下面用真实坐标
	var vis: float = _world.get_visual_height(global_position.x, global_position.z)
	if global_position.y < vis - 0.25:
		global_position.y = vis + 0.02
		velocity.y = 0.0


func _align_model_to_ground(delta: float) -> void:
	if not is_on_floor():
		return

	var from := global_position + Vector3.UP * 1.2
	var to := global_position + Vector3.DOWN * 1.0
	var query := PhysicsRayQueryParameters3D.create(from, to, 1, [get_rid()])
	query.collide_with_areas = false
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return

	var normal: Vector3 = hit["normal"]
	var ground_delta: float = hit["position"].y - global_position.y
	var lift := 0.035 + (1.0 - normal.y) * 0.14
	# 视觉地形比碰撞面高的时候把模型抬起来，避免球陷进草里
	var vis := 0.0 if _in_water else (_world.visual_delta(global_position.x, global_position.z) if _world != null else 0.0)
	var target := clampf(_model_base_y + ground_delta + lift + vis, 0.90, 2.10)
	_model_pivot.position.y = lerpf(
		_model_pivot.position.y, target, 1.0 - exp(-12.0 * delta)
	)


## 对话开始时停住，并立刻切回 idle，避免暂停在半步的姿势。
func set_movement_enabled(enabled: bool) -> void:
	can_move = enabled
	if not enabled:
		velocity.x = 0.0
		velocity.z = 0.0
		_play_animation("idle", 0.1)


func _setup_animations() -> void:
	_anim = _find_animation_player(_model_pivot)
	if _anim == null:
		push_warning("Player3D: 模型里没有找到 AnimationPlayer。")
		return

	for anim_name in ["idle", "walk", "run"]:
		if _anim.has_animation(anim_name):
			_anim.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR

	_play_animation("idle", 0.0)


func _update_animation(speed: float) -> void:
	if _anim == null:
		return

	if not is_on_floor():
		_play_animation("fall" if velocity.y < 0.0 else "jump", 0.10)
		_anim.speed_scale = 1.0
		return

	var target := "idle"
	if speed >= 0.15:
		target = "run" if (speed >= walk_cycle_speed * 1.45 and _anim.has_animation("run")) else "walk"
	if target != _current_anim:
		_play_animation(target, 0.16)

	if target == "walk" or target == "run":
		_anim.speed_scale = clampf(speed / maxf(walk_cycle_speed, 0.1), 0.75, 2.2)
	else:
		_anim.speed_scale = 1.0


func _play_animation(anim_name: String, blend: float) -> void:
	if _anim == null or not _anim.has_animation(anim_name):
		return
	_current_anim = anim_name
	_anim.play(anim_name, blend)


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found:
			return found
	return null


# --------------------------------------------------------------------------
# 输入映射（运行时注册，不依赖 project.godot 的 Input Map 序列化）
# --------------------------------------------------------------------------

func _register_move_actions() -> void:
	_add_key("move_forward", KEY_W)
	_add_key("move_back", KEY_S)
	_add_key("move_left", KEY_A)
	_add_key("move_right", KEY_D)
	_add_key("jump", KEY_SPACE)
	_add_button("jump", JOY_BUTTON_A)

	_add_axis("move_forward", JOY_AXIS_LEFT_Y, -1.0)
	_add_axis("move_back", JOY_AXIS_LEFT_Y, 1.0)
	_add_axis("move_left", JOY_AXIS_LEFT_X, -1.0)
	_add_axis("move_right", JOY_AXIS_LEFT_X, 1.0)


func _add_key(action: String, keycode: int) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for event in InputMap.action_get_events(action):
		if event is InputEventKey and event.physical_keycode == keycode:
			return
	var key := InputEventKey.new()
	key.physical_keycode = keycode
	InputMap.action_add_event(action, key)


func _add_axis(action: String, axis: int, value: float) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for event in InputMap.action_get_events(action):
		if event is InputEventJoypadMotion and event.axis == axis \
				and is_equal_approx(event.axis_value, value):
			return
	var motion := InputEventJoypadMotion.new()
	motion.axis = axis
	motion.axis_value = value
	InputMap.action_add_event(action, motion)


func _add_button(action: String, button_index: int) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for event in InputMap.action_get_events(action):
		if event is InputEventJoypadButton and event.button_index == button_index:
			return
	var button := InputEventJoypadButton.new()
	button.button_index = button_index
	InputMap.action_add_event(action, button)
