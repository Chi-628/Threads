class_name Npc3D
extends CharacterBody3D
## 可交互的 3D NPC：
##   - 玩家走进 InteractArea 时发出 proximity_changed(true)
##   - 转身面向玩家
##   - 脚下的金色光环缓慢呼吸
## 名字用 Label3D 显示，中文字体来自 SystemFont。

signal proximity_changed(in_range: bool)

@export var display_name := "化"
## 换成自己的模型时关掉它，然后在 NPC 下放 .glb。
@export var build_procedural_model := true
## 会合后跟随玩家
@export var follow_speed := 3.8
## 近到这个距离就停下
@export var follow_keep_distance := 3.0
## 超过这个距离开始小跑追
@export var follow_run_distance := 5.5
## 在水里浮起来时，脚底比水面低多少
@export var water_float_offset := -0.35
@export var gravity := 25.0
@export var buoyancy := 3.4

var _player: Node3D
var _model: Node3D
var _ring: MeshInstance3D
var _time := 0.0
var _anim: AnimationPlayer
var _anim_name := ""
var _world: GameWorld
var _follow_target: Node3D
var _following := false
var _water_level := -10000.0
var _in_water := false
var _avoid_side := 0.0
var _stuck_t := 0.0
var _last_dist := 999.0
var _scene_model: Node3D
var _scene_model_base_y := 0.93


func _ready() -> void:
	if build_procedural_model:
		_build_model()
	_setup_name()
	_anim = find_child("AnimationPlayer", true, false) as AnimationPlayer
	_world = get_tree().get_first_node_in_group("game_world") as GameWorld
	_scene_model = get_node_or_null("Model") as Node3D
	if _scene_model != null:
		_scene_model_base_y = _scene_model.position.y
	floor_snap_length = 0.5
	floor_max_angle = deg_to_rad(62.0)
	_play_idle()
	$InteractArea.body_entered.connect(_on_body_entered)
	$InteractArea.body_exited.connect(_on_body_exited)


## 换成 glb 模型后，让它站着播 idle（模型没有动画就什么都不做）
func _play_idle() -> void:
	_play_anim("idle")


func _play_anim(anim_name: String, blend := 0.2) -> void:
	if _anim == null or not _anim.has_animation(anim_name) or _anim_name == anim_name:
		return
	_anim_name = anim_name
	_anim.play(anim_name, blend)


## 会合后开始跟随某个目标（一般是玩家）
func start_following(target: Node3D) -> void:
	_follow_target = target
	_following = true


func _process(delta: float) -> void:
	_time += delta

	if _model:
		_model.position.y = sin(_time * 1.6) * 0.012
	if _ring:
		var pulse := 1.0 + sin(_time * 2.0) * 0.025
		_ring.scale = Vector3(pulse, 1.0, pulse)

	if _player and not _following:
		var to_player := _player.global_position - global_position
		to_player.y = 0.0
		if to_player.length_squared() > 0.04:
			var target_yaw := atan2(to_player.x, to_player.z)
			rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-6.0 * delta))


func _physics_process(delta: float) -> void:
	_update_water()

	# 水平：跟随玩家
	var move_speed := 0.0
	if _following and _follow_target != null:
		var to := _follow_target.global_position - global_position
		to.y = 0.0
		var dist := to.length()
		if dist > follow_keep_distance:
			# 距离一直没缩短 = 被卡住了
			if _following and dist > _last_dist - 0.015:
				_stuck_t += delta
			else:
				_stuck_t = 0.0
			_last_dist = dist
			var dir := to / dist
			# 前面有树/石头/建筑就绕一下，不要硬顶着卡死
			var steer := _steer_around(dir, delta)
			move_speed = follow_speed * (1.6 if dist > follow_run_distance else 1.0)
			velocity.x = steer.x * move_speed
			velocity.z = steer.z * move_speed
			rotation.y = atan2(steer.x, steer.z)
		else:
			velocity.x = 0.0
			velocity.z = 0.0
	else:
		velocity.x = move_toward(velocity.x, 0.0, 25.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 25.0 * delta)

	# 竖直：水里浮到水面，岸上受重力（这样撞树、上下坡都由物理处理）
	if _in_water:
		var want := clampf((_water_level + water_float_offset - global_position.y) * buoyancy, -3.0, 3.0)
		velocity.y = lerpf(velocity.y, want, 1.0 - exp(-7.0 * delta))
		velocity.y *= 1.0 - minf(2.5 * delta, 0.6)
	else:
		velocity.y -= gravity * delta

	move_and_slide()
	# 视觉地形比碰撞面高的时候，把模型抬起来，别陷进草里
	if _scene_model != null and _world != null:
		_scene_model.position.y = _scene_model_base_y + _world.visual_delta(global_position.x, global_position.z)
	_update_anim(move_speed)


