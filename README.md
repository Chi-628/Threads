# 山河未解 · 塞尔达式春日探索 + 旷野之息风格对话（Godot 4）

用交接的 `jinghu_godot.glb` + `terrain_height.json` 替换了原来的程序化测试场景：
玩家从春日草坡出发，沿着土路走向远处的高塔，途中可以自由转视角看风景，到达塔下后按 `E`
与塞尔达对话。场景按《旷野之息》的方向做了塞尔达式天空、草地、石塔和光照。

![春日草坡与远处高塔](preview_3d_start.png)

![塔下对话与选项](preview_3d_choices.png)

## 运行

用 **Godot 4.x**（本工程在 4.7.2 上验证）打开 `project.godot`，按 `F5`。

- `WASD` 移动，`鼠标` 转动第三人称视角，`滚轮` 缩放，`Esc` 释放/重新捕获鼠标。
- `空格` 跳跃（手柄 A）；只有在地面时才能起跳。
- 左上角会显示目标与剩余距离，塔下 NPC 有金色光环。
- 距离塞尔达 3.2 米内会出现「按 E 与塞尔达交谈」，按 `E` 开始对话。
- `空格` / `回车` / 手柄 `A` 推进；文字还在逐字出现时按一次先显示全文，再按才下一句。
- 选项可鼠标点，也可方向键 / 摇杆选择。
- 对话开始会自动释放鼠标，结束后恢复捕获。

想看纯 2D 版本，运行 `res://demo/main.tscn`。

无头测试：

```bash
# 对话框：打字、两段式确认、选项、暂停/恢复
godot --headless --path . --audio-driver Dummy res://tests/smoke_test.tscn

# 3D：地形站立、WASD、跳跃、walk/idle、范围外 E 无效、范围内 E 对话、结束恢复
godot --headless --path . --audio-driver Dummy res://tests/interaction_3d_test.tscn

# 完整路线：从出生点按住 W 21 秒，验证能沿地形走到 NPC 面前（约 21 秒）
godot --headless --path . --audio-driver Dummy res://tests/route_walk_test.tscn
```

## 交接文件是怎么用的

交接说明要求两个文件**必须成对使用**，我按这个约定接入了：

| 文件 | 在工程中的位置 | 用途 |
| --- | --- | --- |
| `jinghu_godot.glb` | `assets/world/jinghu.glb` | 地形、树、建筑、遗迹、水面 |
| `terrain_height.json` | `assets/world/terrain_height.json` | 192×192 高度图，320×320 米，决定站立高度 |

- 高度图 `meta`：`N=192`、`size=320`、`min=-160`、`step≈1.675`、`lo=-16.2`、`hi=40.8`。
- 用高度图生成 `ConcavePolygonShape3D`（约 7.3 万三角形，`backface_collision=true`），
  玩家和 NPC 的 Y 坐标都直接由 `GameWorld.get_height(x, z)` 求得。
- 可玩范围是 **±160 米**；再往外只有远景装饰，因此加了四面不可见的边界墙。
- GLB 里还有 `terrain_far` 远景和 `water` 水面。

原说明里的「只换 GLB 不换 JSON，玩家会浮空/陷地」在这里同样成立：如果以后改地形，
两个文件要一起替换；代码路径固定为 `assets/world/`，文件名不变就不需要动代码。

> 交接的 GLB 本身是白模：地形和建筑材质接近白色，贴图是一张 4×4 纯白图。
> 这一版**没有修改 GLB**，而是在运行时做“塞尔达式渲染”：
> 天空换成带云的青蓝天空，地形换成草地/岩坡/土路 shader，树/花/岩石按名称重新着色，
> 石塔用中世纪石砌 shader，并加入飘落花瓣与背景音乐。
> 想回到原始白模，把 `GameWorld._spring_mesh()` 的调用去掉即可。

## 塞尔达式渲染做了什么

- **天空**：`zelda_sky.gdshader` 用青蓝渐变 + 暖色太阳 + 流动云层；云在地平线淡出，不拉丝。
- **地形**：`terrain_spring.gdshader` 按高度、坡度和噪声混合嫩绿草地、岩石、高处残雪；
  从出生点到高塔画了一条土路；远处向蓝灰过渡，形成空气透视。
- **树**：树干棕色，阔叶树/白桦/松树分别用不同绿色；少量 `oak|2` / `birch|2` 被染成粉色花树。
- **松树**：松林占地图大多数树木，单独用 `pine_spring.gdshader`，下部树干、上部针叶。
- **建筑**：高塔和遗迹改用 `stone_medieval.gdshader`：暖灰石灰岩、低对比错缝石块、墙根苔藓，
  不再是纯白色。
