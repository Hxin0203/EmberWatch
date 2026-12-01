# 灰松前哨 · 镜头与角色制作评审

**建议以 B（42°）进入第一名角色的灰模试拍。** 当前 Godot 场景里，这个角度能同时看到提灯、长矛、箭塔的承重斜撑，以及从北面接近的敌群。最近的两只雾影在核心旁仍叠成一团，最远一只的尾尖切到了画面上缘。角色剪影和敌群间距要留到新模型同屏时再验收。

![50°、42°、35° 实机全景，并列守灯人与箭塔的原尺寸局部](../output/camera/compare_contact_sheet.png)

## 同场景的三种取舍

| 向下俯角 | 守灯人投影外框 | 画面中部可见地面纵深 | 进入视锥的敌人 | 实机观察 |
|---|---:|---:|---:|---|
| [A · 50° 原图](../output/camera/preset_50.png) | 109 × 190 px | 15.14 m | 4 / 5 | 核心台阶和箭塔屋顶最容易看清，最远的敌人移出了画面 |
| [B · 42° 原图](../output/camera/preset_42.png) | 109 × 188 px | 17.89 m | 5 / 5 | 屋檐下的横梁和英雄手里的灯都可读，右上方能看到来敌的头和前爪 |
| [C · 35° 原图](../output/camera/preset_35.png) | 110 × 182 px | 21.89 m | 5 / 5 | 北路延伸最远，箭塔立面最突出；树冠、塔和后排会在屏幕纵向挤到一起 |

三张均为主场景 `outpost.tscn` 的 1920 × 1080 帧缓冲。种子 1947，首夜推进 468 个固定步（7.8 s），冻结英雄位置 (3.8, −2.8)、朝向、敌人和灯光后依次曝光。只有镜头俯角随预设改变，遮挡辅助按各自视线重新结算。全景保留 HUD，对照图的中、右列是原帧裁切。另在 2560 × 1440 验证了构图与网格拾取。[B · 1440p 原图](../output/camera/preset_42_1440.png)

