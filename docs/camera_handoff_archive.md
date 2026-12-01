# Emberwatch · 桌面视觉评审交接

**2026-11-30 · `art/visual-upgrade-01` · 基线 `da10f29`**

当前验收项是灰松前哨的三套镜头、遮挡与建造手感。42° 为打开游戏时的候选值，按 V 可切到 35°、50°，再回到 42°。请从本机 `godot/build/Emberwatch-CameraReview.exe` 或 Godot 主场景进入；仓库内保存了相同战斗状态的实机图。[镜头评审与复现命令](visual_upgrade_report.md) · [三视角对照](../output/camera/compare_contact_sheet.png)

## 当前状态

| 内容 | 现状 |
|---|---|
| 可玩桌面游戏 | `godot/project.godot` → `outpost.tscn`。七夜章节在无渲染模拟中跑通；评审 EXE 用独立进程完成启动检查 |
| 镜头与输入 | 三套透视镜头，工事和松树按视线局部淡出。1080p、1440p 均检查了核心拒建、2 × 2 箭塔四格占地、另一格悬停和升级后射程 |
| 美术 | 已采用用户的桌面绘本规范。现有英雄为刚性部件，普通怪为 Sprite3D，树木仍是叠层锥冠。当前图用于镜头取舍和重制前对照 |
| 角色 | 两份制作单已写完。制作目录已有 Bubble 的 19 骨骼、三动作 Blender 步态参考库。守灯人与猎魇的四面概念图、正式蒙皮、实机动作片和新森林样板待制作 |
| 浏览器原型 | 根目录 Three.js / Vite 工程仍可独立构建。原型的像素图集与验收记录在 `art/`、`public/` 与 `output/playwright/` |

## 镜头确认后怎么接手

1. **守灯人。** 按四视图制作单先定灯、手、兜帽和斗篷负形。用同一镜头查看灰模，再做 UV、分层纹理、骨架与六段动作。复测空载跑动、负重减速、顶墙、冲刺和同次攻击的接触帧。[守灯人制作单](../assets/source/keeper/brief.md)
2. **灰雾猎魇。** 先补齐侧背两面的肩胯、四肢与 S 尾结构。验证低伏静姿和四足接触顺序，再画鬃毛笔触、绑定、接入受击与死亡，与守灯人同框复核尺寸。[猎魇制作单](../assets/source/mist_hunter/brief.md)
3. **约 30 × 30 m 的灰松森林。** 选营地到西侧木桥的样板。前景以局部枝根和灌木框景，中景留核心、箭塔和来敌路径，远景以跨河林带分层。地表混合苔、土、碎石与针叶，四种树型各做三种剪影。先从一条交战路线验光，检查高树后方的敌人和资源标记，再做变体。
4. 把二者放进同一小场景，录实际动作、桥上移动、绕塔与穿林过程。在白天/黄昏/夜晚、1080p/1440p 下留原帧，并用满敌数重新记录帧时。当前等待镜头与方案验收，再进入上述正式制作。

## 六个本地工程已用到哪里

在 Godot 打开 `outpost.tscn`，可选中 FieldCamera 在检查器里调镜头。游戏中走近祭坛能看到金色轮廓和名称，按 E 作用于同一目标。备战时按 2 可看箭塔 10 m 射程，落塔后退出建造，在任一占地格按 U 升级可看 11 m 射程。建造与入库各有一段 Kenney 确认音。[本地工程逐项研究](local_reference_study.md) · [第三方文件及授权](../assets/source/third_party.md)

守灯人灰模可用 Blender 打开动作库，比较 Idle、Walk、Run 的支撑相位。骨盆和左右大腿各有根骨，重定向时要按新角色的髋高、步幅和持灯姿势校正。[步态参考库](../assets/source/keeper/bubble_locomotion.blend) · [键鼠、范围与遮挡复测日志](../output/camera/reference_checks.log)

## 源资产去向

- **概念参考和来源**放 `assets/source/`。两份现有制作单已包含目标视角和待用提示词。下一阶段生成件置于 `assets/source/generated/<asset>/`；随件登记日期、原图、提示词、模型/工作流、可获得的种子、引用与授权。服务未返回的字段标为“未提供”。
- **可编辑母稿**按资产归类。守灯人与猎魇的 Blender 文件分别放 `assets/characters/` 和 `assets/enemies/`，树、桥和工事分别放 `assets/environment/` 与 `assets/buildings/`，Krita 分层材质放 `assets/materials/<asset>/`。使用带版本的新文件名。
- **运行用导出件**放在 Godot 的 `res://assets/` 相应子目录，提交 GLB、贴图和导入配置。骨骼动作留在 Blender Action 中并随 GLB 导出，Godot 的 AnimationTree 在外层场景维护。以现有 `keeper.glb`、`watchtower.glb` 与 `shade.png` 的校验值追踪重制前基线。[资产清单与校验值](visual_upgrade_audit.md)

[现有美术审计](current_art_audit.md) · [工具链](toolchain_status.md) · [参考工程与许可](reference_study.md) · [制作工具评估](skill_audit.md) · [桌面美术规范](art_bible_storybook_archive.md)