- **花草**：毛茛黄、雏菊白、羽扇豆紫、罂粟红，灌木/蕨类/芦苇用深浅绿。
- **光照**：暖色主光 + 冷色补光 + 天空环境光 + 阴影；Filmic tonemap，低对比清透。
- **空气感**：低密度蓝灰雾、粉白花瓣粒子、塔下 NPC 的金色光环。
- 高海拔山峰仍保留雪顶，草地与雪线之间自然过渡。
- 玩家模型每帧向下打一条射线，按坡面法线把脚底抬高 3–5cm，并开了更大的
  `safe_margin` / `floor_snap_length`，减少脚和裙摆插进地形。
- 另有一版短草 mesh 实验（`grass_blade.gdshader`），近看效果不理想，默认
  `ENABLE_MEADOW_GRASS = false`；有正式草贴图后可再启用。

## 场景与路线

| 项目 | 数值 |
| --- | --- |
| 出生点 | `(40, 112)`，地形高度约 2.4 |
| 目的地 NPC | `(95, 70)`，塔前，地形高度约 15.7 |
| 高塔 | `(95, 62)`，塔基高度约 16.5 |
| 直线距离 | 约 69 米 |
| 玩家移速 | 3.6 米/秒，约 20 秒到达（不含停留看风景） |
| 路线坡度 | 每米最多约 0.58 米高差（约 30°），在 CharacterBody 的 45° 爬坡范围内 |

出生时玩家和镜头都朝向高塔，目标文字实时显示剩余距离；到达后目标变为「已与塞尔达会合」。
如果掉进深水或掉出边界，会回到出生点。

`tests/route_walk_test.tscn` 会真的从出生点按住 `W` 走 21 秒；实测终点距离 NPC 约 0.76 米，
`in_range = true`，说明这条路线和坡度是可走的。

## 性能：23,459 个 MeshInstance → 59 个 MultiMesh

GLB 有 **23,459 个独立的 MeshInstance3D**（草、花、树、石头都是单独节点）。直接实例化会
产生两万多次 draw call。`GameWorld._build_world_visuals()` 在启动时按 Mesh 合并：

- 读取每个实例的局部变换；
- 相同 Mesh 的实例合成一个 `MultiMesh`（`TRANSFORM_3D`）；
- **59 个 Mesh → 59 个 MultiMeshInstance3D**，视觉不变，draw call 大幅下降；
- 小花/蕨类/芦苇/灌木不投射阴影，地形、树、塔、遗迹保留阴影。

实测本机启动（含 GLB 解析、材质重着色与合并）约 1 秒；300 帧总耗时约 9.2 秒（含启动和首帧着色器编译）。

## 3D 交互与视角

- `Npc3D` 的 `InteractArea` 是半径 3.2 的球，只检测 `group "player"`。
- `Main3D._unhandled_input()` 只有在 `_in_range` 且没有对话时才接受 `E`。
- 开始时玩家转向 NPC、`set_movement_enabled(false)` 切回 idle、释放鼠标，然后
  `DialogueManager.start_dialogue(lines, true)` 暂停场景树。
- 对话框是 `PROCESS_MODE_ALWAYS` 的 `CanvasLayer`，暂停时仍可打字/选项。
- 结束的 `dialogue_finished` 恢复移动、鼠标捕获、提示和暂停状态。

第三人称相机：

- `CameraRig` 跟随玩家头部；鼠标改 `_yaw` / `_pitch`，滚轮改 3–9 米距离；
- 从 rig 向相机位置发一条射线（mask 1|2，排除玩家），命中地形/塔身就拉近；
- 玩家移动使用相机相对方向，角色平滑转向移动方向；
- 对话时主场景暂停，相机停住，鼠标交给 UI。

## 对话框

`CanvasLayer → Control → PanelContainer → RichTextLabel`，深色半透明面板、暖白描边、
逐字显示、字符音效、两段式确认、呼吸的 ▼、金色高亮选项。

逐字显示核心：

```gdscript
_revealed += _line_speed * speed_multiplier * delta
_text.visible_characters = min(int(_revealed), _total)
```

`visible_characters` 统计的是 BBCode 解析后的字符，所以 `[color]` / `[wave]` 不会算错。
字符音效是运行时合成的 38ms 正弦波，每 2 个非标点字符播放一次并随机微调音高。

对话数据：

```gdscript
DialogueManager.start_dialogue([
    {"speaker": "塞尔达", "text": "林克……你终于来了。"},
    {
        "speaker": "塞尔达", "text": "你愿意继续往高塔上走吗？",
        "choices": [
            {"text": "「我愿意。」", "next": 3},
            {"text": "「让我再看看这片山河。」", "next": 4},
        ],
    },
    {"speaker": "塞尔达", "text": "谢谢你。", "next": 5},
    {"speaker": "塞尔达", "text": "我明白。", "next": 5},
    {"speaker": "塞尔达", "text": "愿春风指引你的道路。"},
])
```

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `speaker` | String | 说话人；留空隐藏名字 |
| `text` | String | 正文，支持 BBCode |
| `speed` | float | 本行速度（字/秒） |
| `choices` | Array | String 或 `{"text": String, "next": int}` |
| `next` | int | 本行结束后跳转的下标 |

## 文件结构

