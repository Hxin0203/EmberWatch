# 六个参考工程如何用在灰松前哨

核验日期 2026-11-30。下文记录原任务书指定的六项上游参考，链接尽量固定到已读版本。另有一份研究沿着用户提供的六个本地工程追踪建塔、交互、动作和音频，列出了已接入前哨的文件及许可；其中 Oxben 的 TowerDefense 在两组资料里均有对应版本。[六个本地工程的实现与复用结果](local_reference_study.md) · [素材来源](../assets/source/third_party.md)

## 1　AidanxCannon · Godot Survival Prototype

`Player3D.tscn` 将移动体、碰撞、交互区和显示模型的 MeshPivot 分开。`World3D.tscn` 将玩家、敌人、资源点和导航区域分组。`Enemy3D.gd` 用行为状态驱动追逐、攻击、受击和死亡，并单独持有 AnimationPlayer。守灯人和猎魇都可以换显示模型，同时沿用前哨已有的 XZ 通行与伤害计算。[玩家场景](https://github.com/AidanxCannon/godot-survival-prototype/blob/b1dd2ccb672aeaa53d91b049704be097fbca702b/godot_project/scenes/Player3D.tscn) · [世界节点](https://github.com/AidanxCannon/godot-survival-prototype/blob/b1dd2ccb672aeaa53d91b049704be097fbca702b/godot_project/scenes/World3D.tscn) · [敌人状态](https://github.com/AidanxCannon/godot-survival-prototype/blob/b1dd2ccb672aeaa53d91b049704be097fbca702b/godot_project/scripts/enemies/Enemy3D.gd)

`export_to_godot.py` 按集合整理输出、逐个选取对象写 GLB；它的静态预设明确关闭动画与蒙皮，适合参考树、石块和建筑的导出组织。角色需另设可变形骨与动作导出，并在 Godot 重新检查。名为 `validate_imports.py` 的脚本实际检查 Python 生成器注册表，不能据此判断角色已经能在引擎播放。仓库根目录未见许可证，README 另说明第三方 Mixamo 动作需自行取得。[静态导出预设](https://github.com/AidanxCannon/godot-survival-prototype/blob/b1dd2ccb672aeaa53d91b049704be097fbca702b/godot_project/blender_pipeline/export_to_godot.py) · [核验脚本](https://github.com/AidanxCannon/godot-survival-prototype/blob/b1dd2ccb672aeaa53d91b049704be097fbca702b/godot_project/blender_pipeline/validate_imports.py) · [素材说明](https://github.com/AidanxCannon/godot-survival-prototype/blob/b1dd2ccb672aeaa53d91b049704be097fbca702b/README.md)

## 2　oxben · TowerDefense

`assets/bomber.blend` 与 `assets/bomber.xcf` 保留三维源稿和分层图像。`TowerDefense/tower-a.tscn` 在游戏内使用 16 列、3 行的 Sprite2D 图集，同一个场景另挂索敌范围；`rotate_turret` 按方位取列、按等级取行。它示范了可编辑源文件与运行资源分工。前哨可以沿用这种文件组织，但屋檐下面的斜撑、角色侧脸要交给真实网格，才能随三套镜头产生对应的遮挡。[Blender 源稿](https://github.com/oxben/TowerDefense/blob/aad43ed303639e8c4c3f85f9a08277cbf638dfb9/assets/bomber.blend) · [分层原图](https://github.com/oxben/TowerDefense/blob/aad43ed303639e8c4c3f85f9a08277cbf638dfb9/assets/bomber.xcf) · [箭塔场景](https://github.com/oxben/TowerDefense/blob/aad43ed303639e8c4c3f85f9a08277cbf638dfb9/TowerDefense/tower-a.tscn) · [炮塔转向](https://github.com/oxben/TowerDefense/blob/aad43ed303639e8c4c3f85f9a08277cbf638dfb9/TowerDefense/tower-a.gd)

代码为 MIT，图形素材为 CC BY-SA 4.0。研究中没有把图集、原画或模型引入前哨。[代码和图形的授权分界](https://github.com/oxben/TowerDefense/blob/aad43ed303639e8c4c3f85f9a08277cbf638dfb9/LICENSE.md)

## 3　Godot 官方 · misc/2.5d

`node_25d.gd` 用三维子节点的空间位置与基向量算出二维坐标；`y_sort_25d.gd` 按深度排序并分配 z_index。`assets/player/player_25d.tscn` 把运动与显示组合到示例角色。视图变化而空间坐标仍可验证，这一点直接用于前哨的镜头拾取测试。前哨的实体使用 Camera3D、深度缓冲和局部遮挡淡出；把该演示的排序器装到整座 3D 森林会丢掉枝叶前后交叠的体积关系。[坐标投影](https://github.com/godotengine/godot-demo-projects/blob/281a99f02178db944bcddef39aa694e3bfbe354a/misc/2.5d/addons/node25d/node_25d.gd) · [深度排序](https://github.com/godotengine/godot-demo-projects/blob/281a99f02178db944bcddef39aa694e3bfbe354a/misc/2.5d/addons/node25d/y_sort_25d.gd) · [示例角色](https://github.com/godotengine/godot-demo-projects/blob/281a99f02178db944bcddef39aa694e3bfbe354a/misc/2.5d/assets/player/player_25d.tscn)

仓库代码为 MIT，此示例单列音乐 `mr_mrs_robot.ogg` 的 CC BY 署名要求。[仓库许可](https://github.com/godotengine/godot-demo-projects/blob/281a99f02178db944bcddef39aa694e3bfbe354a/LICENSE.md) · [示例说明与音乐署名](https://github.com/godotengine/godot-demo-projects/blob/281a99f02178db944bcddef39aa694e3bfbe354a/misc/2.5d/README.md)

## 4　Chilyer Studios · Blender Character Pipeline

指定仓库在本次 GitHub 接口核验中返回 HTTP 404。仍可从搜索索引读取作者发布的工序文件 `docs/body-topo-recipe.md` 的正文片段：贴身衣物取自独立的身体网格副本，继承关节权重，清理中线与边缘后再检查厚度和弯曲。作者对 `examples/football_uniform/build.py` 的说明还给出了从基础人台、服装到 GLB 的完整实例。当前提交号、脚本全文和导出产物未能从原仓库复验。[工序文件](https://github.com/ChilyerStudiosLLC/blender-character-pipeline/blob/main/docs/body-topo-recipe.md) · [示例脚本路径](https://github.com/ChilyerStudiosLLC/blender-character-pipeline/blob/main/examples/football_uniform/build.py) · [作者的项目说明](https://github.com/ChilyerStudiosLLC/blender-character-pipeline/blob/main/README.md)

守灯人的皮革内甲可以从身体拓扑取得连续的肩、肘权重。兜帽开口、披风下摆与带提环的灯具需要按剪影另做。依次看灰模黑影、材质明度和抬臂动作，再投入后续细节。作者的说明标注工程为 MIT、外部基础模型另有许可；本轮没有取得或使用该仓库的模型。该资料聚焦 Blender 制作，游戏中的镜头遮挡与战斗状态由前哨自行验证。[安装与外部资产说明](https://github.com/ChilyerStudiosLLC/blender-character-pipeline/blob/main/SETUP.md)

## 5　GDQuest · Godot 3D Mannequin

角色模型作为独立 GLB，`Player.gd` 分别持有相机、角色皮肤和状态机。`States/Move.gd` 负责速度与平滑转身，`Mannequiny.gd` 用 AnimationTree 的 travel、条件与地面混合参数表现站立、移动、空中和着地。可迁移的接口是“运动状态 → 表现参数”：前哨把实际水平速度、受击和冲刺相位传给皮肤，固定步长模拟继续拥有位移。该工程的 KinematicBody、Spatial 和相机相对方向输入属于其 Godot 3 角色控制；在前哨切换俯角时，WASD 仍对应同一组世界方向。[角色 GLB](https://github.com/gdquest-demos/godot-3d-mannequin/blob/d48a4fdb49a3930f38cdbeb854cf5be3ae4b6b2a/godot/assets/3d/mannequiny/mannequiny-0.3.0.glb) · [移动与转向](https://github.com/gdquest-demos/godot-3d-mannequin/blob/d48a4fdb49a3930f38cdbeb854cf5be3ae4b6b2a/godot/src/Player/States/Move.gd) · [动画状态切换](https://github.com/gdquest-demos/godot-3d-mannequin/blob/d48a4fdb49a3930f38cdbeb854cf5be3ae4b6b2a/godot/src/Player/Mannequiny.gd)

此示例适合研究运动与动画分工，其优先级不包括前哨的屋顶和树冠遮挡。LICENSE 将源码列为 MIT、美术资产列为 CC BY 4.0，并给出 GDQuest 与贡献者的署名方式。[授权说明](https://github.com/gdquest-demos/godot-3d-mannequin/blob/d48a4fdb49a3930f38cdbeb854cf5be3ae4b6b2a/LICENSE)

## 6　Godot 官方 · 3d/sprites

`scripts/player.gd` 在 XZ 上移动并让 AnimatedSprite3D 播放对应方向的帧，帧表单独放在 `player/player_frames.tres`。`paper.gdshader` 使用双面绘制与透明深度预处理，纹理 alpha 决定纸片边缘。可在低角度下试验余烬、落叶和尾尖雾粒穿过树冠时的边缘；需要从侧面绕看的背鬃、口鼻、眼眶仍由有厚度的网格承担。示例使用 Forward+，前哨验收使用 GL Compatibility，任何移植的效果都要在实际渲染器上观察。[显示控制](https://github.com/godotengine/godot-demo-projects/blob/281a99f02178db944bcddef39aa694e3bfbe354a/3d/sprites/scripts/player.gd) · [动画帧表](https://github.com/godotengine/godot-demo-projects/blob/281a99f02178db944bcddef39aa694e3bfbe354a/3d/sprites/player/player_frames.tres) · [纸片深度与边缘](https://github.com/godotengine/godot-demo-projects/blob/281a99f02178db944bcddef39aa694e3bfbe354a/3d/sprites/shaders/paper.gdshader)

代码为 MIT。示例的棋盘纹理标为 Kenney / CC0，八方向人物纹理标为 AxulArt / CC BY 4.0，均有独立许可文件。[棋盘纹理许可](https://github.com/godotengine/godot-demo-projects/blob/281a99f02178db944bcddef39aa694e3bfbe354a/3d/sprites/textures/checker.LICENSE.md) · [人物图集许可](https://github.com/godotengine/godot-demo-projects/blob/281a99f02178db944bcddef39aa694e3bfbe354a/3d/sprites/textures/small_8_direction_characters.LICENSE.md)
