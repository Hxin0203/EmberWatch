import { creek, range } from '../data/world'
import { Grid } from './grid'

export class World {
  x = 0
  z = 5
  vx = 0
  vz = 0
  phase = 0
  light = 0
  time = 0
  paused = false
  moving = false
  direction: 'north' | 'south' | 'east' | 'west' = 'south'
  readonly grid = new Grid(() => this)

  get location() {
    if (Math.abs(this.x - creek(this.z)) < 3.8) return '雾溪浅滩'
    if (Math.hypot(this.x - 14, this.z - 3) < 4.5) return '雷霆矿簇'
    if (Math.hypot(this.x, this.z) > range / 2) return '灰松林地'
    return '灰松前哨'
  }

  setPhase(value: number) {
    this.phase = ((value % 3) + 3) % 3
  }

  step(dt: number, dx: number, dz: number) {
    if (this.paused) return
    this.time += dt
    this.light += (this.phase - this.light) * (1 - Math.exp(-dt * 4))
    if (Math.abs(this.phase - this.light) < .002) this.light = this.phase
    const length = Math.hypot(dx, dz)
    if (length > 0) {
      this.direction = Math.abs(dx) > Math.abs(dz) ? (dx > 0 ? 'east' : 'west') : (dz > 0 ? 'south' : 'north')
    }
    const scale = 5.6 * dt / Math.max(1, length)
    const oldX = this.x, oldZ = this.z
    if (dx && this.grid.walkable(this.x + dx * scale, this.z)) this.x += dx * scale
    if (dz && this.grid.walkable(this.x, this.z + dz * scale)) this.z += dz * scale
    this.vx = (this.x - oldX) / dt
    this.vz = (this.z - oldZ) / dt
    this.moving = this.x !== oldX || this.z !== oldZ
  }
}
