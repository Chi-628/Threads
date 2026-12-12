class_name TTTBoard
extends RefCounted
## 独立井字棋规则：3×3、五学科固定布局、8 条连线。
## 不依赖任何场景/节点，方便单独测试和移植。

const LAYOUT := [
	["生物", "化学", "地理"],
	["语文", "数学", "生物"],
	["化学", "地理", "语文"],
]

const LINES := [
	[0, 1, 2],
	[3, 4, 5],
	[6, 7, 8],
	[0, 3, 6],
	[1, 4, 7],
	[2, 5, 8],
	[0, 4, 8],
	[2, 4, 6],
]

const SUBJECT_CODES := {
	"生物": "bio",
	"化学": "chem",
	"地理": "geo",
	"数学": "math",
	"语文": "chi",
}

var cells: Array[String] = []


func _init() -> void:
	reset()


func reset() -> void:
	cells.clear()
	for i in 9:
		cells.append("")


func subject_at(index: int) -> String:
	return LAYOUT[index / 3][index % 3]


func mark_at(index: int) -> String:
	return cells[index]


func can_place(index: int) -> bool:
	return index >= 0 and index < 9 and cells[index] == ""


func place(index: int, mark: String) -> bool:
	if not can_place(index):
		return false
	cells[index] = mark
	return true


func available_cells() -> Array[int]:
	var result: Array[int] = []
	for i in 9:
		if cells[i] == "":
			result.append(i)
	return result


func is_full() -> bool:
	return available_cells().is_empty()


func winner() -> String:
	for line in LINES:
		var first := cells[line[0]]
		if first == "":
			continue
		if cells[line[1]] == first and cells[line[2]] == first:
			return first
	return ""


func winning_line() -> Array[int]:
	for line in LINES:
		var first := cells[line[0]]
		if first == "":
			continue
		if cells[line[1]] == first and cells[line[2]] == first:
			var result: Array[int] = []
			for index in line:
				result.append(index)
			return result
	return []


## 当前 mark 下，哪些空位可以立刻凑成三连。
func immediate_win_cells(mark: String) -> Array[int]:
	var result: Array[int] = []
	for i in 9:
		if cells[i] != "":
			continue
		cells[i] = mark
		if winner() == mark:
			result.append(i)
		cells[i] = ""
	return result


## 这条线由哪些学科组成（按落子顺序）。
func line_subjects(line: Array[int]) -> Array[String]:
	var result: Array[String] = []
	for index in line:
		result.append(subject_at(index))
	return result


## 学科连线对应的台词 key，例如 line_bio_chem_geo。
func line_key(line: Array[int]) -> String:
	var codes: Array[String] = []
	for index in line:
		codes.append(SUBJECT_CODES.get(subject_at(index), "unknown"))
	codes.sort()
	return "line_" + "_".join(codes)
