@tool
extends Node3D
## 河流水面：沿 demo3d/river_carve.json 里的河道中心线生成一条卡通水带。
##
## 和以前那版"水平面"的区别：
##   - 水面逐点跟着地形下降（river_carve.gd 的 river_levels），不再是常量 water_y
##   - 宽度按河道数据自动渐变，边缘埋进岸里，看不出接缝
##   - 入湖段平滑过渡到湖面高度，和中心湖无缝接上
##
## 河道数据、地形是怎么挖的，全在 river_carve.json / river_carve.gd 里，
## 这里只负责把水面网格画出来。

const CARVE_SCRIPT := "res://demo3d/river_carve.gd"
const WATER_SHADER := "res://demo3d/river_water.gdshader"

@export var auto_rebuild := true

var _mi: MeshInstance3D


func _ready() -> void:
	_rebuild()


func rebuild_now() -> void:
	_rebuild()


func _rebuild() -> void:
	if _mi and is_instance_valid(_mi):
		_mi.queue_free()
		_mi = null

	var carve = load(CARVE_SCRIPT)
	if carve == null:
		push_error("RiverWater: 无法加载 %s" % CARVE_SCRIPT)
		return
	carve.reload()
	if carve.rivers.is_empty():
		push_warning("RiverWater: river_carve.json 里没有河道")
		return

	var meshes: Array = carve.build_water_meshes(carve.rivers)
	if meshes.is_empty():
		return

	var shader: Shader = load(WATER_SHADER)
	for i in meshes.size():
		var mi := MeshInstance3D.new()
		mi.name = "RiverWater" if i == 0 else "RiverWater%d" % i
		mi.mesh = meshes[i]
		if shader != null:
			var mat := ShaderMaterial.new()
			mat.shader = shader
			mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(mi)
		if i == 0:
			_mi = mi
