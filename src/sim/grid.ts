import { BUILDINGS, CAMP_RADIUS, CELL_SIZE, GRID_SIZE, HERO_RADIUS, initialBuildings } from '../data/buildings'
import type { BuildingSite, BuildingType } from '../data/buildings'
import { bridge, creek, octagonalDistance, onBridge, platform, range, scenery, stream } from '../data/world'
import type { Scenery } from '../data/world'

export { CELL_SIZE, GRID_SIZE }
export type Terrain = 'BUILDABLE' | 'WATER' | 'CORE' | 'WILD' | 'ROAD'
type Point = { x: number; z: number }
export type Building = BuildingSite & Point & { id: number }
const origin = Math.floor(GRID_SIZE / 2)
const halfCell = CELL_SIZE / 2
const cellIndex = (gx: number, gz: number) => gz * GRID_SIZE + gx

export function worldToCell(x: number, z: number) {
  return { gx: Math.floor(x / CELL_SIZE + .5) + origin, gz: Math.floor(z / CELL_SIZE + .5) + origin }
}

export function cellCenter(gx: number, gz: number): Point {
  return { x: (gx - origin) * CELL_SIZE, z: (gz - origin) * CELL_SIZE }
}

export function footprintCenter(type: BuildingType, gx: number, gz: number): Point {
  const first = cellCenter(gx, gz)
  const { width, depth } = BUILDINGS[type]
  return { x: first.x + (width - 1) * halfCell, z: first.z + (depth - 1) * halfCell }
}

function inBounds(gx: number, gz: number) {
  return Number.isInteger(gx) && Number.isInteger(gz) &&
    gx >= 0 && gz >= 0 && gx < GRID_SIZE && gz < GRID_SIZE
}

function cellTerrain(gx: number, gz: number): Terrain {
  const { x, z } = cellCenter(gx, gz)
  if (Math.abs(x - bridge.x) < bridge.length / 2 + halfCell &&
      Math.abs(z - bridge.z) < bridge.width / 2 + halfCell) return 'ROAD'
  // Sample the centreline across the cell so that narrow banks reserve both shores.
  for (const dz of [-halfCell, 0, halfCell]) {
    if (Math.abs(x - creek(z + dz)) < stream.bankHalfWidth + halfCell) return 'WATER'
  }
  const nearX = Math.max(0, Math.abs(x - platform.x) - halfCell)
  const nearZ = Math.max(0, Math.abs(z - platform.z) - halfCell)
  if (octagonalDistance(nearX, nearZ) < platform.tiers[0].apothem) return 'CORE'
  if (Math.hypot(Math.abs(x) + halfCell, (Math.abs(z) + halfCell) * 1.12) > CAMP_RADIUS) return 'WILD'
  if (gx === origin || gz === origin) return 'ROAD'
  return 'BUILDABLE'
}

const obstacles = scenery.map(item => {
  const proportions: Record<Scenery['kind'], number> = {
    pine: .15, rock: .53, ore: .57, crate: .68, lantern: .13, flag: .05,
  }
  return { x: item.x, z: item.z, radius: item.size * proportions[item.kind] }
})

function overlapsBox(point: Point, radius: number, x: number, z: number, halfX: number, halfZ: number) {
  const dx = Math.max(0, Math.abs(point.x - x) - halfX)
  const dz = Math.max(0, Math.abs(point.z - z) - halfZ)
  return dx * dx + dz * dz < radius * radius
}

export class Grid {
  readonly buildings = new Map<number, Building>()
  revision = 0
  private nextId = 1
  private cells = new Uint32Array(GRID_SIZE * GRID_SIZE)
  private sceneryCells = new Uint8Array(GRID_SIZE * GRID_SIZE)
  private tags = Array.from({ length: GRID_SIZE * GRID_SIZE }, (_, i) =>
    cellTerrain(i % GRID_SIZE, Math.floor(i / GRID_SIZE)))

  constructor(private readonly hero: () => Point = () => ({ x: 0, z: 5 })) {
    for (const obstacle of obstacles) {
      const min = worldToCell(obstacle.x - obstacle.radius, obstacle.z - obstacle.radius)
      const max = worldToCell(obstacle.x + obstacle.radius, obstacle.z + obstacle.radius)
      for (let gz = min.gz; gz <= max.gz; gz++) {
        for (let gx = min.gx; gx <= max.gx; gx++) {
          const p = cellCenter(gx, gz)
          if (inBounds(gx, gz) && overlapsBox(obstacle, obstacle.radius, p.x, p.z, halfCell, halfCell)) {
            this.sceneryCells[cellIndex(gx, gz)] = 1
          }
        }
      }
    }
    for (const site of initialBuildings) this.insert(site)
  }

