# 烬灯守望 · 灰松前哨

## Windows 试玩版（Godot）

守住灰松前哨的七个夜晚。白天探查资源点和遗迹，将物资带回营地。带回的样本会在黄昏触发三选一赐福。入夜前按敌潮预告布防，入夜后操控守望者和工事一起作战。第 4、7 夜有首领。结算后会保存累计灰烬。

- 双击 `godot/build/Emberwatch.exe`，按 Enter 开始。也可在 Godot 4.7.2 中打开 `godot/project.godot` 后按 F5 运行。
- WASD 或方向键移动，Shift 冲刺，E 在资源点采集或在营地入库。F 提前结束探索或开始夜战。夜战时用空格或鼠标左键攻击。
- `1`–`6` 选建筑，左键落成，U 升级，X 拆除。右键取消放置，Esc 暂停。

在 `godot/` 目录运行以下命令。将 `godot` 替换成 Godot 控制台可执行文件的路径，并在导出前安装同版本的 Windows 导出模板。EXE 与实机截图保存在本地 `build/` 目录。

```powershell
godot --headless --editor --path . --import
godot --headless --path . --script res://tests/run_checks.gd
godot --path . --script res://tests/capture.gd
New-Item -ItemType Directory -Force build | Out-Null
godot --headless --path . --export-release 'Windows Desktop' build/Emberwatch.exe
```

`godot/assets/shade.png` 的雾影小怪由内置 ImageGen 生成。`keeper.glb` 和 `watchtower.glb` 可用 `godot/tools/build_models.py` 在 Blender 中重新生成。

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
使用 Node.js 22.12+ 和 npm。首次运行 npm ci，然后 npm run dev。npm run build 做 TypeScript 检查、生成站点，并将像素素材内嵌到可双击的独立 HTML。验收图位于 output/playwright/。资产规范见 ART_BIBLE.md，生成入口为 npm run assets:generate，加工已有源图用 npm run assets:process。

本阶段可自由试建；资源经济、敌潮和祝福属于下一阶段。