func _update_water() -> void:
	if _world == null:
		_in_water = false
		return
	_water_level = _world.get_water_level(global_position.x, global_position.z)
	_in_water = global_position.y < _water_level + 0.10


## 走路/跑步动作和玩家一致：按速度选动作、按速度调播放倍率；在水里播"躺/漂"的 fall
func _update_anim(speed: float) -> void:
	if _anim == null:
		return
	if _in_water:
		_play_anim("fall")
		_anim.speed_scale = 0.45
		return
	if speed < 0.15:
		_play_anim("idle")
		_anim.speed_scale = 1.0
	elif speed > follow_speed * 1.2 and _anim.has_animation("run"):
		_play_anim("run")
		_anim.speed_scale = clampf(speed / 5.0, 0.85, 1.4)
	else:
		_play_anim("walk")
		_anim.speed_scale = clampf(speed / 3.6, 0.8, 1.5)


func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return
	_player = body
	proximity_changed.emit(true)


func _on_body_exited(body: Node3D) -> void:
	if body != _player:
		return
	_player = null
	proximity_changed.emit(false)


# --------------------------------------------------------------------------
# 模型与名字
# --------------------------------------------------------------------------

func _build_model() -> void:
	_model = Node3D.new()
	_model.name = "Model"
	add_child(_model)

	var dress := _material(Color(0.90, 0.87, 0.78), 0.85)
	var dress_shadow := _material(Color(0.75, 0.72, 0.64), 0.9)
	var gold := _emissive_material(Color(0.85, 0.68, 0.30), Color(1.0, 0.78, 0.32), 1.4)
	var skin := _material(Color(0.90, 0.73, 0.58), 0.8)
	var blonde := _material(Color(0.78, 0.62, 0.28), 0.75)
	var gem := _emissive_material(Color(0.75, 0.20, 0.28), Color(1.0, 0.25, 0.40), 2.0)

	# 长裙与金色裙边
	_add_mesh(_model, _cylinder(0.19, 0.48, 1.12, 20), Vector3(0, 0.56, 0), dress)
	_add_mesh(_model, _cylinder(0.48, 0.50, 0.05, 20), Vector3(0, 0.025, 0), gold)
	_add_mesh(_model, _cylinder(0.21, 0.22, 0.08, 16), Vector3(0, 1.14, 0), gold)

	# 上身、肩、手臂
	_add_mesh(_model, _capsule(0.20, 0.62), Vector3(0, 1.30, 0), dress)
	_add_mesh(_model, _sphere(0.11), Vector3(-0.23, 1.46, 0), dress_shadow)
	_add_mesh(_model, _sphere(0.11), Vector3(0.23, 1.46, 0), dress_shadow)
	_add_mesh(_model, _capsule(0.075, 0.52), Vector3(-0.31, 1.21, 0), dress, Vector3(0, 0, 10))
	_add_mesh(_model, _capsule(0.075, 0.52), Vector3(0.31, 1.21, 0), dress, Vector3(0, 0, -10))
	_add_mesh(_model, _sphere(0.075), Vector3(-0.34, 0.94, 0), skin)
	_add_mesh(_model, _sphere(0.075), Vector3(0.34, 0.94, 0), skin)

	# 头、长发、王冠
	_add_mesh(_model, _sphere(0.22), Vector3(0, 1.70, 0), skin)
	var hair_instance := _add_mesh(_model, _sphere(0.235), Vector3(0, 1.74, -0.05), blonde)
	hair_instance.scale = Vector3(1.02, 0.9, 0.82)
	_add_mesh(_model, _cylinder(0.15, 0.19, 0.78, 16), Vector3(0, 1.28, -0.17), blonde)
	_add_mesh(_model, _torus(0.095, 0.15), Vector3(0, 1.94, 0), gold)
	_add_mesh(_model, _sphere(0.035), Vector3(0, 1.94, 0.14), gem)

	# 面向 +Z 的眼睛（NPC 默认朝向玩家）
	_add_mesh(_model, _sphere(0.032), Vector3(-0.072, 1.71, 0.205), _material(Color(0.10, 0.09, 0.08), 0.5))
	_add_mesh(_model, _sphere(0.032), Vector3(0.072, 1.71, 0.205), _material(Color(0.10, 0.09, 0.08), 0.5))

	# 脚下光环
	_ring = MeshInstance3D.new()
	_ring.mesh = _torus(0.78, 0.86)
	_ring.position.y = 0.015
	_ring.material_override = _emissive_material(
		Color(0.95, 0.78, 0.38, 0.55), Color(1.0, 0.76, 0.30), 2.0, true
	)
	add_child(_ring)


