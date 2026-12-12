extends RefCounted
# 河道形变：编辑器笔刷与运行时共用同一套算法，保证两边算出的河完全一致。
# 地形顶点和碰撞高度图都会被往下压，天空/树/草/水/材质一律不碰。
#
# 河道数据（river_carve.json）每个元素支持：
#   points        : [[x, z], ...]  河道中心线，points[0] 为上游
#   depth         : 6.0            河床比原地形低多少米
#   radius        : 5.0            河道半宽（radius=5 → 10 米宽）
#   water_width   : 8.6            水面条带宽度（略窄于河道，边缘埋进岸里）
#   water_level   : -3.766         固定水位（follow_terrain=false 时使用）
#   follow_terrain: true           水面跟着地形一路下降（河流用这个）
#   surface_drop  : 1.0            水面比原地面低多少米
#   lake_level    : -3.766         入湖水位，最后几个点平滑过渡到这个高度
#   lake_blend_points: 5           末段平滑过渡的点数
#   taper_frac    : 0.30           源头多长的比例内做深度/宽度渐变
#   taper_start   : 0.45           源头处深度比例
#   width_start   : 0.50           源头处水面宽度比例

const CARVE_PATH := "res://demo3d/river_carve.json"
const HEIGHT_PATH := "res://assets/world/terrain_height.json"

static var rivers: Array = []
static var heightfield: Dictionary = {}


static func reload() -> void:
	var f := FileAccess.open(CARVE_PATH, FileAccess.READ)
	if f != null:
		var d = JSON.parse_string(f.get_as_text())
		f.close()
		if d is Dictionary and d.has("rivers"):
			rivers = d["rivers"]
		else:
			rivers = []
	else:
		rivers = []
	var hf := FileAccess.open(HEIGHT_PATH, FileAccess.READ)
	if hf != null:
		var hd = JSON.parse_string(hf.get_as_text())
		hf.close()
		if hd is Dictionary and hd.has("meta"):
			heightfield = hd
		else:
			heightfield = {}
	else:
		heightfield = {}


static func save(p_rivers: Array) -> bool:
	var f := FileAccess.open(CARVE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify({"rivers": p_rivers}, "  "))
	f.close()
	rivers = p_rivers
	return true


static func in_bounds(x: float, z: float) -> bool:
	if heightfield.is_empty():
		return false
	var meta: Dictionary = heightfield["meta"]
	var mn: float = float(meta["min"])
	var size: float = float(meta["size"])
	return x >= mn and x <= mn + size and z >= mn and z <= mn + size


# 地图范围外返回极低值：射线穿过地图外时不会误命中"假地面"。
static func ground_y(x: float, z: float) -> float:
	if heightfield.is_empty():
		return 0.0
	var meta: Dictionary = heightfield["meta"]
	var n: int = int(meta["N"])
	var mn: float = float(meta["min"])
	var size: float = float(meta["size"])
	if x < mn or x > mn + size or z < mn or z > mn + size:
		return -10000.0
	var step: float = size / float(n - 1)
	var fx: float = (x - mn) / step
	var fz: float = (z - mn) / step
	var i0: int = clampi(int(floor(fx)), 0, n - 2)
	var j0: int = clampi(int(floor(fz)), 0, n - 2)
	var tx: float = clampf(fx - float(i0), 0.0, 1.0)
	var tz: float = clampf(fz - float(j0), 0.0, 1.0)
	var hs: Array = heightfield["heights"]
	var h00: float = float(hs[j0 * n + i0])
	var h10: float = float(hs[j0 * n + i0 + 1])
	var h01: float = float(hs[(j0 + 1) * n + i0])
	var h11: float = float(hs[(j0 + 1) * n + i0 + 1])
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)


static func dist_to_polyline(x: float, z: float, pts: Array) -> float:
	return float(nearest_on_polyline(x, z, pts)[0])


