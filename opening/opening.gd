extends Control
## 开头循环播放 OGV（Godot 唯一原生视频格式），静音；
## 播放主游戏 BGM，按键/点击后黑屏睁眼、接主场景和物独白。

const BGM_STREAM := preload("res://assets/audio/bgm.mp3")
const LOGO_TEXTURE := preload("res://assets/opening/threads_logo.png")
const VIDEO_STREAM := preload("res://assets/opening/intro.ogv")
const VIDEO_ASPECT := 720.0 / 960.0
const MAIN_SCENE := preload("res://demo3d/main_3d.tscn")

var _started := false
var _visual_root: Control
var _video_clip: Control
var _video: VideoStreamPlayer
var _logo: TextureRect
var _prompt: PanelContainer
var _bgm: AudioStreamPlayer
var _frame_sprite: TextureRect
var _frames: Array[Texture2D] = []
var _frame_index := 0
var _frame_timer := 0.0
const FRAME_FPS := 8.0
## 想在本机（桌面）验证帧序列时改成 true
const FORCE_FRAMES := false
var _main: Node3D
var _scene_hud: CanvasLayer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()
	_start_bgm()
	# 网页版不支持视频播放，改用图片序列；桌面版仍播视频
	if OS.has_feature("web") or FORCE_FRAMES:
		_start_frame_sequence()
	elif DisplayServer.get_name() != "headless":
		_video.play()
	_layout_video()
	get_viewport().size_changed.connect(_layout_video)
	# 开场画面期间隐藏游戏 HUD（目标文字/提示），进入游戏后再显示
	var scene_main := get_node_or_null("Main3D")
	if scene_main != null:
		var hud := scene_main.get_node_or_null("HUD")
		if hud is CanvasLayer:
			_scene_hud = hud
			hud.hide()


func _build_ui() -> void:
	_visual_root = Control.new()
	_visual_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_visual_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_visual_root)

	var bg := ColorRect.new()
	bg.color = Color(0.015, 0.02, 0.025, 1.0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_visual_root.add_child(bg)

	# 竖屏视频不旋转；放大到 cover，外包一层 clip 裁掉上下，填满 16:9。
	_video_clip = Control.new()
	_video_clip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_video_clip.clip_contents = true
	_video_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_visual_root.add_child(_video_clip)

	_video = VideoStreamPlayer.new()
	_video.stream = VIDEO_STREAM
	_video.loop = true
	_video.volume_db = -80.0
	_video.expand = true
	_video.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_video_clip.add_child(_video)

	_logo = TextureRect.new()
	_logo.texture = LOGO_TEXTURE
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_visual_root.add_child(_logo)
	_logo.anchor_left = 0.5
	_logo.anchor_top = 0.5
	_logo.anchor_right = 0.5
	_logo.anchor_bottom = 0.5
	_logo.offset_left = -280.0
	_logo.offset_top = -88.0
	_logo.offset_right = 280.0
	_logo.offset_bottom = 88.0

	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.22)
	shade.anchor_left = 0.0
	shade.anchor_right = 1.0
	shade.anchor_top = 0.72
	shade.anchor_bottom = 1.0
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_visual_root.add_child(shade)

	_prompt = PanelContainer.new()
	_prompt.anchor_left = 0.5
	_prompt.anchor_right = 0.5
	_prompt.anchor_top = 1.0
	_prompt.anchor_bottom = 1.0
	_prompt.offset_left = -250.0
	_prompt.offset_right = 250.0
	_prompt.offset_top = -118.0
	_prompt.offset_bottom = -62.0
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.025, 0.03, 0.78)
	style.set_border_width_all(1)
	style.border_color = Color(0.92, 0.84, 0.62, 0.35)
	style.set_corner_radius_all(8)
	_prompt.add_theme_stylebox_override("panel", style)
	add_child(_prompt)

	var font := SystemFont.new()
	font.font_names = PackedStringArray([
		"Microsoft YaHei UI", "Microsoft YaHei",
		"Noto Sans CJK SC", "Source Han Sans SC", "PingFang SC", "sans-serif",
	])
	font.allow_system_fallback = true

	var label := Label.new()
	label.text = "按任意键或点击开始"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(0.96, 0.92, 0.80))
	label.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.04, 0.9))
	label.add_theme_constant_override("outline_size", 4)
	_prompt.add_child(label)