func _setup_name() -> void:
	var font := SystemFont.new()
	font.font_names = PackedStringArray([
		"Microsoft YaHei UI", "Microsoft YaHei",
		"Noto Sans CJK SC", "Source Han Sans SC", "PingFang SC",
		"WenQuanYi Micro Hei", "sans-serif",
	])
	font.allow_system_fallback = true

	var label: Label3D = $NameLabel
	label.text = display_name
	label.font = font
	label.font_size = 64
	label.pixel_size = 0.0045
	label.outline_size = 14
	label.outline_modulate = Color(0.06, 0.05, 0.04, 0.9)
	label.modulate = Color(0.98, 0.92, 0.78)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true


# --------------------------------------------------------------------------
# 小工具
# --------------------------------------------------------------------------

func _material(color: Color, roughness := 0.85) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material


func _emissive_material(color: Color, emission: Color, energy: float, transparent := false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = emission
	material.emission_energy_multiplier = energy
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if transparent:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material


func _add_mesh(parent: Node3D, mesh: Mesh, position: Vector3, material: Material, rotation_degrees := Vector3.ZERO) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = position
	instance.rotation_degrees = rotation_degrees
	instance.material_override = material
	parent.add_child(instance)
	return instance


func _capsule(radius: float, height: float) -> CapsuleMesh:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 16
	mesh.rings = 6
	return mesh


func _sphere(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 16
	mesh.rings = 8
	return mesh


func _cylinder(top_radius: float, bottom_radius: float, height: float, segments := 16) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_radius
	mesh.bottom_radius = bottom_radius
	mesh.height = height
	mesh.radial_segments = segments
	return mesh


func _torus(inner_radius: float, outer_radius: float) -> TorusMesh:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner_radius
	mesh.outer_radius = outer_radius
	mesh.rings = 24
	mesh.ring_segments = 8
	return mesh


## 绕障：朝目标方向做扇形射线检测，返回第一个没被挡住的方向
func _steer_around(dir: Vector3, delta: float) -> Vector3:
	var space := get_world_3d().direct_space_state
	if space == null:
		return dir
	var origin := global_position + Vector3(0.0, 1.0, 0.0)
	var exclude: Array[RID] = [get_rid()]

	# 正前方通就直接走
	if _ray_clear(space, origin, dir, 2.2, exclude):
		_avoid_side = 0.0
		return dir

	# 卡太久：贴着障碍横着挪一段，先把身子挪开
	if _stuck_t > 2.5:
		var side := _avoid_side if _avoid_side != 0.0 else 1.0
		_stuck_t = 0.0
		_avoid_side = side
		return dir.rotated(Vector3.UP, deg_to_rad(90.0) * side)

	# 记住上次绕行的方向，避免左右摇摆
	var sides: Array = [_avoid_side] if _avoid_side != 0.0 else [1.0, -1.0]
	for side in sides:
		for deg in [45.0, 70.0, 90.0, 115.0]:
			var cand := dir.rotated(Vector3.UP, deg_to_rad(deg) * side)
			if _ray_clear(space, origin, cand, 2.2, exclude):
				_avoid_side = side
				return cand
	return -dir


func _ray_clear(space: PhysicsDirectSpaceState3D, origin: Vector3, d: Vector3, length: float, exclude: Array[RID]) -> bool:
	var q := PhysicsRayQueryParameters3D.create(origin, origin + d * length, 1, exclude)
	q.collide_with_areas = false
	return space.intersect_ray(q).is_empty()
