# 灰松前哨美术工具链实测

2026-11-30，Windows 桌面工作站。Godot 工程入口是 `godot/project.godot`；根目录的 Vite / Three.js 工程另行构建。

| 工具 | 本机入口与版本 | 实际验证 |
|---|---|---|
| Godot | `D:/Program Files/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe`，4.7.2 stable，修订 `ed1daf0bf` | GL Compatibility 窗口使用 RTX 4060。主场景跑过两档分辨率的键鼠测试；无图形模拟跑完七夜。本机有同版 Windows x86-64 debug 和 release 模板。 |
| Blender | `D:/Program Files/Blender/blender.exe`，5.3.0 | 后台将原有守灯人 GLB 导入空场景，25 个网格均有 UV。另存临时 GLB，由空 Godot 工程重新导入并实例化，仍得到 25 个 MeshInstance3D。新提取的 Bubble 动作库经独立 Blender 进程重开，三段动作与源文件逐帧对过。 |
| Krita | `D:/Program Files/Krita/Krita (x64)/bin/krita.exe`，5.3.5，修订 `1706bc8` | 在临时目录将 24 × 16 色样从 PNG 导出成原生 KRA，再用第二次调用打开 KRA 导出 PNG。已检查 KRA 内的 `maindoc.xml`、输出尺寸和色样像素。 |
| 图像与截图 | Python 3.13.3，Pillow 12.3.0 | 三张 1080p 原帧均能解码。对照页由原帧裁切合成，游戏画面由 Godot 窗口读取。 |
| 历史网页原型 | `npm.cmd run build` | TypeScript 和 Vite 构建通过，离线 HTML 内嵌 54 张 PNG。 |

### 生图入口

本会话提供内置 ImageGen。网页原型原图的来源记录标明曾使用该入口，并保留原图校验值。本轮两份角色制作单已备好四视图提示词，尚未提交新一轮生成。正式角色的设定图和贴图将在镜头评审后制作。[旧原图来源](../art/sources/provenance.json) · [守灯人制作单](../assets/source/keeper/brief.md) · [猎魇制作单](../assets/source/mist_hunter/brief.md)

独立运行仓库脚本时，当前进程中的 `OPENAI_API_KEY`、`FAL_KEY`、`EMBERWATCH_IMAGE_CLI` 和 `OPENROUTER_API_KEY` 均未设置，仓库根目录没有 `.env`。`COMFYUI_URL`、`COMFYUI_PATH` 未设置，本机默认端口 8188 的 `/system_stats` 未返回可识别服务。这些结果只覆盖上述入口。检查仅记录配置是否存在。

### 制作交接

设定、原图、生成参数和第三方来源留在 `assets/source/`。可编辑模型按 `assets/characters/`、`assets/enemies/`、`assets/environment/`、`assets/buildings/` 归档；分层材质归入 `assets/materials/`。Godot 导出的运行包只取 `godot/` 下的资源。当前可复用的骨架和步态库保存在制作端，运行时直接使用了交互描边与两段声音。[复用清单](../assets/source/third_party.md) · [实机验收与启动命令](visual_upgrade_report.md)
