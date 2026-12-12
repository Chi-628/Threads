@tool
class_name GameWorld
extends Node3D
## 加载交付的 jinghu_godot.glb + terrain_height.json。
##
## 模型里有 2 万多个独立的 MeshInstance3D（草、花、树、石头都是单独节点）。
## 直接实例化会有 2 万多次 draw call，所以这里按 Mesh 合并成 MultiMesh：
## 59 个 Mesh → 59 个 MultiMeshInstance3D，视觉不变，draw call 大幅下降。
##
## terrain_height.json 用来生成 HeightMapShape3D 碰撞，并提供 get_height() 给
## 出生点 / NPC / 路线使用。

const WORLD_PATH := "res://assets/world/jinghu.glb"
const HEIGHT_PATH := "res://assets/world/terrain_height.json"
const RIVER_CARVE := "res://demo3d/river_carve.gd"

const BOUNDARY := 158.0
## 悬空草地的"填实点"：这些位置视觉地面比碰撞面高，用一块隐形实体把下面填满
## 悬空的草地贴图下面要填实：pos = 中心（XZ），top = 顶面高度（贴图那一层），size = 边长
## 悬空地块下面填实：pos = 中心（XZ），top = 顶面高度（当成地面），size = 边长
## 需要填平的凹陷（矩形）：min/max 是 XZ 上的两个角，blend 是边缘过渡宽度
## 额外铺草地的补丁（不改地形，只是在指定高度贴一层草地盖住白面）
## 不显示的网格（名字里包含这些就跳过）：湖面上那块浮空草地就是 平面_004
const HIDDEN_MESH_NAMES := ["平面_004", "plane_004"]

const GRASS_COVERS := [
	# 白色面其实是模型里那块 MI_jinghu_平面_004，它比地面高约 2.9 米（射线命中 y=-0.22）
	{"pos": Vector2(-36.9, -59.9), "size": 80.0, "height": -0.05},
	{"pos": Vector2(-20.0, -55.0), "size": 80.0, "height": -0.05},
	{"pos": Vector2(-50.0, -65.0), "size": 80.0, "height": -0.05},
]

const TERRAIN_FILLS := [
	{"min": Vector2(-60.0, -114.0), "max": Vector2(4.0, -40.0), "blend": 12.0},
]

var _fill_target := NAN

const GROUND_PLUGS := [
	{"pos": Vector2(51.9, -147.0), "top": -4.85, "size": 20.0},
]
const BOUNDARY_HEIGHT := 260.0
const ENABLE_MEADOW_GRASS := false

var _heights: PackedFloat32Array
var _height_meta: Dictionary
var _grid_n := 0
var _grid_min := -160.0
var _grid_step := 1.675392670157068

var _visual_root: Node3D
var _instance_count := 0
var _batch_count := 0
var _carve = null
var _prop_body: RID = RID()
var _prop_shapes: Dictionary = {}
var _terrain_material: ShaderMaterial
var _lake_material: ShaderMaterial
var _pine_material: ShaderMaterial
var _stone_material: ShaderMaterial

const BARK := Color(0.20, 0.13, 0.07)
const LEAF := Color(0.18, 0.36, 0.14)
const LEAF_DARK := Color(0.08, 0.22, 0.10)
const LEAF_BIRCH := Color(0.34, 0.46, 0.19)
const LEAF_PINE := Color(0.08, 0.24, 0.12)
const LEAF_PINK := Color(0.92, 0.60, 0.70)
const FLOWER_YELLOW := Color(0.95, 0.80, 0.36)
const FLOWER_WHITE := Color(0.95, 0.93, 0.85)
const FLOWER_PURPLE := Color(0.64, 0.46, 0.76)
const FLOWER_CORAL := Color(0.87, 0.40, 0.35)
const ROCK := Color(0.42, 0.40, 0.35)


func _ready() -> void:
	add_to_group("game_world")
	var t0 := Time.get_ticks_msec()
	_load_heightmap()
	print("GameWorld: heightmap ", Time.get_ticks_msec() - t0, "ms")
	_apply_river_carve()
	print("GameWorld: river carve ", Time.get_ticks_msec() - t0, "ms")
	_apply_terrain_fills()
	_build_environment()
	_build_terrain_collision()
	print("GameWorld: collision ", Time.get_ticks_msec() - t0, "ms")
	_build_boundary()
	_build_ground_plugs()
	_build_landmark_collision()
	_build_world_visuals()
	print("GameWorld: visuals ", Time.get_ticks_msec() - t0, "ms")
	# 视觉网格建好之后再按它重建地形碰撞（碰撞面 = 看得见的草地）
	_refresh_terrain_collision()


# --------------------------------------------------------------------------
# --------------------------------------------------------------------------
# 对外：水面高度（湖 + 河），给玩家浮力用
# --------------------------------------------------------------------------

const LAKE_LEVEL := -3.7656
## 视觉地形高度网格：碰撞用的是 192 格高度图，跟视觉网格有偏差，
## 角色站上去会陷进草里，所以再烘一张跟视觉网格一致的高度表给角色用
const VIS_N := 384
var _visual_h: PackedFloat32Array = PackedFloat32Array()
var _terrain_body: StaticBody3D
const WATER_MASK_N := 320
const WATER_MASK_MIN := -160.0

var _water_mask: PackedByteArray = PackedByteArray()
var _river_surfaces: Array = []


# 返回该点的水面高度；不是水面就返回 -10000
func get_water_level(world_x: float, world_z: float) -> float:
	for s in _river_surfaces:
		var lv: float = _river_level_at(s, world_x, world_z)
		if lv > -9999.0:
			return lv
	if _is_lake(world_x, world_z):
		return LAKE_LEVEL
	return -10000.0


func _is_lake(world_x: float, world_z: float) -> bool:
	if _water_mask.is_empty():
		return false
	var step := (WATER_MASK_MIN * -2.0) / float(WATER_MASK_N)
	var i := int((world_x - WATER_MASK_MIN) / step)
	var j := int((world_z - WATER_MASK_MIN) / step)
	if i < 0 or i >= WATER_MASK_N or j < 0 or j >= WATER_MASK_N:
		return false
	return _water_mask[j * WATER_MASK_N + i] == 1


