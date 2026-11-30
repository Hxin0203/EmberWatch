export const CELL_SIZE = 2
export const GRID_SIZE = 40
export const HERO_RADIUS = 0.3
export const CAMP_RADIUS = 15

export const BUILDINGS = {
  wall: { name: '木石城墙', width: 1, depth: 1 },
  watchtower: { name: '哨兵箭塔', width: 2, depth: 2 },
  ember_mortar: { name: '炽焰塔', width: 2, depth: 2 },
  barracks: { name: '营帐兵营', width: 2, depth: 2 },
  hearth: { name: '烬火核心', width: 3, depth: 3 },
} as const

export type BuildingType = keyof typeof BUILDINGS
export type BuildType = Exclude<BuildingType, 'hearth'>
export interface BuildingSite {
  type: BuildingType
  gx: number
  gz: number
}

// Every anchor is the minimum-x, minimum-z cell of the footprint.
export const initialBuildings: readonly BuildingSite[] = [
  { type: 'hearth', gx: 19, gz: 19 },
  { type: 'watchtower', gx: 16, gz: 17 },
  { type: 'ember_mortar', gx: 23, gz: 17 },
  { type: 'barracks', gx: 16, gz: 21 },
  ...[17, 18, 22, 23].map(gx => ({ type: 'wall' as const, gx, gz: 15 })),
  ...[17, 23].map(gx => ({ type: 'wall' as const, gx, gz: 16 })),
  ...[16, 17, 18].map(gx => ({ type: 'wall' as const, gx, gz: 24 })),
  { type: 'wall', gx: 25, gz: 21 },
  { type: 'wall', gx: 25, gz: 22 },
]
