# 六个本地 Godot 工程怎样用到 Emberwatch

2026-11-30，灰松前哨桌面版。最有价值的源资产是 Bubble 的人形骨架和三段步态；最值得采用的建造做法，是让预览和实战读取同一个半径。两项都已落到工程。以下源路径相对于用户提供的 `Example Project/<工程名>/`。本地快照没有 Git 历史，直接使用的文件另有原始校验值。[素材与授权清单](../assets/source/third_party.md)

| 工程 | 查到的可复用部分 | 前哨的取舍 |
|---|---|---|
| Tower-Defense-main | 3D 相机场景、地面拾取、独立炮塔场景、难度曲线 | 相机成为主场景里可编辑的节点。保留前哨的多格建造与自由来敌路线。 |
| TowerDefense-master | 可编辑美术源稿、按关卡载入的波次、按选中炮塔显示射程 | 分开保存制作源和运行资源；悬停已建工事可查实际射程。 |
| bubble-main | 可单独使用的描边着色器、已蒙皮 GLB 与动作、交互焦点 | 原样接入描边；提取动作库；用同一个交互目标驱动标签、描边和按键提示。 |
| ForgeSurvivor-main | 敌人数据查询、生成与波次分工、信号驱动表现 | 由模拟层统一提供建筑半径。借鉴生成器与显示体的分工，保留现有七夜节奏。 |
| my-tower-defense-main | 多格占地、资源支付顺序、目录测试、固定条件的资产预览 | 按仅供查看的许可研究；用前哨自己的占地规则写边界测试。 |
| rougelike-td-main | 实时射程预览、独立音频、开发截图入口 | 原样采用两段 Kenney 音效；限声音并发；复测可输出到独立目录。 |

## Tower-Defense-main · 相机、地面与建塔

`Scenes/world.tscn` 将 `camera_3d.tscn`、GridMap、Road、Turret_Manager 与 HUD 接在同一个世界中。沿着一次点击看，`Script/camera_3d.gd` 将鼠标转换成局部射线，强制更新 RayCast3D，仅在命中 GridMap 时检查地面层和上方空格。随后由 `Turret_Manager.gd` 实例化预制炮塔。沿着一次开火看，`turret.gd` 从 PathFollow3D 中选择射程内沿路径进度最靠前的敌人，炮管跟随目标，Timer 控制发射。刷怪的生命与间隔来自 `diff.gd` 对两条 Curve 的采样；停止生成和场上清空分别判断。

前哨现在能在 Godot 的 `Outpost/FieldCamera` 上调整视距、横摆、跟随时间、瞄准高度和默认预设，再从同一主场景进游戏对照。前哨的河岸、2 × 2 占地、英雄避让和扣费都由已有模拟判断，三套镜头共用“屏幕 → 地面 XZ → 地格”。如果把示例里 HUD 扣金币、GridMap 换格的逻辑搬过来，同一次建造就会有两个状态来源。其 146 个 GLB 经检查均无蒙皮与动画，可供模块尺寸和工事分件研究。根目录附 DlegendZ 的 MIT 声明，此次借鉴场景组织。[前哨主场景](../godot/outpost.tscn) · [镜头脚本](../godot/outpost_camera.gd)

## TowerDefense-master · 从制作母稿到塔的覆盖范围

`TowerDefense/splash.gd` 启动关卡，`game.gd` 按关卡名分别载入场景和波次 JSON。每个刷怪项记录敌人类型、间隔与路径名。基地通过 `tower-base.gd` 打开购买或升级面板，只有选中塔才显示按 `fire_range` 缩放的 FireRange；`tower-a.gd` 自己持有射程和开火节奏。这个分工可以让玩家放塔前问“能盖住哪条路”，升级后再看覆盖边界如何改变。