func _river_level_at(s: Dictionary, world_x: float, world_z: float) -> float:
	if _carve == null:
		return -10000.0
	var pts: Array = s["pts"]
	var hit: Array = _carve.nearest_on_polyline(world_x, world_z, pts)
	if float(hit[0]) > float(s["radius"]) * 0.95:
		return -10000.0
	var levels: PackedFloat32Array = s["levels"]
	if levels.is_empty():
		return -10000.0
	var i := clampi(int(hit[1]), 0, levels.size() - 1)
	var i2 := mini(i + 1, levels.size() - 1)
	return lerpf(levels[i], levels[i2], float(hit[2]))


# 用 GLB 的湖面顶点铺一张 1 米精度的是否有水掩码
func _build_water_mask(groups: Dictionary) -> void:
	var step := (WATER_MASK_MIN * -2.0) / float(WATER_MASK_N)
	_water_mask.resize(WATER_MASK_N * WATER_MASK_N)
	_water_mask.fill(0)
	var marked := 0
	for key in groups:
		var group: Dictionary = groups[key]
		var nm := String(group.get("name", "")).to_lower()
		if not nm.contains("water"):
			continue
		var mesh: Mesh = group["mesh"]
		for s in mesh.get_surface_count():
			var arrs: Array = mesh.surface_get_arrays(s)
			if arrs.size() == 0 or arrs[Mesh.ARRAY_VERTEX] == null:
				continue
			var transforms: Array = group.get("transforms", [])
			var xf: Transform3D = transforms[0] if not transforms.is_empty() else Transform3D.IDENTITY
			for v in (arrs[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				var wp: Vector3 = xf * v
				if wp.y > 0.2:
					continue
				var i := int((wp.x - WATER_MASK_MIN) / step)
				var j := int((wp.z - WATER_MASK_MIN) / step)
				if i < 0 or i >= WATER_MASK_N or j < 0 or j >= WATER_MASK_N:
					continue
				_water_mask[j * WATER_MASK_N + i] = 1
				marked += 1
	# 膨胀一圈，补掉顶点稀疏处的空洞
	var src := _water_mask.duplicate()
	for j in range(1, WATER_MASK_N - 1):
		for i in range(1, WATER_MASK_N - 1):
			if src[j * WATER_MASK_N + i] == 1:
				continue
			if (src[(j - 1) * WATER_MASK_N + i] == 1 or src[(j + 1) * WATER_MASK_N + i] == 1
					or src[j * WATER_MASK_N + i - 1] == 1 or src[j * WATER_MASK_N + i + 1] == 1):
				_water_mask[j * WATER_MASK_N + i] = 1
	print("GameWorld: 湖面水掩码 %d 个格点" % marked)


func get_visual_height(world_x: float, world_z: float) -> float:
	if _visual_h.is_empty():
		return get_height(world_x, world_z)
	var step := 320.0 / float(VIS_N - 1)
	var i := clampi(int(round((world_x + 160.0) / step)), 0, VIS_N - 1)
	var j := clampi(int(round((world_z + 160.0) / step)), 0, VIS_N - 1)
	return _visual_h[j * VIS_N + i]


## 视觉网格比碰撞面高多少（角色模型要抬这么高才不陷进草里）
func visual_delta(world_x: float, world_z: float) -> float:
	return clampf(get_visual_height(world_x, world_z) - get_height(world_x, world_z), 0.0, 2.0)


# 对外：地形高度
# --------------------------------------------------------------------------

func get_height(world_x: float, world_z: float) -> float:
	if _heights.is_empty():
		return 0.0
	var col := int(round((world_x - _grid_min) / _grid_step))
	var row := int(round((world_z - _grid_min) / _grid_step))
	col = clampi(col, 0, _grid_n - 1)
	row = clampi(row, 0, _grid_n - 1)
	return _heights[row * _grid_n + col]


func get_spawn_height(world_x: float, world_z: float) -> float:
	return get_height(world_x, world_z) + 0.15


# --------------------------------------------------------------------------
# 高度图
# --------------------------------------------------------------------------

func _load_heightmap() -> void:
	var text := FileAccess.get_file_as_string(HEIGHT_PATH)
	if text.is_empty():
		push_error("GameWorld: 读不到 %s" % HEIGHT_PATH)
		return

	var parsed: Variant = JSON.parse_string(text)
	if parsed == null or not parsed is Dictionary:
		push_error("GameWorld: terrain_height.json 解析失败")
		return

	_height_meta = parsed.get("meta", {})
	_grid_n = int(_height_meta.get("N", 0))
	_grid_min = float(_height_meta.get("min", -160.0))
	_grid_step = float(_height_meta.get("step", 1.675392670157068))
	var raw: Array = parsed.get("heights", [])
	_heights = PackedFloat32Array(raw)

	if _heights.size() != _grid_n * _grid_n:
		push_error("GameWorld: 高度图尺寸不匹配")
		_heights = PackedFloat32Array()


# --------------------------------------------------------------------------
# 河道：把高度图往下压（碰撞、get_height、地形网格都跟着改）
# --------------------------------------------------------------------------

func _apply_river_carve() -> void:
	_carve = load(RIVER_CARVE)
	if _carve == null:
		push_warning("GameWorld: 找不到 %s，河道跳过" % RIVER_CARVE)
		return
	_carve.reload()
	if _carve.rivers.is_empty() or _heights.is_empty():
		return
	# 缓存每条河的水面曲线，给浮力查询用
	_river_surfaces.clear()
	for r in _carve.rivers:
		var rp: Array = r.get("points", [])
		if rp.size() < 2:
			continue
		_river_surfaces.append({
			"pts": rp,
			"levels": _carve.river_levels(r, rp),
			"radius": float(r.get("radius", 5.0)),
		})
	var changed := 0
	for row in _grid_n:
		for col in _grid_n:
			var x := _grid_min + col * _grid_step
			var z := _grid_min + row * _grid_step
			var d: float = _carve.carve_delta(x, z, _carve.rivers)
			if d != 0.0:
				_heights[row * _grid_n + col] = _heights[row * _grid_n + col] + d
				changed += 1
	print("GameWorld: 河道压低 %d 个高度点" % changed)


func _carve_delta(x: float, z: float) -> float:
	if _carve == null or _carve.rivers.is_empty():
		return 0.0
	return _carve.carve_delta(x, z, _carve.rivers)


func _build_terrain_collision() -> void:
	if _heights.is_empty():
		return

	var faces := PackedVector3Array()
	faces.resize((_grid_n - 1) * (_grid_n - 1) * 6)
	var index := 0
	for row in _grid_n - 1:
		var z0 := _grid_min + row * _grid_step
		var z1 := z0 + _grid_step
		for col in _grid_n - 1:
			var x0 := _grid_min + col * _grid_step
			var x1 := x0 + _grid_step
			var h00 := _heights[row * _grid_n + col]
			var h10 := _heights[row * _grid_n + col + 1]
			var h01 := _heights[(row + 1) * _grid_n + col]
			var h11 := _heights[(row + 1) * _grid_n + col + 1]

			var p00 := Vector3(x0, h00, z0)
			var p10 := Vector3(x1, h10, z0)
			var p01 := Vector3(x0, h01, z1)
			var p11 := Vector3(x1, h11, z1)

			faces[index] = p00
			faces[index + 1] = p01
			faces[index + 2] = p11
			faces[index + 3] = p00
			faces[index + 4] = p11
			faces[index + 5] = p10
			index += 6

	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	# 三角形绕序是给渲染用的，物理需要双面，避免玩家从上面踩空。
	shape.backface_collision = true

	var collision := CollisionShape3D.new()
	collision.name = "TerrainShape"
	collision.shape = shape

	var body := StaticBody3D.new()
	body.name = "TerrainCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_child(collision)
	add_child(body)
	_terrain_body = body


## 用视觉高度表重采样 192 网格，重建地形碰撞。
## 这样碰撞面 = 看得见的草地，角色陷地 / 镜头穿地这一整类问题会一起消失。
func _refresh_terrain_collision() -> void:
	if _visual_h.is_empty() or _terrain_body == null:
		return
	for row in _grid_n:
		var z := _grid_min + row * _grid_step
		for col in _grid_n:
			var x := _grid_min + col * _grid_step
			_heights[row * _grid_n + col] = get_visual_height(x, z)
	_terrain_body.queue_free()
	_terrain_body = null
	_build_terrain_collision()
	print("GameWorld: 地形碰撞已按视觉网格重建")


## 凹陷要抬到的目标高度（取矩形外面一圈的平均值）
func _compute_fill_target() -> float:
	if not is_nan(_fill_target):
		return _fill_target
	var f: Dictionary = TERRAIN_FILLS[0]
	var mn: Vector2 = f["min"]
	var mx: Vector2 = f["max"]
	var sum := 0.0
	var cnt := 0
	var ring := 6.0
	for i in 40:
		var t := float(i) / 40.0
		# 沿矩形四条边外侧一圈采样
		var pts := [
			Vector2(lerpf(mn.x, mx.x, t), mn.y - ring),
			Vector2(lerpf(mn.x, mx.x, t), mx.y + ring),
			Vector2(mn.x - ring, lerpf(mn.y, mx.y, t)),
			Vector2(mx.x + ring, lerpf(mn.y, mx.y, t)),
		]
		for p in pts:
			sum += get_height(p.x, p.y)
			cnt += 1
	_fill_target = sum / maxf(cnt, 1.0)
	print("GameWorld: 凹陷目标高度 %.2f" % _fill_target)
	return _fill_target


## 某个点应该被抬高多少（0 = 不改，1 = 完全抬到目标高度）
func _fill_weight(x: float, z: float) -> float:
	var best := 0.0
	for f in TERRAIN_FILLS:
		var mn: Vector2 = f["min"]
		var mx: Vector2 = f["max"]
		var blend: float = f["blend"]
		var dx := maxf(maxf(mn.x - x, x - mx.x), 0.0)
		var dz := maxf(maxf(mn.y - z, z - mx.y), 0.0)
		var d := sqrt(dx * dx + dz * dz)
		if d <= 0.0:
			best = maxf(best, 1.0)
		elif d < blend:
			best = maxf(best, 1.0 - d / blend)
	return best


func _build_ground_plugs() -> void:
	for c in GROUND_PLUGS:
		var p: Vector2 = c["pos"]
		var top_y: float = c["top"]
		var size: float = c["size"]
		var depth := 24.0
		var body := StaticBody3D.new()
		body.name = "GroundPlug"
		body.collision_layer = 1
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(size, depth, size)
		cs.shape = box
		body.add_child(cs)
		add_child(body)
		body.global_position = Vector3(p.x, top_y - depth * 0.5, p.y)
	print("GameWorld: 悬空草地填实 %d 处" % GROUND_PLUGS.size())


func _build_boundary() -> void:
	var proto := BoxShape3D.new()
	proto.size = Vector3(BOUNDARY * 2.0, BOUNDARY_HEIGHT, 1.0)
	var side := BoxShape3D.new()
	side.size = Vector3(1.0, BOUNDARY_HEIGHT, BOUNDARY * 2.0)

	var walls := [
		[Vector3(0, BOUNDARY_HEIGHT * 0.5, -BOUNDARY), proto],
		[Vector3(0, BOUNDARY_HEIGHT * 0.5, BOUNDARY), proto],
		[Vector3(-BOUNDARY, BOUNDARY_HEIGHT * 0.5, 0), side],
		[Vector3(BOUNDARY, BOUNDARY_HEIGHT * 0.5, 0), side],
	]
	for wall in walls:
		var body := StaticBody3D.new()
		body.name = "Boundary"
		body.collision_layer = 1
		body.collision_mask = 0
		var collision := CollisionShape3D.new()
		collision.shape = wall[1]
		body.position = wall[0]
		body.add_child(collision)
		add_child(body)


func _build_landmark_collision() -> void:
	# 高塔是目的地，做一个简单的圆柱阻挡，避免玩家走进塔身。
	var tower_height := 30.0
	var body := StaticBody3D.new()
	body.name = "TowerCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	var collision := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 4.3
	shape.height = tower_height
	collision.shape = shape
	collision.position = Vector3(95, get_height(95, 62) + tower_height * 0.5, 62)
	body.add_child(collision)
	add_child(body)


# --------------------------------------------------------------------------
# 视觉：GLB → MultiMesh
# --------------------------------------------------------------------------

## 把小花/草/芦苇实例的 Y 贴到当前地形表面（地形被抬平之后，它们会浮空）
## 有效地面高度：地形 + 草地补丁（补丁比地形高时以补丁为准）
func _ground_with_covers(x: float, z: float) -> float:
	var g := get_visual_height(x, z)
	for c in GRASS_COVERS:
		var cp: Vector2 = c["pos"]
		var cs: float = c["size"]
		var ch: float = c["height"]
		if absf(x - cp.x) < cs * 0.5 and absf(z - cp.y) < cs * 0.5 and ch > g:
			g = ch
	return g


func _snap_vegetation(groups: Dictionary) -> void:
	var moved := 0
	for key in groups:
		var group: Dictionary = groups[key]
		var nm := String(group.get("name", "")).to_lower()
		if not (nm.contains("grass") or nm.contains("fern") or nm.contains("flower")
			or nm.contains("plant") or nm.contains("reed") or nm.contains("bush")
			or nm.contains("shrub") or nm.contains("bramble")):
			continue
		var list: Array = group.get("transforms", [])
		for i in list.size():
			var t: Transform3D = list[i]
			var gh := _ground_with_covers(t.origin.x, t.origin.z)
			if absf(t.origin.y - gh) < 0.03:
				continue
			t.origin.y = gh + 0.02
			list[i] = t
			moved += 1
		group["transforms"] = list
	print("GameWorld: 植被贴地 %d 个实例" % moved)


func _build_world_visuals() -> void:
	var packed: PackedScene = load(WORLD_PATH)
	if packed == null:
		push_error("GameWorld: 无法加载 %s" % WORLD_PATH)
		return

	_terrain_material = ShaderMaterial.new()
	_terrain_material.shader = load("res://demo3d/terrain_spring.gdshader")
	_pine_material = ShaderMaterial.new()
	_pine_material.shader = load("res://demo3d/pine_spring.gdshader")
	_stone_material = ShaderMaterial.new()
	_stone_material.shader = load("res://demo3d/stone_medieval.gdshader")
	_setup_lake_material()

	var source := packed.instantiate()
	var groups: Dictionary = {}
	var singles: Array = []
	_collect(source, Transform3D.IDENTITY, groups, singles)
	_carve_terrain_meshes(groups)
	_trim_water_meshes(groups)
	_filter_river_vegetation(groups)
	_snap_vegetation(groups)
	_build_water_mask(groups)

	_visual_root = Node3D.new()
	_visual_root.name = "VisualWorld"
	add_child(_visual_root)

	for key in groups:
		var group: Dictionary = groups[key]
		var mesh: Mesh = group["mesh"]
		var mesh_name := String(group.get("name", "mesh"))
		var hidden := false
		for h in HIDDEN_MESH_NAMES:
			if mesh_name.contains(h):
				hidden = true
				break
		if hidden:
			print("GameWorld: 隐藏浮空网格 ", mesh_name)
			continue
		var spring_mesh := _spring_mesh(mesh, mesh_name)
		var transforms: Array = group["transforms"]
		if transforms.is_empty():
			continue
		if transforms.size() == 1:
			group["mesh"] = spring_mesh
			singles.append(group)
			continue

		var multi_mesh := MultiMesh.new()
		multi_mesh.transform_format = MultiMesh.TRANSFORM_3D
		multi_mesh.mesh = spring_mesh
		multi_mesh.instance_count = transforms.size()
		for i in transforms.size():
			multi_mesh.set_instance_transform(i, transforms[i])

		var instance := MultiMeshInstance3D.new()
		instance.name = "MM_" + mesh_name
		instance.multimesh = multi_mesh
		instance.cast_shadow = _shadow_mode(mesh_name)
		instance.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		if mesh_name.to_lower().contains("pine"):
			instance.material_override = _pine_material
		_visual_root.add_child(instance)
		_batch_count += 1
		_instance_count += transforms.size()

	for group in singles:
		var mesh: Mesh = group["mesh"]
		var instance := MeshInstance3D.new()
		instance.name = "MI_" + String(group.get("name", "mesh"))
		instance.mesh = mesh
		instance.transform = group["transforms"][0]
		instance.cast_shadow = _shadow_mode(instance.name)
		instance.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		if instance.name.to_lower().contains("pine"):
			instance.material_override = _pine_material
		_visual_root.add_child(instance)
		_batch_count += 1
		_instance_count += 1

	_build_prop_colliders(groups)
	source.free()
	if ENABLE_MEADOW_GRASS:
		_build_meadow_grass()
	_build_spring_petals()
	print("GameWorld: %d meshes / %d source instances -> %d draw batches" % [
		groups.size(), _instance_count, _batch_count
	])


# --------------------------------------------------------------------------
# 树 / 建筑物的碰撞：一个静态 body，实例逐个挂形状
#   树   → 树干圆柱（取 mesh 第 0 层 = 树皮/树干的包围盒，所以不会拿树冠去挡人）
#   建筑 → 整体包围盒
#   石头 → 包围盒（略缩小）
#   草/蕨/花/灌木 不加，能穿过去
# 用 PhysicsServer3D 直接挂，避免上万个子节点拖慢编辑器
# --------------------------------------------------------------------------

const PROP_SKIP := ["terrain", "water", "flower", "grass", "fern", "plant", "reed", "bush", "pebble"]

func _collider_kind(nm: String) -> String:
	for s in PROP_SKIP:
		if nm.contains(s):
			return ""
	if nm.contains("tree") or nm.contains("pine") or nm.contains("oak") or nm.contains("birch"):
		return "tree"
	if nm.contains("rock") or nm.contains("boulder") or nm.contains("cliff"):
		return "rock"
	if (nm.contains("ruin") or nm.contains("tower") or nm.contains("wall")
			or nm.contains("arch") or nm.contains("pillar") or nm.contains("cube")
			or nm.contains("plane") or nm.contains("平面") or nm.contains("stone")):
		return "building"
	return ""


func _surface_aabb(mesh: Mesh, surface: int) -> AABB:
	if surface >= mesh.get_surface_count():
		return mesh.get_aabb()
	var arrs: Array = mesh.surface_get_arrays(surface)
	if arrs.size() == 0 or arrs[Mesh.ARRAY_VERTEX] == null:
		return mesh.get_aabb()
	var verts: PackedVector3Array = arrs[Mesh.ARRAY_VERTEX]
	if verts.is_empty():
		return mesh.get_aabb()
	var mn := Vector3(INF, INF, INF)
	var mx := Vector3(-INF, -INF, -INF)
	for v in verts:
		mn = mn.min(v)
		mx = mx.max(v)
	return AABB(mn, mx - mn)


# 返回 [形状, 形状在 mesh 本地空间里的偏移]
func _make_prop_shape(mesh: Mesh, nm: String, kind: String, scale: Vector3) -> Array:
	var sc := Vector3(absf(scale.x), absf(scale.y), absf(scale.z))
	sc = Vector3(maxf(sc.x, 0.05), maxf(sc.y, 0.05), maxf(sc.z, 0.05))
	if kind == "tree":
		var trunk := _surface_aabb(mesh, 0)
		var size := trunk.size * sc
		var radius: float = clampf(minf(size.x, size.z) * 0.30, 0.22, 1.1)
		var height: float = clampf(size.y, 1.5, 30.0)
		var col := CylinderShape3D.new()
		col.radius = radius
		col.height = height
		var c := trunk.get_center()
		var off := Transform3D(Basis(), Vector3(c.x, trunk.position.y + height * 0.5 / sc.y, c.z))
		return [col, off]
	var aabb := mesh.get_aabb()
	var size2 := aabb.size * sc
	var box := BoxShape3D.new()
	var shrink := 0.92 if kind == "rock" else 0.98
	box.size = Vector3(maxf(size2.x, 0.2), maxf(size2.y, 0.2), maxf(size2.z, 0.2)) * shrink
	var c2 := aabb.get_center()
	return [box, Transform3D(Basis(), c2)]


func _exit_tree() -> void:
	if _prop_body.is_valid():
		PhysicsServer3D.free_rid(_prop_body)
		_prop_body = RID()
	_prop_shapes.clear()


func _build_prop_colliders(groups: Dictionary) -> void:
	if groups.is_empty():
		return
	var t0 := Time.get_ticks_msec()
	if _prop_body.is_valid():
		PhysicsServer3D.free_rid(_prop_body)
		_prop_body = RID()
	var body := PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_set_space(body, get_world_3d().space)
	PhysicsServer3D.body_set_collision_layer(body, 1)
	PhysicsServer3D.body_set_collision_mask(body, 0)
	_prop_body = body

	var cache: Dictionary = _prop_shapes
	var total := 0
	for key in groups:
		var group: Dictionary = groups[key]
		var nm := String(group.get("name", "")).to_lower()
		var kind := _collider_kind(nm)
		if kind == "":
			continue
		var mesh: Mesh = group["mesh"]
		for t in group["transforms"]:
			var sc: Vector3 = t.basis.get_scale()
			var ck := "%s|%.2f|%.2f|%.2f" % [nm, sc.x, sc.y, sc.z]
			var rec: Array
			if cache.has(ck):
				rec = cache[ck]
			else:
				rec = _make_prop_shape(mesh, nm, kind, sc)
				cache[ck] = rec
			# 物理服务器不接受带缩放的形状变换（会被直接丢掉），
			# 缩放已经在 _make_prop_shape 里烘进形状尺寸了，这里只留旋转 + 位移
			var xf := Transform3D(t.basis.orthonormalized(), t.origin) * (rec[1] as Transform3D)
			PhysicsServer3D.body_add_shape(body, (rec[0] as Shape3D).get_rid(), xf)
			total += 1
	_prop_shapes = cache
	print("GameWorld: 树/建筑碰撞 %d 个（%d 种形状，%dms）" % [
		total, cache.size(), Time.get_ticks_msec() - t0])


# 只保留中心湖面：GLB 的 water 网格里还带一条爬上山坡/台地的水带（最高到 24m），
# 不裁掉的话蓝水会直接盖在草坡上，看起来像"水在草地上穿模"。
func _trim_water_meshes(groups: Dictionary) -> void:
	var removed := 0
	var kept := 0
	for key in groups:
		var group: Dictionary = groups[key]
		var nm := String(group.get("name", "")).to_lower()
		if not nm.contains("water"):
			continue
		var src: Mesh = group["mesh"]
		if not src is ArrayMesh:
			continue
		var transforms: Array = group.get("transforms", [])
		var xf: Transform3D = transforms[0] if not transforms.is_empty() else Transform3D.IDENTITY
		var out := ArrayMesh.new()
		out.resource_name = src.resource_name
		for s in src.get_surface_count():
			var arrs: Array = src.surface_get_arrays(s)
			if arrs.size() == 0 or arrs[Mesh.ARRAY_INDEX] == null:
				continue
			var verts: PackedVector3Array = arrs[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arrs[Mesh.ARRAY_INDEX]
			var keep := PackedInt32Array()
			for i in range(0, idx.size(), 3):
				var a: int = idx[i]
				var b: int = idx[i + 1]
				var c: int = idx[i + 2]
				if (xf * verts[a]).y < 1.0 and (xf * verts[b]).y < 1.0 and (xf * verts[c]).y < 1.0:
					keep.append(a)
					keep.append(b)
					keep.append(c)
				else:
					removed += 1
			arrs[Mesh.ARRAY_INDEX] = keep
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrs)
			out.surface_set_material(s, src.surface_get_material(s))
			kept += keep.size() / 3
		group["mesh"] = out
	print("GameWorld: 湖面裁剪 保留 %d 个三角形，去掉 %d 个高处三角形" % [kept, removed])

# 地形网格也被河道压下去：地形是单个实例，按世界坐标算完再转回本地坐标
func _carve_terrain_meshes(groups: Dictionary) -> void:
	if _carve == null or _carve.rivers.is_empty():
		return
	var carved := 0
	for key in groups:
		var group: Dictionary = groups[key]
		var nm := String(group.get("name", "")).to_lower()
		if not (nm.contains("terrain") or nm.contains("heightmap")):
			continue
		var transforms: Array = group.get("transforms", [])
		if transforms.is_empty():
			continue
		var xf: Transform3D = transforms[0]
		var inv := xf.affine_inverse()
		var src: Mesh = group["mesh"]
		if not src is ArrayMesh:
			continue
		var baked := ArrayMesh.new()
		baked.resource_name = src.resource_name
		for s in src.get_surface_count():
			var arrs: Array = src.surface_get_arrays(s)
			var verts: PackedVector3Array = arrs[Mesh.ARRAY_VERTEX]
			for i in verts.size():
				var wp: Vector3 = xf * verts[i]
				var d: float = _carve.carve_delta(wp.x, wp.z, _carve.rivers)
				var w := _fill_weight(wp.x, wp.z)
				var raised := 0.0
				if w > 0.0:
					raised = (get_height(wp.x, wp.z) - wp.y) * w
				if d != 0.0 or absf(raised) > 0.001:
					verts[i] = inv * (wp + Vector3(0.0, d + raised, 0.0))
			arrs[Mesh.ARRAY_VERTEX] = verts
			baked.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrs)
			baked.surface_set_material(s, src.surface_get_material(s))
		group["mesh"] = baked
		carved += 1
		# 用变形后的视觉网格烘一张高度表（角色贴地要跟视觉走，不能跟碰撞走）；
		# 有 detail 网格时以它为准（更细），没有就先用任意地形网格垫底
		if nm.contains("detail") or _visual_h.is_empty():
			_build_visual_height(baked, xf)
	print("GameWorld: 河道形变 %d 个地形网格" % carved)


# 河道里的树/石头/花会被挖空悬在半空，按世界坐标把对应实例从 MultiMesh 里去掉
func _filter_river_vegetation(groups: Dictionary) -> void:
	if _carve == null or _carve.rivers.is_empty():
		return
	var removed := 0
	for key in groups:
		var group: Dictionary = groups[key]
		var nm := String(group.get("name", "")).to_lower()
		var is_big := nm.contains("tree") or nm.contains("bush") or nm.contains("rock")
		var is_small := (nm.contains("flower") or nm.contains("fern")
			or nm.contains("plant") or nm.contains("reed") or nm.contains("grass"))
		if not (is_big or is_small):
			continue
		var limit := -1.0 if is_big else -0.35
		var kept: Array = []
		for t in group.get("transforms", []):
			var o: Vector3 = t.origin
			if _carve.carve_delta(o.x, o.z, _carve.rivers) < limit:
				removed += 1
				continue
			kept.append(t)
		group["transforms"] = kept
	print("GameWorld: 河道内移除 %d 个树/石头/花草实例" % removed)


func _spring_mesh(mesh: Mesh, mesh_name: String) -> Mesh:
	if not mesh is ArrayMesh:
		return mesh
	var baked := mesh.duplicate() as ArrayMesh
	for i in baked.get_surface_count():
		var material := _spring_material(mesh_name, i, mesh.surface_get_material(i))
		if material:
			baked.surface_set_material(i, material)
	return baked


# 中心湖卡通水面：把地形高度烘成一张"水深贴图"，湖面和河流用同一套卡通配色
func _setup_lake_material() -> void:
	if _heights.is_empty():
		return
	var img := Image.create(_grid_n, _grid_n, false, Image.FORMAT_RGBA8)
	for row in _grid_n:
		var z := _grid_min + row * _grid_step
		for col in _grid_n:
			var x := _grid_min + col * _grid_step
			var depth := clampf((LAKE_LEVEL - _heights[row * _grid_n + col]) / 14.0, 0.0, 1.0)
			img.set_pixel(col, row, Color(depth, depth, depth, 1.0))
	var tex := ImageTexture.create_from_image(img)
	_lake_material = ShaderMaterial.new()
	_lake_material.shader = load("res://demo3d/lake_water.gdshader")
	_lake_material.set_shader_parameter("depth_map", tex)
	_lake_material.set_shader_parameter("map_min", Vector2(_grid_min, _grid_min))
	_lake_material.set_shader_parameter("map_size", Vector2(_grid_n * _grid_step, _grid_n * _grid_step))
	print("GameWorld: 湖面卡通水材质就绪（%dx%d 水深贴图）" % [_grid_n, _grid_n])

func _spring_material(mesh_name: String, surface: int, original: Material) -> Material:
	var lower := mesh_name.to_lower()
	if lower.contains("terrain"):
		return _terrain_material
	if lower.contains("water"):
		if _lake_material != null:
			return _lake_material
		return _tinted_material(original, Color(0.18, 0.50, 0.62))
	if lower.contains("tower") or lower.contains("ruin") or lower.contains("cube"):
		# 中世纪石砌建筑：暖灰石材、错缝石墙、底部苔藓
		return _stone_material
	if lower.contains("flower"):
		return _tinted_material(original, _flower_color(lower))
	if lower.contains("tree"):
		if surface == 0:
			return _tinted_material(original, BARK)
		if lower.contains("oak|2") or lower.contains("birch|2") or lower.contains("big"):
			return _tinted_material(original, LEAF_PINK)
		if lower.contains("pine"):
			return _tinted_material(original, LEAF_PINE)
		if lower.contains("birch"):
			return _tinted_material(original, LEAF_BIRCH)
		return _tinted_material(original, LEAF)
	if lower.contains("bush"):
		return _tinted_material(original, LEAF_DARK if surface == 0 else LEAF)
	if lower.contains("fern") or lower.contains("plant") or lower.contains("reed"):
		return _tinted_material(original, LEAF_DARK if surface == 0 else LEAF)
	if lower.contains("rock"):
		return _tinted_material(original, ROCK)
	return original


func _flower_color(lower: String) -> Color:
	if lower.contains("buttercup"):
		return FLOWER_YELLOW
	if lower.contains("daisy"):
		return FLOWER_WHITE
	if lower.contains("lupine"):
		return FLOWER_PURPLE
	if lower.contains("poppy"):
		return FLOWER_CORAL
	return FLOWER_WHITE


func _tinted_material(original: Material, color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D
	if original is StandardMaterial3D:
		material = original.duplicate() as StandardMaterial3D
	else:
		material = StandardMaterial3D.new()
	material.albedo_color = color
	material.vertex_color_use_as_albedo = false
	material.metallic = 0.0
	material.roughness = 0.92
	material.emission_enabled = false
	return material


func _build_meadow_grass() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261209

	var transforms: Array[Transform3D] = []
	var custom: Array[Color] = []
	var attempts := 0
	while transforms.size() < 50000 and attempts < 180000:
		attempts += 1
		var x := rng.randf_range(10.0, 125.0)
		var z := rng.randf_range(45.0, 128.0)
		if _distance_to_path_2d(x, z) > 20.0:
			continue
		var h := get_height(x, z)
		if h < 0.6:
			continue
		if absf(get_height(x + 0.8, z) - h) > 0.55:
			continue
		if absf(get_height(x, z + 0.8) - h) > 0.55:
			continue
		if _distance_to_path_2d(x, z) < 1.5:
			continue

		var yaw := rng.randf_range(0.0, TAU)
		var scale := rng.randf_range(0.75, 1.3)
		var basis := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale)
		transforms.append(Transform3D(basis, Vector3(x, h - 0.02, z)))
		custom.append(Color(rng.randf(), rng.randf(), rng.randf(), 1.0))

	if transforms.is_empty():
		return

	var multi_mesh := MultiMesh.new()
	multi_mesh.transform_format = MultiMesh.TRANSFORM_3D
	multi_mesh.use_colors = true
	multi_mesh.mesh = _build_grass_mesh()
	multi_mesh.instance_count = transforms.size()
	for i in transforms.size():
		multi_mesh.set_instance_transform(i, transforms[i])
		multi_mesh.set_instance_color(i, custom[i])

	var material := ShaderMaterial.new()
	material.shader = load("res://demo3d/grass_blade.gdshader")

	var grass := MultiMeshInstance3D.new()
	grass.name = "MeadowGrass"
	grass.multimesh = multi_mesh
	grass.material_override = material
	grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grass.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(grass)
	print("GameWorld: meadow grass ", transforms.size())


func _build_grass_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_grass_blade(st, 0.0, Vector3(0, 0, 0), 0.14, 0.14)
	_add_grass_blade(st, 0.8, Vector3(0.07, 0, 0.02), 0.11, 0.12)
	_add_grass_blade(st, 1.6, Vector3(-0.055, 0, 0.045), 0.12, 0.13)
	_add_grass_blade(st, 2.4, Vector3(0.02, 0, -0.06), 0.09, 0.11)
	return st.commit()


func _add_grass_blade(st: SurfaceTool, angle: float, offset: Vector3, height: float, width: float) -> void:
	var side := Vector3(cos(angle), 0.0, sin(angle)) * (width * 0.5)
	var tip := offset + Vector3(0.0, height, 0.0)
	var points := [offset - side, offset + side, tip]
	var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(0.5, 1)]
	for index in [0, 1, 2]:
		st.set_normal(Vector3.UP)
		st.set_uv(uvs[index])
		st.add_vertex(points[index])