# 返回 [距离, 段号, 段内参数 t]
static func nearest_on_polyline(x: float, z: float, pts: Array) -> Array:
	if pts.is_empty():
		return [1e9, 0, 0.0]
	if pts.size() == 1:
		return [Vector2(x, z).distance_to(Vector2(float(pts[0][0]), float(pts[0][1]))), 0, 0.0]
	var best := 1e9
	var best_i := 0
	var best_t := 0.0
	for i in range(pts.size() - 1):
		var a := Vector2(float(pts[i][0]), float(pts[i][1]))
		var b := Vector2(float(pts[i + 1][0]), float(pts[i + 1][1]))
		var ab := b - a
		var t := 0.0
		if ab.length_squared() > 0.000001:
			t = clampf((Vector2(x, z) - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var d: float = Vector2(x, z).distance_to(a + ab * t)
		if d < best:
			best = d
			best_i = i
			best_t = t
	return [best, best_i, best_t]


# 源头渐变系数：0 = 完全不挖，1 = 全深度/全宽度
static func taper_point(r: Dictionary, pts: Array, idx: int) -> float:
	var frac := float(r.get("taper_frac", 0.0))
	if frac <= 0.0001:
		return 1.0
	var start := float(r.get("taper_start", 0.45))
	var n := pts.size()
	if n <= 1:
		return 1.0
	var u := float(idx) / float(n - 1)
	var k := clampf(u / frac, 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	return lerpf(start, 1.0, k)


static func taper_at(r: Dictionary, pts: Array, seg: int, t: float) -> float:
	var frac := float(r.get("taper_frac", 0.0))
	if frac <= 0.0001:
		return 1.0
	var n := pts.size()
	var i0 := clampi(seg, 0, n - 1)
	var i1 := clampi(seg + 1, 0, n - 1)
	return lerpf(taper_point(r, pts, i0), taper_point(r, pts, i1), clampf(t, 0.0, 1.0))


# 河床剖面：
#   smooth（默认，笔刷老数据）：整条 U 形平滑过渡
#   flat（河流用）：中间一大段平底河床，靠岸 bank_frac 的比例内陡起，像真正的河槽
static func profile_falloff(dmin: float, radius: float, r: Dictionary) -> float:
	var t: float = 1.0 - dmin / radius
	if String(r.get("profile", "smooth")) == "flat":
		var bank := clampf(float(r.get("bank_frac", 0.35)), 0.05, 0.95)
		var k := clampf(t / bank, 0.0, 1.0)
		return k * k * (3.0 - 2.0 * k)
	return t * t * (3.0 - 2.0 * t)


# 返回该点相对原始地形要下降多少（负数）。多条河取最深的一条，不叠加，避免河床被挖穿。
static func carve_delta(x: float, z: float, p_rivers: Array) -> float:
	var deepest := 0.0
	for r in p_rivers:
		var pts: Array = r.get("points", [])
		if pts.size() < 1:
			continue
		var depth := float(r.get("depth", 3.0))
		var radius := float(r.get("radius", 6.0))
		var hit: Array = nearest_on_polyline(x, z, pts)
		var dmin: float = float(hit[0])
		if dmin >= radius:
			continue
		var falloff := profile_falloff(dmin, radius, r)
		var tp := taper_at(r, pts, int(hit[1]), float(hit[2]))
		deepest = minf(deepest, -depth * tp * falloff)
	return deepest


# 水面高度：上游高、下游低，最终平滑落到湖面
static func river_levels(r: Dictionary, pts: Array) -> PackedFloat32Array:
	var n := pts.size()
	var lv := PackedFloat32Array()
	lv.resize(n)
	if not bool(r.get("follow_terrain", false)):
		var flat := float(r.get("water_level", 0.0))
		for i in range(n):
			lv[i] = flat
		return lv
	var drop := float(r.get("surface_drop", 1.0))
	var depth := float(r.get("depth", 3.0))
	var have := false
	var prev := 0.0
	for i in range(n):
		var x := float(pts[i][0])
		var z := float(pts[i][1])
		var g := ground_y(x, z)
		if g < -9000.0:
			g = prev if have else 0.0
		var tp := taper_point(r, pts, i)
		var y: float = g - drop
		var bed: float = g - depth * tp
		if y < bed + 0.35:
			y = bed + 0.35
		if have and y > prev:
			y = prev
		lv[i] = y
		prev = y
		have = true
	# 末段平滑过渡到湖面，保证河湖无缝
	var lake := float(r.get("lake_level", -1.0e9))
	if lake > -1.0e8 and n >= 2:
		var k: int = clampi(int(r.get("lake_blend_points", 5)), 1, n)
		for j in range(k):
			var i := n - k + j
			var w := float(j + 1) / float(k)
			lv[i] = lerpf(lv[i], lake, w * w)
		lv[n - 1] = lake
		for i in range(1, n - 1):
			lv[i] = minf(lv[i], lv[i - 1])
	return lv


static func _river_widths(r: Dictionary, pts: Array) -> PackedFloat32Array:
	var n := pts.size()
	var out := PackedFloat32Array()
	out.resize(n)
	var base := float(r.get("water_width", float(r.get("radius", 6.0)) * 2.0 * 0.85))
	var wstart := float(r.get("width_start", 0.5))
	var frac := float(r.get("taper_frac", 0.0))
	for i in range(n):
		var k := 1.0
		if frac > 0.0001 and n > 1:
			var u := float(i) / float(n - 1)
			k = clampf(u / frac, 0.0, 1.0)
			k = k * k * (3.0 - 2.0 * k)
		out[i] = base * lerpf(wstart, 1.0, k)
	return out


# 河岸水线：从中心线往外扫，找出"挖之后地面刚好低于水面"的距离。
# 水面网格就贴这条水线建，UV.x 横跨河面（0 = 左岸水线，1 = 右岸水线），
# 卡通水面靠它做深浅和岸边泡沫。
static func _waterline_half(p: Vector2, nrm: Vector2, side: float, level: float,
		radius: float, p_rivers: Array, r: Dictionary) -> float:
	var best := 0.6
	for k in range(1, 13):
		var off: float = radius * (float(k) / 12.0)
		var px: float = p.x + nrm.x * off * side
		var pz: float = p.y + nrm.y * off * side
		var g: float = ground_y(px, pz)
		if g < -9000.0:
			break
		var carved: float = g + carve_delta(px, pz, p_rivers)
		if carved < level - 0.01:
			best = off
		else:
			break
	return clampf(best + 0.35, 0.8, radius * 0.99)


static func build_water_meshes(p_rivers: Array) -> Array:
	var out: Array = []
	for r in p_rivers:
		var pts: Array = r.get("points", [])
		if pts.size() < 2:
			continue
		var radius := float(r.get("radius", 6.0))
		var lv := river_levels(r, pts)
		var verts := PackedVector3Array()
		var uvs := PackedVector2Array()
		var uvs2 := PackedVector2Array()
		var cols := PackedColorArray()
		var norms := PackedVector3Array()
		var depth_max := float(r.get("depth", 3.0))
		for i in range(pts.size()):
			var p := Vector2(float(pts[i][0]), float(pts[i][1]))
			var ia: int = maxi(0, i - 1)
			var ib: int = mini(pts.size() - 1, i + 1)
			var pa := Vector2(float(pts[ia][0]), float(pts[ia][1]))
			var pb := Vector2(float(pts[ib][0]), float(pts[ib][1]))
			var tangent := pb - pa
			if tangent.length_squared() < 0.000001:
				tangent = Vector2(1, 0)
			tangent = tangent.normalized()
			var nrm := Vector2(-tangent.y, tangent.x)
			var hl := _waterline_half(p, nrm, 1.0, lv[i], radius, p_rivers, r)
			var hr := _waterline_half(p, nrm, -1.0, lv[i], radius, p_rivers, r)
			var left := p + nrm * hl
			var right := p - nrm * hr
			verts.append(Vector3(left.x, lv[i], left.y))
			verts.append(Vector3(right.x, lv[i], right.y))
			var v: float = float(i) * 0.08
			uvs.append(Vector2(0.0, v))
			uvs.append(Vector2(1.0, v))
			# 顺带把真实水深写进顶点色 / UV2：Forward+ 的卡通水面可以直接用
			for side in [left, right]:
				var g: float = ground_y(side.x, side.y)
				if g < -9000.0:
					g = lv[i] - depth_max * 0.5
				var carved: float = g + carve_delta(side.x, side.y, p_rivers)
				var d: float = lv[i] - carved
				var dn: float = clampf(d / maxf(depth_max, 0.5), 0.0, 1.0)
				cols.append(Color(dn, 0.0, 0.0, 1.0))
				uvs2.append(Vector2(dn, 0.0))
				norms.append(Vector3.UP)
		var idx := PackedInt32Array()
		for i in range(pts.size() - 1):
			var a: int = i * 2
			idx.append(a)
			idx.append(a + 1)
			idx.append(a + 2)
			idx.append(a + 1)
			idx.append(a + 3)
			idx.append(a + 2)
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = verts
		arr[Mesh.ARRAY_NORMAL] = norms
		arr[Mesh.ARRAY_TEX_UV] = uvs
		arr[Mesh.ARRAY_COLOR] = cols
		arr[Mesh.ARRAY_TEX_UV2] = uvs2
		arr[Mesh.ARRAY_INDEX] = idx
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.append(am)
	return out
