# Threads

一款 Godot 4 制作的 3D 叙事小游戏。

> 🎮 **在线试玩**：https://chi-628.github.io/Threads/

## 简介

玩家扮演「物」，与「化」一同在春日草地上醒来。
沿着土路与河流前行，沿途会遇到「地」「生」「数」「语」，
每一段相遇都藏着关于这个世界的一点线索。

当走到高塔下与「语」对话，真相才会揭开。

## 操作

| 按键 | 功能 |
|---|---|
| `WASD` | 移动 |
| 鼠标 | 转动视角（网页版需先点击画面） |
| 滚轮 | 拉近/拉远镜头 |
| `E` | 与角色交谈 / 交互 |
| `Q` | 拾取、放置（取水关卡） |
| `空格` / `回车` | 推进对话 |
| `Esc` | 释放鼠标 / 退出棋局之外的界面 |

## 运行（本地）

1. 安装 **Godot 4.7.2**：https://godotengine.org/download
2. 打开本项目根目录的 `project.godot`
3. 首次打开会自动导入资源（约 1~3 分钟）
4. 按 `F5` 运行

## 构建网页版

项目已配置 GitHub Actions，推送代码后自动构建并发布到 GitHub Pages。

- 工作流：`.github/workflows/deploy.yml`
- 导出预设：`export_presets.cfg`（Web）
- 产物地址：`https://chi-628.github.io/Threads/`

## 目录结构

```
demo3d/        3D 主世界（主线、对话、结局演出）
opening/       开场画面（网页版用图片序列播放）
demo/          2D 五子棋小游戏
addons/dialogue/   对话系统
assets/        模型、音频、开场帧
theme/         中文字体主题
tests/         测试场景
```

## 技术说明

- 引擎：Godot 4.7.2（GL Compatibility 渲染，兼容网页版）
- 地形：`jinghu.glb` 导入后在运行时合并为 MultiMesh，并重建碰撞
- 对话：数据驱动的台词数组，支持分支选项、逐字显示、动作
- 网页版：`VideoStreamPlayer` 不受支持，开场改用 36 帧图片序列
- 中文字体：内置 Noto Sans SC，避免浏览器端缺字

## 已知限制

- 网页版依赖 WebGL，低端设备帧率可能偏低
- 网页版不支持视频播放（已用图片序列替代）
- 移动端可运行，但触屏操作未适配