func _distance_to_path_2d(x: float, z: float) -> float:
	var a := Vector2(40.0, 112.0)
	var b := Vector2(95.0, 70.0)
	var p := Vector2(x, z)
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _build_spring_petals() -> void:
	var petals := CPUParticles3D.new()
	petals.name = "SpringPetals"
	petals.amount = 110
	petals.lifetime = 12.0
	petals.preprocess = 8.0
	petals.position = Vector3(66, 10, 90)
	petals.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	petals.emission_box_extents = Vector3(45, 8, 30)
	petals.direction = Vector3(0.55, -0.35, 0.25)
	petals.spread = 35.0
	petals.gravity = Vector3(0.12, -0.16, 0.04)
	petals.initial_velocity_min = 0.25
	petals.initial_velocity_max = 0.8
	petals.angular_velocity_min = -90.0
	petals.angular_velocity_max = 90.0
	petals.scale_amount_min = 0.05
	petals.scale_amount_max = 0.12
	petals.local_coords = false
	petals.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var quad := QuadMesh.new()
	quad.size = Vector2(0.12, 0.07)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(1.0, 0.70, 0.82, 0.9)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = material
	petals.mesh = quad
	add_child(petals)


func _collect(node: Node, parent_xform: Transform3D, groups: Dictionary, singles: Array) -> void:
	var xform := parent_xform
	if node is Node3D:
		xform = parent_xform * (node as Node3D).transform

	if node is MeshInstance3D:
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh:
			groups[_group_key(mesh_instance)] = groups.get(_group_key(mesh_instance), {
				"mesh": mesh_instance.mesh,
				"transforms": [],
				"name": _mesh_name(mesh_instance),
			})
			var group: Dictionary = groups[_group_key(mesh_instance)]
			group["transforms"].append(xform)

	for child in node.get_children():
		_collect(child, xform, groups, singles)