func _layout_video() -> void:
	if _video == null or _video_clip == null:
		return
	var vp := get_viewport_rect().size
	var screen_aspect := vp.x / maxf(vp.y, 1.0)
	var video_size: Vector2
	if screen_aspect > VIDEO_ASPECT:
		video_size = Vector2(vp.x, vp.x / VIDEO_ASPECT)
	else:
		video_size = Vector2(vp.y * VIDEO_ASPECT, vp.y)
	_video.size = video_size
	_video.position = (vp - video_size) * 0.5


func _start_bgm() -> void:
	_bgm = AudioStreamPlayer.new()
	_bgm.name = "BGM"
	var stream: AudioStream = BGM_STREAM
	if stream is AudioStreamMP3:
		stream.loop = true
	_bgm.stream = stream
	_bgm.volume_db = -13.0
	_bgm.process_mode = Node.PROCESS_MODE_ALWAYS
	_bgm.add_to_group("bgm_player")
	add_child(_bgm)
	_bgm.play()


func _unhandled_input(event: InputEvent) -> void:
	if _started:
		return
	var start := false
	if event is InputEventKey:
		start = event.pressed and not event.echo
	elif event is InputEventMouseButton:
		start = event.pressed
	elif event is InputEventJoypadButton:
		start = event.pressed
	elif event is InputEventScreenTouch:
		start = event.pressed

	if start:
		_start_game()
		get_viewport().set_input_as_handled()


func _start_game() -> void:
	if _started:
		return
	_started = true
	set_process_unhandled_input(false)
	_prompt.hide()
	_visual_root.hide()
	_video.stop()
	if _frame_sprite != null:
		_frame_sprite.visible = false

	# 黑屏盖住主场景，等主场景 ready 后慢慢变亮，像睁眼。
	var fade_layer := CanvasLayer.new()
	fade_layer.layer = 200
	add_child(fade_layer)
	var black := ColorRect.new()
	black.color = Color(0, 0, 0, 1)
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_layer.add_child(black)

	# 场景里本来就挂着一个 Main3D 实例，直接用它，别再实例化第二个（否则会有两个物）
	var existing := get_node_or_null("Main3D")
	if existing != null:
		_main = existing
		await get_tree().process_frame
	else:
		_main = MAIN_SCENE.instantiate()
		await get_tree().process_frame
		add_child(_main)
		await get_tree().process_frame

	var open_eyes := create_tween()
	open_eyes.tween_property(black, "color:a", 0.0, 2.0) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await open_eyes.finished
	fade_layer.queue_free()

	if _main.has_method("play_intro_monologue"):
		_main.play_intro_monologue()
	# 进入游戏，显示 HUD
	if _scene_hud != null:
		_scene_hud.show()


## 网页版：用 assets/opening/frames 里的图片序列播放开场
func _start_frame_sequence() -> void:
	var i := 1
	while true:
		var path := "res://assets/opening/frames/ezgif-frame-%03d.jpg" % i
		if not ResourceLoader.exists(path):
			break
		_frames.append(load(path))
		i += 1
	if _frames.is_empty():
		push_warning("开场帧图片没找到：res://assets/opening/frames/")
		return
	_frame_sprite = TextureRect.new()
	_frame_sprite.texture = _frames[0]
	_frame_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_frame_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_frame_sprite.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame_sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_video_clip.add_child(_frame_sprite)
	_video_clip.show()
	print("开场帧序列已加载 %d 张" % _frames.size())


func _process(delta: float) -> void:
	if _frame_sprite == null or _frames.is_empty():
		return
	if _started:
		return
	_frame_timer += delta
	var step := 1.0 / FRAME_FPS
	while _frame_timer >= step:
		_frame_timer -= step
		_frame_index = (_frame_index + 1) % _frames.size()
		_frame_sprite.texture = _frames[_frame_index]