  terrain(gx: number, gz: number): Terrain {
    return inBounds(gx, gz) ? this.tags[cellIndex(gx, gz)] : 'WILD'
  }

  buildingAt(gx: number, gz: number) {
    if (!inBounds(gx, gz)) return undefined
    return this.buildings.get(this.cells[cellIndex(gx, gz)])
  }

  placementReason(type: BuildingType, gx: number, gz: number) {
    if (type === 'hearth') return '烬火核心位置固定'
    const { width, depth } = BUILDINGS[type]
    if (!inBounds(gx, gz) || !inBounds(gx + width - 1, gz + depth - 1)) return '超出地图边界'
    for (let z = gz; z < gz + depth; z++) {
      for (let x = gx; x < gx + width; x++) {
        const n = cellIndex(x, z)
        switch (this.tags[n]) {
          case 'WATER': return '河道与岸坡需要保持畅通'
          case 'WILD': return '超出营地建造范围'
          case 'CORE': return '核心石阶保护区'
          case 'ROAD': return '营地出入口需保持畅通'
        }
        if (this.cells[n]) return '已有建筑占地'
        if (this.sceneryCells[n]) return '树木、矿石或营地设施占地'
      }
    }
    const p = footprintCenter(type, gx, gz)
    if (overlapsBox(this.hero(), HERO_RADIUS, p.x, p.z, width * halfCell, depth * halfCell)) {
      return '守灯人位于占地内'
    }
    return ''
  }

  canPlace(type: BuildingType, gx: number, gz: number) {
    return this.placementReason(type, gx, gz) === ''
  }

  place(type: BuildingType, gx: number, gz: number): Building | null {
    if (!this.canPlace(type, gx, gz)) return null
    return this.insert({ type, gx, gz })
  }

  private fill(building: Building, value: number) {
    const { width, depth } = BUILDINGS[building.type]
    for (let z = building.gz; z < building.gz + depth; z++) {
      const offset = cellIndex(building.gx, z)
      this.cells.fill(value, offset, offset + width)
    }
  }

  private insert(site: BuildingSite) {
    const building: Building = { ...site, ...footprintCenter(site.type, site.gx, site.gz), id: this.nextId++ }
    this.buildings.set(building.id, building)
    this.fill(building, building.id)
    this.revision++
    return building
  }

  remove(gx: number, gz: number): Building | null {
    const building = this.buildingAt(gx, gz)
    if (!building || building.type === 'hearth') return null
    this.fill(building, 0)
    this.buildings.delete(building.id)
    this.revision++
    return building
  }

  wallMask(gx: number, gz: number) {
    const hasWall = (x: number, z: number) => this.buildingAt(x, z)?.type === 'wall'
    return Number(hasWall(gx, gz - 1)) | Number(hasWall(gx + 1, gz)) << 1 |
      Number(hasWall(gx, gz + 1)) << 2 | Number(hasWall(gx - 1, gz)) << 3
  }

  walkable(x: number, z: number, radius = HERO_RADIUS) {
    if (Math.abs(x) + radius > range || Math.abs(z) + radius > range) return false
    if (!onBridge(x, z, radius) && Math.abs(x - creek(z)) < stream.waterHalfWidth + radius) return false
    if (Math.abs(x - bridge.x) < bridge.length / 2 + radius &&
      Math.abs(Math.abs(z - bridge.z) - bridge.width / 2) < radius + .07) return false
    const min = worldToCell(x - radius, z - radius)
    const max = worldToCell(x + radius, z + radius)
    const point = { x, z }
    let nearScenery = false
    for (let gz = min.gz; gz <= max.gz; gz++) {
      for (let gx = min.gx; gx <= max.gx; gx++) {
        const index = cellIndex(gx, gz)
        if (this.cells[index]) {
          const p = cellCenter(gx, gz)
          if (overlapsBox(point, radius, p.x, p.z, halfCell, halfCell)) return false
        }
        nearScenery ||= this.sceneryCells[index] === 1
      }
    }
    if (nearScenery && obstacles.some(o => (x - o.x) ** 2 + (z - o.z) ** 2 < (radius + o.radius) ** 2)) return false
    return true
  }
}