func _group_key(mesh_instance: MeshInstance3D) -> int:
	var key := mesh_instance.mesh.get_instance_id()
	if mesh_instance.material_override:
		key = hash([key, mesh_instance.material_override.get_instance_id()])
	return key


func _mesh_name(mesh_instance: MeshInstance3D) -> String:
	var mesh_name := mesh_instance.mesh.resource_name
	if mesh_name.is_empty():
		mesh_name = String(mesh_instance.name)
	return mesh_name


func _shadow_mode(mesh_name: String) -> GeometryInstance3D.ShadowCastingSetting:
	var lower := mesh_name.to_lower()
	for small in ["flower", "fern", "plant", "reed", "bush", "grass", "card"]:
		if lower.contains(small):
			return GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if lower.contains("terrain_far") or lower.contains("water"):
		return GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return GeometryInstance3D.SHADOW_CASTING_SETTING_ON


# --------------------------------------------------------------------------
# 天空、雾、光
# --------------------------------------------------------------------------

## 把凹陷的高度图抬到目标高度
func _apply_terrain_fills() -> void:
	if TERRAIN_FILLS.is_empty() or _heights.is_empty():
		return
	var target := _compute_fill_target()
	var raised := 0
	for row in _grid_n:
		var z := _grid_min + row * _grid_step
		for col in _grid_n:
			var x := _grid_min + col * _grid_step
			var w := _fill_weight(x, z)
			if w <= 0.0:
				continue
			var i := row * _grid_n + col
			_heights[i] = lerpf(_heights[i], target, w)
			raised += 1
	print("GameWorld: 地形凹陷抬平 %d 个格点" % raised)
	# 在凹陷区域上方紧贴铺一层草地，盖住可能露出来的白面
	for f in TERRAIN_FILLS:
		var mn: Vector2 = f["min"]
		var mx: Vector2 = f["max"]
		var cover := MeshInstance3D.new()
		cover.name = "FillGrassCover"
		var pm := PlaneMesh.new()
		pm.size = Vector2(mx.x - mn.x, mx.y - mn.y)
		pm.subdivide_width = 24
		pm.subdivide_depth = 24
		cover.mesh = pm
		var mat := ShaderMaterial.new()
		mat.shader = load("res://demo3d/terrain_spring.gdshader")
		cover.material_override = mat
		cover.position = Vector3((mn.x + mx.x) * 0.5, target + 0.12, (mn.y + mx.y) * 0.5)
		add_child(cover)
		print("GameWorld: 凹陷上方铺草地 %.0fx%.0f 米" % [pm.size.x, pm.size.y])
	# 额外的草地补丁（盖住别处露出来的白面）
	for c in GRASS_COVERS:
		var cpos: Vector2 = c["pos"]
		var csize: float = c["size"]
		var cheight: float = c["height"]
		var patch := MeshInstance3D.new()
		patch.name = "GrassPatch"
		var pm2 := PlaneMesh.new()
		pm2.size = Vector2(csize, csize)
		pm2.subdivide_width = 24
		pm2.subdivide_depth = 24
		patch.mesh = pm2
		var mat2 := ShaderMaterial.new()
		mat2.shader = load("res://demo3d/terrain_spring.gdshader")
		patch.material_override = mat2
		patch.position = Vector3(cpos.x, cheight, cpos.y)
		add_child(patch)
		print("GameWorld: 草地补丁 %.0f米 @ (%.0f, %.0f)" % [csize, cpos.x, cpos.y])