```
project.godot
addons/dialogue/
  dialogue_box.gd        # 对话框 UI、打字机、音效、选项
  dialogue_manager.gd    # Autoload：队列、分支、暂停/恢复
demo3d/
  main_3d.tscn / .gd     # 3D 主场景：出生点、目标、相机、对话触发
  player_3d.tscn / .gd   # 玩家：GLB 模型、idle/walk、相机相对移动、脚底贴地修正
  npc_3d.tscn / .gd      # NPC：范围检测、转身、名字、光环
  world_3d.gd            # 加载 GLB + 高度图、MultiMesh 合并、塞尔达式材质、地形碰撞、天空
  terrain_spring.gdshader # 草地 / 岩石 / 雪线 / 土路
  pine_spring.gdshader   # 松树树干与针叶两段着色
  stone_medieval.gdshader # 中世纪石砌建筑：石块、灰浆、苔藓
  zelda_sky.gdshader     # 青蓝渐变 + 太阳 + 流动云层
  grass_blade.gdshader   # 实验性短草（默认关闭）
assets/world/
  jinghu.glb             # 交接的世界模型
  terrain_height.json    # 交接的碰撞高度图
  jinghu_Image.png       # GLB 内嵌的 4×4 贴图（Godot 导入时抽出）
assets/player/player.glb # 玩家模型（14 段动画）
assets/audio/bgm.mp3      # 提供的背景音乐
demo/                    # 2D 对话框演示
theme/cjk_theme.tres     # 中文字体
tests/                   # 对话框 / 3D 交互 / 完整路线测试
```

项目文档写在 `D:\123456\`：

- `001-项目骨架搭建.md`
- `002-塞尔达风格美术与音乐.md`

## 调整

- **玩家出生点 / NPC 位置**：`demo3d/main_3d.gd` 顶部 `SPAWN_POINT`、`NPC_POINT`。
- **移速 / 步频 / 跳跃**：`player_3d.gd` 的 `move_speed`、`walk_cycle_speed`、`jump_velocity`。
- **相机**：`main_3d.gd` 的 `_yaw`、`_pitch`、`_distance`、`MOUSE_SENSITIVITY`、`SHOULDER_OFFSET`。
- **目标距离 HUD**：`_update_objective()`。
- **光影 / 雾**：`world_3d.gd` 的 `_build_environment()`。
- **天空 / 云**：`zelda_sky.gdshader` 的 `zenith_color`、`horizon_color`、`cloud_cover`。
- **塞尔达式配色**：`world_3d.gd` 顶部的 `LEAF`、`LEAF_BIRCH`、`LEAF_PINE`、`FLOWER_*` 常量，
  以及 `terrain_spring.gdshader` 里的 `grass_dark/light/sun`、`snow`、`dirt`。
- **建筑配色**：`stone_medieval.gdshader` 的 `stone_light` / `stone_dark` / `mortar` / `moss`。
- **脚底贴地**：`player_3d.gd` 的 `_align_model_to_ground()`，可调抬高量 `0.035` 和坡度系数 `0.14`。
- **雪线高度**：`terrain_spring.gdshader` 的 `smoothstep(92.0, 150.0, world_pos.y)`。
- **花瓣数量**：`_build_spring_petals()` 的 `amount`。
- **音乐音量**：`main_3d.gd` 的 `_setup_music()` / `_set_music_level()`。
- **塔的阻挡半径**：`_build_landmark_collision()` 中 `shape.radius`。
- **对话颜色 / 语速 / 字体**：`dialogue_box.gd` 顶部常量和 `theme/cjk_theme.tres`。

## 已知限制

- 只有地形和塔身有碰撞；树、灌木、遗迹目前可以穿过。需要时可按 MultiMesh 的实例位置补
  `StaticBody3D`/`CollisionShape3D`，但会明显增加物理开销。
- 水面只有视觉，没有游泳；走进深水会触发回到出生点。
- 交接 GLB 原本是白模，这一版的春天颜色来自运行时材质/地形 shader，不是 GLB 自带的贴图；
  想改回原始外观就跳过 `_spring_mesh()`。
- 高海拔山峰仍保留雪顶；如果要做纯春天无雪，把 `terrain_spring.gdshader` 的雪线调高或去掉。
- 相机没有平滑阻尼和锁定目标，只有跟随 + 射线防穿墙。
- 场景和角色仍是占位级：玩家是提供的 chibi 白模/贴图模型，NPC 是程序化几何体；
  塞尔达式美术目前主要体现在天空、地形、石塔、树木和光照上。
- 只有基础跳跃，没有专门的平台关卡；目前可跳上草坡和塔前地形。
- 只有一个 NPC；没有任务系统、存档或对话回看。
- 音乐使用提供的 `背景bgm2.mp3`，循环播放；对话时自动降低音量。
- UI 是纯代码构建；改布局需要改 `dialogue_box.gd`。
- `SystemFont` 依赖系统字体，导出前建议打包中文字体。