其渲染流程也有明确的可编辑来源。用 Blender 只读打开了 `assets/bomber.blend`，内有 7 个网格、两盏灯、一台相机和一个 Action，渲染设为 48 × 48、帧 1–16。旁边有 `assets/bomber.xcf`，游戏目录另存运行图。前哨沿用源稿与运行资源的分工：骨架参考保存在制作目录；实际窗口中的工事仍是可从三个角度观察的 3D 网格。该工程源码为 MIT，图形为 CC BY-SA 4.0。本轮没有引入它的图像与模型。[制作交接](../CODEX_HANDOFF.md) · [射程实机图](../output/camera/build_coverage.png)

## bubble-main · 交互焦点、动画与死亡后的回收

`scenes/game_scene.tscn` 组合 Player、PlayerPOV、环境、交互和 UI。`scripts/interaction_system.gd` 从范围内可用对象选出一个目标，目标变化时触发 select / deselect。`interactable_outline.gd` 给选中网格加第二道材质，`shaders/outline.gdshader` 放大模型并剔除正面，得到轮廓。前哨直接使用这个小着色器，以每个网格的材质叠加层保护已有材质。E 键命中的资源点会亮起金边；只有当前目标的名称优先显示，挡在它和守灯人前面的树冠局部淡出。走开、耗尽资源或进入不能采集的阶段后恢复。[探索点场景](../godot/exploration_site.tscn) · [祭坛实机图](../output/camera/focus_altar.png)

有两种真正可检查的动作样本。`art/3d/NPC 1.glb` 有 19 个蒙皮关节；`scenes/scorpion.tscn` 为蝎形敌人把实际剪辑名绑定到待机、行走、攻击和死亡。其 GLB 有 34 个关节、4 个剪辑。`scripts/enemy.gd` 在死亡时停移动、通知击杀、播放动作，等待动作完成后延时回收。前哨后续的猎魇可沿用“先停止选敌和计分，再播完倒地”的生命周期；四足肩胯和烟尾仍需自己的动作。此处没有移入昆虫模型、导航或 GUIDE 输入插件。

### 守灯人已取得的动作参考

从 NPC 1 提取为一个可编辑 Blender 库。保留原始骨架世界变换和三个 Action，库中只有一套 Armature。重新打开文件后，按 60 Hz 对照原 GLB，逐帧比较所有关节头的世界坐标；三个剪辑的最大差值均为 0。下表是原角色尺度下的测量，足端取 `Feet.L/R` 的骨头起点。

| 原剪辑 | 时长 | 左 / 右足垂直行程 | 首尾较大足端位置差 |
|---|---:|---:|---:|
| IDLE | 2.083 s | 0 / 0 m | 0 mm |
| WALK | 0.633 s | 0.145 / 0.114 m | 2.28 mm |
| RUN | 0.983 s | 0.340 / 0.254 m | 5.81 mm |

三段的骨盆首尾水平位移均小于 0.1 mm。原骨架的骨盆和左右大腿各自是根骨；没有守灯人需要的提灯摆轴、斗篷骨链和武器挂点。建议把行走、跑步的支撑相位重定向到新骨架，用 1.80 m 角色与实机移动速度重新标定步幅，逐帧检查鞋底，最后制作持灯时的上身动作。当前三段归在制作素材中，正式角色的六段实机动作仍待验收。[打开步态库](../assets/source/keeper/bubble_locomotion.blend) · [守灯人具体制作单](../assets/source/keeper/brief.md)

## ForgeSurvivor-main · 让数据、模拟和表现各自承担一件事

`scenes/main/Main.tscn` 将角色、敌人、拾取、特效与系统分组。`scripts/core/game.gd` 订阅受伤、死亡、升级与波次信号。`scripts/systems/wave_manager.gd` 管理当前波和倒计时；`enemy_spawner.gd` 查询 `scripts/data/enemy_database.gd` 决定生成间隔、数量上限、精英和首领。`data/enemies.json` 保存曲线参数及敌人条目，数据库对缺文件、坏 JSON 和无敌人条目提供回退。游戏配置里设置的首领波是第 5、10 波，与前哨不同。