func _build_environment() -> void:
	# 塞尔达式晴天：暖色侧逆光、青蓝天空、远处轻雾。
	var sun_dir := Vector3(-0.35, 0.62, 0.25).normalized()

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	# DirectionalLight 沿自身 -Z 照射；-Z 指向 -sun_dir，表示光从太阳方向来。
	sun.basis = Basis.looking_at(-sun_dir, Vector3.UP)
	sun.light_color = Color(1.0, 0.88, 0.70)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 180.0
	sun.shadow_bias = 0.05
	add_child(sun)

	var sky_material := ShaderMaterial.new()
	sky_material.shader = load("res://demo3d/zelda_sky.gdshader")
	sky_material.set_shader_parameter("sun_dir", sun_dir)

	var sky := Sky.new()
	sky.sky_material = sky_material

	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.58
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 1.0
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.64, 0.76, 0.80)
	environment.fog_light_energy = 0.75
	environment.fog_density = 0.0011
	environment.fog_sky_affect = 0.25
	environment.fog_aerial_perspective = 0.60
	environment.adjustment_enabled = true
	environment.adjustment_saturation = 0.98
	environment.adjustment_contrast = 1.03

	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	add_child(world_environment)

	var fill := DirectionalLight3D.new()
	fill.name = "FillLight"
	fill.rotation_degrees = Vector3(-20, 150, 0)
	fill.light_color = Color(0.58, 0.70, 0.88)
	fill.light_energy = 0.22
	fill.shadow_enabled = false
	add_child(fill)


## 把视觉地形网格烘成 VIS_N x VIS_N 的高度表，用来让角色贴在"看得见"的地面上
func _build_visual_height(mesh: Mesh, xf: Transform3D) -> void:
	if mesh == null:
		return
	var step := 320.0 / float(VIS_N - 1)
	if _visual_h.is_empty():
		_visual_h.resize(VIS_N * VIS_N)
		for j in VIS_N:
			var z := -160.0 + j * step
			for i in VIS_N:
				var x := -160.0 + i * step
				_visual_h[j * VIS_N + i] = get_height(x, z)
	var wrote := 0
	for s in mesh.get_surface_count():
		var arrs: Array = mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrs[Mesh.ARRAY_VERTEX]
		for k in verts.size():
			var wp: Vector3 = xf * verts[k]
			var i := int(round((wp.x + 160.0) / step))
			var j := int(round((wp.z + 160.0) / step))
			if i < 0 or i >= VIS_N or j < 0 or j >= VIS_N:
				continue
			_visual_h[j * VIS_N + i] = wp.y
			wrote += 1
	print("GameWorld: 视觉高度表 %d 格（写入 %d 个顶点）" % [VIS_N * VIS_N, wrote])
