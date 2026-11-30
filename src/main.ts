import './ui/style.css'
import './ui/workshop.css'
import { World } from './sim/world'
import { createScene } from './render/scene'
import { bindUI } from './ui/input'
import type { BuildType } from './data/buildings'

const host = document.querySelector<HTMLElement>('#field')!
function launch() {
  const world = new World()
  const scene = createScene(host, world)
  const ui = bindUI(world, scene)
  const inspector = {
    snapshot: () => ({
      x: world.x, z: world.z, phase: world.phase, light: world.light,
      direction: world.direction, paused: world.paused, selection: ui.getSelection(),
      buildings: Array.from(world.grid.buildings.values(), b => ({
        ...b, mask: b.type === 'wall' ? world.grid.wallMask(b.gx, b.gz) : 0,
      })),
    }),
    project: (x: number, z: number) => scene.project(x, z),
    canPlace: (type: BuildType, gx: number, gz: number) => world.grid.canPlace(type, gx, gz),
  }
  Object.defineProperty(window, '__EMBERWATCH__', { value: inspector })
  let previous = performance.now(), accumulator = 0
  const tick = 1 / 60
  function frame(now: number) {
    const elapsed = Math.min(.2, Math.max(0, (now - previous) / 1000))
    previous = now
    accumulator += elapsed
    const [dx, dz] = ui.move()
    while (accumulator >= tick) {
      world.step(tick, dx, dz)
      accumulator -= tick
    }
    scene.draw(elapsed)
    ui.update()
    requestAnimationFrame(frame)
  }
  requestAnimationFrame(frame)
}
try { launch() } catch (error) {
  const message = document.createElement('p')
  message.className = 'error'
  message.textContent = '前哨场景加载失败，请检查浏览器的 WebGL 2 和硬件加速设置。'
  host.append(message)
  throw error
}
