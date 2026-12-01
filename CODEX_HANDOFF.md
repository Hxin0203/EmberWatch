# 灰松前哨 · 桌面试玩交接

在 Windows 上运行 `godot/build/Emberwatch.exe`，按 Enter 开始。工程入口是 `godot/outpost.tscn`。键鼠回归、截图和性能采样从这个场景进入。

**控制代码。** [离线审查文件夹](00_控制脚本_可直接复制/) 中有可直接拖给审查者的 GDScript 副本。正式玩家脚本是 [player.gd](godot/player.gd)，镜头脚本是 [camera_rig.gd](godot/camera_rig.gd)。[outpost.gd](godot/outpost.gd) 分发键鼠输入、驱动固定步模拟和表现，[run_state.gd](godot/run_state.gd) 持有角色地面位置、碰撞、战斗与建造状态。

**现场复查。** 开局向右走再向下走，按 V 切到斜视后重复。到采集点按 E 并等待环走完，离开范围可中断。回营按 2 预览箭塔，在占地边缘落塔，按 Esc 退出放置。夜战中观察四类敌人的剪影、受击闪烁和烬囊爆发。四张实机图及日志存于 [output/field_review](output/field_review/)。

## 本轮实测

- 三套镜头分别在人物居中、镜头追赶时测试 WASD。24 组屏幕位移的最大角误差为 0.0003°，18 个位于相邻物理步之间的采样帧都在前进。两档分辨率下，三套镜头均将箭塔放在预期格 (2, −2)。[方向与插值](output/field_review/screen_movement.log) · [1080p 建造](output/field_review/placement_1080.log) · [1440p 建造](output/field_review/placement_1440.log)
- RTX 4060、Godot 4.7.2、60 Hz 物理步、VSync 开启。1080p 的四张验收帧分别为白昼 73、黄昏 71、夜战 70、边界 58 次绘制调用。夜战连续采样峰值 82 次，P95 帧间隔 10.08 ms。第七夜压力场景开场有 30 个敌人同时入镜、9 座工事，采样峰值 149 次。[1080p 渲染记录](output/field_review/render_1080.json)
- Windows 单文件 `godot/build/Emberwatch.exe` 已独立启动。将这个 EXE 的内嵌 PCK 提取到独立目录，用同版本 Godot 载入后复测，1440p 夜战峰值 82 次、第七夜压力场景峰值 149 次。七夜玩法断言全部通过，测试策略以核心生命 210、击杀 116 通关。EXE 大小为 110,032,464 字节，SHA-256 为 `894313437835bbf27d641cbde8710bb60f448a57f2d9aa417748a7c15c9685a3`。[导出包复测与校验值](output/field_review/render_1440_export.json)

[当前视觉规范](ART_BIBLE.md) · [六个本地参考工程](docs/local_reference_study.md) · [重构前的实机基线](output/camera/reference_checks.log) · [上一轮镜头交接](docs/camera_handoff_archive.md)
