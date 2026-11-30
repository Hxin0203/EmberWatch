# 烬灯守望 · 灰松前哨

Milestone 0.5 是可自由巡行和营造的 HD-2D 前哨。用支持 WebGL 2 的桌面浏览器打开 dist/Emberwatch.html 即可离线试玩。每次打开会重新载入初始营地。

## 操作
- WASD 或方向键移动。触屏使用方向按钮。
- T 或底部天光按钮切换白昼、黄昏和黑夜。Esc 暂停巡行。
- B 或「营造」打开建造栏。1 选木石城墙，2 选哨兵箭塔，3 选炽焰塔，4 选营帐兵营。
- 移动鼠标预览占地，绿色表示可落成，红色时建造栏显示原因。左键落成。触屏先点选，再点同一格落成。
- X 拆除指向的建筑；核心固定。右键、Esc 或 B 结束建造。
- 在相邻的三格摆成 L 型即可看到城墙横梁与转角柱随连接变化。走到哨兵箭塔背后可看到守灯人的暖金轮廓。

## 开发与交付
使用 Node.js 22.12+ 和 npm。首次运行 npm ci，然后 npm run dev。npm run build 做 TypeScript 检查、生成站点，并将像素素材内嵌到可双击的独立 HTML。验收图位于 output/playwright/。资产规范见 ART_BIBLE.md，生成入口为 npm run assets:generate，加工已有源图用 npm run assets:process。

本阶段可自由试建；资源经济、敌潮和祝福属于下一阶段。
