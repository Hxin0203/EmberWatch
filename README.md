# 烬灯守望 · 灰松前哨

## Windows 试玩版（Godot）

守住灰松前哨的七个夜晚。白天探查资源点和遗迹，将物资带回营地。带回的样本会在黄昏触发三选一赐福。入夜前按敌潮预告布防，入夜后操控守望者和工事一起作战。第 4、7 夜有首领。结算后会保存累计灰烬。

- 本地试玩包为 **`godot/build/Emberwatch.exe`**。按 Enter 开始，默认正北向下 42°。按 V 切换到 35°、50° 斜视，再回到正北。也可在 Godot 4.7.2 中打开 `godot/project.godot` 后按 F5 运行。
- WASD 或方向键移动，Shift 冲刺，E 在资源点采集或在营地入库。F 提前结束探索或开始夜战。夜战时用空格或鼠标左键攻击。
- `1`–`6` 选建筑，左键落成。可建位置会显示工事的射程或共鸣半径。右键退出放置后，将鼠标移到工事上可查范围，U 升级，X 拆除。Esc 退出放置或暂停。
- [最新四张实机图和性能数据](output/field_review/) · [可直接复制的控制脚本](00_控制脚本_可直接复制/) · [制作交接](CODEX_HANDOFF.md)
- [六个本地参考工程的实现与取舍](docs/local_reference_study.md) · [已复用素材与授权](assets/source/third_party.md)

在 `godot/` 目录运行以下命令。将 `godot` 替换成 Godot 控制台可执行文件的路径，并在导出前安装同版本的 Windows 导出模板。实机验证需要图形窗口。

```powershell
godot --headless --editor --path . --import
godot --headless --path . --script res://tests/run_checks.gd
godot --path . --audio-driver Dummy --script res://tests/camera_placement.gd
godot --path . --audio-driver Dummy --script res://tests/screen_movement.gd
godot --path . --audio-driver Dummy --script res://tests/quality_review.gd
New-Item -ItemType Directory -Force build | Out-Null
godot --headless --path . --export-release 'Windows Desktop' build/Emberwatch.exe
```

当前角色为全 3D。曾用于雾影的平面图和早期模型保存在源工程供历史对照。工事的 Blender 制作入口为 `godot/tools/build_models.py`。

## 浏览器原型（Milestone 0.5）

Milestone 0.5 是可自由巡行和营造的 HD-2D 前哨。用支持 WebGL 2 的桌面浏览器打开 dist/Emberwatch.html 即可离线试玩。每次打开会重新载入初始营地。

### 操作
- WASD 或方向键移动。触屏使用方向按钮。
- T 或底部天光按钮切换白昼、黄昏和黑夜。Esc 暂停巡行。
- B 或「营造」打开建造栏。1 选木石城墙，2 选哨兵箭塔，3 选炽焰塔，4 选营帐兵营。
- 移动鼠标预览占地，绿色表示可落成，红色时建造栏显示原因。左键落成。触屏先点选，再点同一格落成。
- X 拆除指向的建筑；核心固定。右键、Esc 或 B 结束建造。
- 在相邻的三格摆成 L 型即可看到城墙横梁与转角柱随连接变化。走到哨兵箭塔背后可看到守灯人的暖金轮廓。

### 开发与交付
使用 Node.js 22.12+ 和 npm。首次运行 npm ci，然后 npm run dev。npm run build 做 TypeScript 检查、生成站点，并将像素素材内嵌到可双击的独立 HTML。验收图位于 output/playwright/。生成入口为 npm run assets:generate，加工已有源图用 npm run assets:process。[浏览器原型资产规范](docs/web_art_bible.md)

本阶段可自由试建；资源经济、敌潮和祝福属于下一阶段。