这次对照发现前哨有一处容易产生错误预览的数据：方尖碑 JSON 过去填 8，实战另算“8 + 等级”，一级效果实际是 9 m。现将表内基础值写为 9，攻击判定、光环判定和范围环均向模拟取半径。回归分别检查射程恰好命中和光环边缘的严格距离条件。当地块上有二级建筑，界面与实际算出的结果也一致。该快照未见项目级授权，沿用的是职责分工与数据核对方法。[前哨建筑数据](../godot/balance.json) · [战斗判定](../godot/run_state.gd) · [边界回归](../godot/tests/run_checks.gd)

## my-tower-defense-main · 多格建造与测试设计

`scripts/BuildingCatalog.gd` 提供建筑定义，`Placement.gd` 同时处理悬停、需求、支付和启动建设；同一帧重复点击有保护。`state/GameWorld.gd` 汇集地图范围、道路、资源、基地与占用信息。`tests/run_tests.gd` 还验证目录中的场景路径、经济上限、种子和动画时钟。`scripts/dev/SpriteStudio.gd` 在独立 SubViewport 内按种子生成变体，可停住动作比较参数。它的格子原点、建设时长与 2D 精灵生产方式和前哨各不相同。

作者 Caleb Keller 在根目录 LICENSE 中只授权查看。前哨继续使用自己的模拟和键鼠入口，以“点击 2 × 2 建筑的另一格是否仍解析到它的中心”为验收案例。测试还检查无效点击不扣资源、不发建造音，升塔后覆盖圈及时变大。对将来的森林变体，固定镜头、种子和光照后逐株看剪影，已有摄影脚本可用于这项检查。[前哨键鼠测试](../godot/tests/camera_placement.gd) · [相机拍摄脚本](../godot/tests/camera_review.gd)

## rougelike-td-main · 范围预览、反馈音和实机取证

`scripts/overlay.gd` 分别绘制正在放置的塔和已有塔的覆盖范围。现有塔读取实时数值，预览读待建塔的配置与加成。`wave_manager.gd` 将每组敌人的延迟和间隔展开为排序队列，发完时只发 all_spawned；`game.gd` 另管场上存活单位与奖励状态。`sfx.gd` 将声音文件、音量与播放实例集中管理，同类快速开火有节流。`dev_shot.gd` 开发拍摄时等到绘制结束再读帧缓冲。

前哨改用 XZ 地面上的范围环，中心来自完整占地。合法箭塔预览显示 10 m，悬停已升级箭塔显示 11 m；城墙与非法位置隐藏覆盖圈。建造和物资入库直接播放随包有 CC0 记录的两段 Kenney 声音。每类声音按需创建一个播放器，同类最多叠三声。模拟仍只报告成功的游戏事件。实机评审支持把重拍结果定向到另一个目录，便于和已提交的原帧做回归比较。该快照的声音、图像各有独立 CC0 声明，未见脚本的项目级许可证。[音频实现](../godot/outpost_audio.gd) · [声音来源](../assets/source/third_party.md) · [复测日志](../output/camera/reference_checks.log)

## 下一次值得复用的内容

1. **守灯人灰模确定时**，先用现有步态库检查肩宽、髋高和脚底接触。只有骨架与比例对得上才烘焙重定向结果，再做重心、披风与提灯修正。
2. **灰雾猎魇接入时**，给模拟的受击、死亡事件分别绑定一次表现。按 Bubble 的场景组织测试死亡后停止索敌、只结算一次、动作结束后回收。四足步序以猎魇自己的肩胯结构制作。
3. **灰松森林样板摆好时**，在同一处营地到木桥的路线切三套镜头，用现有实机摄影对照树冠、工事和远端敌人。保留 Blender/Krita 母稿，运行版只接入验收后的 GLB 与贴图。
