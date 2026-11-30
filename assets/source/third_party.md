# 灰松前哨使用的外部素材

来源为用户提供的 `Example Project/` 本地快照。下表给出原文件位置和 SHA-256，便于从同一份输入核对。已采用的素材均有对应快照的 CC0 声明。

| 作者与原文件 | 项目中的用途 | 原文件 SHA-256 |
|---|---|---|
| Wixell，`bubble-main/shaders/outline.gdshader` | [原版着色器](../../godot/assets/shaders/interactable_outline.gdshader)；探索点场景另设金色和膨胀量，交互时临时叠加 | `8b3342bdfa0bef60a05c31a60400a2c836d06efdd9853b74b03cfe78a3f05a21` |
| Wixell，`bubble-main/art/3d/NPC 1.glb` | [Blender 步态参考库](keeper/bubble_locomotion.blend)。仅保留原始骨架及三个 Action。已移除人物网格、材质、贴图与外围空节点，保留骨架世界变换，以 60 fps 工作。 | `50b6718f59853e5e68ff9606ff3a1533b88e5d5a584dbffee12e0e6f9644df07` |
| Kenney，经 `rougelike-td-main/assets/audio/place.ogg` | [建造与升级确认音](../../godot/assets/audio/place.ogg)，原样使用 | `4ac4d1cef7e936965cbf795852ca2020300b9e2ba7daa59f2bf4f1f7bf416218` |
| Kenney，经 `rougelike-td-main/assets/audio/coin.ogg` | [物资入库确认音](../../godot/assets/audio/coin.ogg)，原样使用 | `be97ec4893a02d6eccfb678daa76c83e34cb2583b834ec2593d2641def739fa4` |

Bubble 随附 CC0 1.0 全文。Rougelike TD 的音频说明将放置和金币声归入 Kenney Interface Sounds，并标明 CC0；两段 Ogg 都是 44.1 kHz 双声道 Vorbis。工程只引用了上表四个来源文件。[Bubble 授权原文](licenses/bubble-CC0.txt) · [Kenney 随附说明](licenses/kenney-audio.txt) · [Kenney Interface Sounds](https://kenney.nl/assets/interface-sounds)

重新提取动作库时，从仓库根目录执行下列命令，输出位置选用新的文件名。打开文件后选中骨架，在 Action Editor 可切换 `IDLE`、`WALK`、`RUN`。默认时间线为 WALK 的 0–38 帧。动作的实测边界和重定向要求见研究报告。[提取脚本](../../scripts/prepare-keeper-motion-reference.py) · [复用研究](../../docs/local_reference_study.md)

```powershell
& 'D:/Program Files/Blender/blender.exe' --background --factory-startup --disable-autoexec --python-exit-code 1 --python scripts/prepare-keeper-motion-reference.py -- '../Example Project/bubble-main/art/3d/NPC 1.glb' 'assets/source/keeper/bubble_locomotion_review.blend'
```
