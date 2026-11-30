import { bridge, creek, lane, random, scenery, trail } from '../data/world'
import { BUILDINGS } from '../data/buildings'
import { CELL_SIZE, GRID_SIZE } from '../sim/grid'
import type { World } from '../sim/world'

export function createMap(world: World, canvas: HTMLCanvasElement) {
  const ctx = canvas.getContext('2d')!
  const terrain = document.createElement('canvas')
  terrain.width = canvas.width
  terrain.height = canvas.height
  const pen = terrain.getContext('2d')!
  const span = CELL_SIZE * GRID_SIZE
  const sx = canvas.width / span, sz = canvas.height / span
  const px = (x: number) => canvas.width / 2 + x * sx
  const pz = (z: number) => canvas.height / 2 + z * sz
  const rng = random(141)
  pen.fillStyle = '#3a483d'
  pen.fillRect(0, 0, canvas.width, canvas.height)
  for (let i = 0; i < 900; i++) {
    pen.fillStyle = i % 2 ? '#465140' : '#324438'
    pen.fillRect(rng() * canvas.width, rng() * canvas.height, 2, 2)
  }
  for (const prop of scenery) {
    if (prop.kind !== 'pine') continue
    pen.fillStyle = '#293d32'
    pen.fillRect(px(prop.x), pz(prop.z), 2, 2)
  }
  for (let z = -span / 2; z <= span / 2; z += .4) {
    pen.fillStyle = '#608587'
    pen.fillRect(px(creek(z) - 1.6), pz(z), 3.2 * sx, 1.3)
    pen.fillStyle = '#79765b'
    pen.fillRect(px(trail(z)) - 1, pz(z), 3, 1.3)
  }
  pen.fillStyle = '#857b61'
  for (let x = -span / 2; x <= span / 2; x += .4) pen.fillRect(px(x), pz(lane(x)) - 1, 1.4, 2.2)
  pen.fillStyle = '#bd9869'
  pen.fillRect(px(bridge.x - bridge.length / 2), pz(bridge.z) - 1, bridge.length * sx, 2.5)
  const settled = document.createElement('canvas')
  settled.width = canvas.width
  settled.height = canvas.height
  const ink = settled.getContext('2d')!
  let revision = -1
  return () => {
    if (revision !== world.grid.revision) {
      ink.drawImage(terrain, 0, 0)
      for (const building of world.grid.buildings.values()) {
        const { width, depth } = BUILDINGS[building.type]
        ink.fillStyle = building.type === 'hearth' ? '#dbad6f' : '#b4a180'
        ink.fillRect(px(building.x - width), pz(building.z - depth), width * CELL_SIZE * sx, depth * CELL_SIZE * sz)
      }
      revision = world.grid.revision
    }
    ctx.drawImage(settled, 0, 0)
    ctx.beginPath()
    ctx.arc(px(world.x), pz(world.z), 2.75, 0, 2 * Math.PI)
    ctx.fillStyle = '#ffe2a2'
    ctx.fill()
    ctx.strokeStyle = '#3c3025'
    ctx.stroke()
  }
}