俯角按镜头光轴相对水平面实测。三套均使用透视、35° FOV、40° 横摆、26 m 视距，跟随人物地面 XZ，阻尼时间常数 0.20 s。瞄准点向远方偏 2.2 m、高 0.55 m。表中纵深为中央竖线从画面高度 16% 到 82% 与地面的两交点间距；人物外框含装备。敌人数按身体采样点进入视锥计，重叠的敌人各自计数。[相机实现](https://github.com/Hxin0203/EmberWatch/blob/3b908c16cbb9755af2f9ee2bd800b9a90e09f2d6/godot/outpost_camera.gd) · [拍摄与计量脚本](../godot/tests/camera_review.gd)

## 在树后移动与点击营地

守灯人走到箭塔后，遮住身体的屋瓦逐步淡出，外围屋面仍保留方向感。走到松树后，遮住人的树冠变淡。对照图左半关闭辅助，右半开启。该机位命中箭塔的 65 个网格件、松树的 5 件；重型敌人与首领移出树后也验证了材质恢复。白昼原图中祭坛名称会被松冠挡住。接入 Bubble 描边后，走进交互距离，祭坛轮廓亮起、名称穿过枝叶，E 键提示显示同一目标；耗尽后恢复正常深度。远处目标的视线仍需在新林地构图中预留。[箭塔前后](../output/camera/occlusion_tower.png) · [松树前后](../output/camera/occlusion_pine.png) · [走近祭坛](../output/camera/focus_altar.png)

网格测试在正式场景中开始游戏、进入备战、选箭塔、按 V 换角度，并在目标格靠近边界处点击。测试视口与游戏窗口同尺寸、同缩放，键鼠事件经过 Godot 的 HUD 和游戏输入分发。两档分辨率各连续运行三轮，每轮三个角度都在 (2, −2) 落下 2 × 2 箭塔，只扣一次资源，核心占地拒建。切换镜头前后英雄 XZ 一致。可建预览显示 10 m 射程，落成后把鼠标移到占地另一格再升级，显示 11 m。七夜模拟结束时核心生命 210、击退 116。[输入回归](../godot/tests/camera_placement.gd) · [射程实机图](../output/camera/build_coverage.png) · [本轮日志](../output/camera/reference_checks.log)

## 光线和性能基线

42° 下，白天可看见过河的木桥和营地开口，黄昏有清晰的回营范围，夜间的核心火光能从蓝灰地面上分出层次。白天屋瓦和火盆仍偏亮；角色表面主要是常量材质，右侧树林仍有明显叠锥形。这些画面保留为重制前基线。[白昼](../output/camera/lighting_day.png) · [黄昏](../output/camera/lighting_dusk.png) · [夜晚](../output/camera/preset_42.png)

| 实际分辨率 | 帧样本 | 平均 FPS | 帧时中位数 | P95 帧时 | 末帧绘制调用 |
|---|---:|---:|---:|---:|---:|
| [1920 × 1080](../output/camera/run_1080.json) | 1,297 | 432.2 | 2.24 ms | 2.89 ms | 1,891 |
| [2560 × 1440](../output/camera/run_1440.json) | 1,119 | 373.0 | 2.55 ms | 3.97 ms | 1,886 |

Windows 10、i5-12600KF、RTX 4060，Godot 4.7.2 GL Compatibility，关闭垂直同步。先恢复首夜模拟，预热 45 帧，再用实际渲染帧间隔采样至少 3 s。两组记录都通过本轮断言。这是现有场景的短采样；正式蒙皮、手绘贴图、新林地和高密度敌潮要重新测量。

上表与三张原始评审图同批采集。接入探索点和射程反馈后的复测中，1080p 的 P95 为 4.41 ms（998 帧），1440p 为 5.58 ms（874 帧）。两次复测的角色投影、敌人坐标、视锥计数与原记录逐项相符。启动导出的 Windows 单文件也已核对内嵌着色器、两段 Ogg、镜头预设与箭塔半径。[复测数据与试玩包 SHA-256](../output/camera/reference_checks.log)

## 已交付与待验收

- 桌面美术规范、现有网格/材质/动画审计、六个参考项目研究、七组制作工具与本机执行状态均已记录。[美术规范](../ART_BIBLE.md) · [美术审计](current_art_audit.md) · [参考研究](reference_study.md) · [工具链](toolchain_status.md) · [制作工具评估](skill_audit.md)
- 从六个本地示例中，已将交互描边和两段 CC0 声音接入试玩，提取了可编辑的三段守灯人步态参考。两份角色制作单给出四视图、比例、材质、骨架、六段动作和实机接入方式。角色正式四视图、带蒙皮的新 GLB、动作演示及约 30 × 30 m 的灰松森林样板留待镜头验收后制作。[本地工程实现与复用研究](local_reference_study.md) · [守灯人](../assets/source/keeper/brief.md) · [灰雾猎魇](../assets/source/mist_hunter/brief.md)
- 本机可直接运行 `godot/build/Emberwatch-CameraReview.exe`，Enter 开始，V 依次切换 42° → 35° → 50°。该文件已用独立进程在 RTX 4060 上启动。分支包含可复建源码、脚本和原始验收图，本地 EXE 置于忽略的构建目录。

## 复现

从仓库根目录执行。将 `$godot` 指向本机 Godot 4.7.2 控制台程序。生成画面的命令需使用真实图形窗口，重新拍摄会写入 `output/camera/` 的同名文件。Windows 导出需要对应版本的导出模板。

```powershell
$godot = (Get-Command godot).Source  # 或指定本机 Godot 控制台 EXE 的完整路径
& $godot --headless --editor --path godot --import
& $godot --headless --path godot --script res://tests/run_checks.gd
& $godot --path godot --audio-driver Dummy --script res://tests/camera_placement.gd
& $godot --path godot --audio-driver Dummy --script res://tests/camera_placement.gd -- --1440
& $godot --path godot --disable-vsync --script res://tests/camera_review.gd
& $godot --path godot --disable-vsync --script res://tests/camera_review.gd -- --1440
python scripts/camera-sheet.py
New-Item -ItemType Directory -Force godot/build | Out-Null
& $godot --headless --path godot --export-release 'Windows Desktop' build/Emberwatch-CameraReview.exe
```

合成对照图需要 Python 与 Pillow；三张原始视角图均由 Godot 直接生成。镜头选定后的制作顺序与文件位置见交接页。[下一阶段交接](../CODEX_HANDOFF.md)
