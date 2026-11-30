import { CAMP_RADIUS } from './buildings'

export const phases = ['白昼', '黄昏', '黑夜'] as const
export const range = 38

export function random(seed: number) {
  return () => {
    seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0
    return seed / 4294967296
  }
}

export const creek = (z: number) => -14.3 + Math.sin(z * .095) * 2.4 + Math.sin(z * .29) * .52
export const lane = (x: number) => Math.sin(x * .17) * .68
export const trail = (z: number) => Math.sin(z * .15) * .75
export const stream = { waterHalfWidth: 1.58, bankHalfWidth: 2.52, bedHeight: -.4, waterHeight: -.19 }
export const bridge = { x: creek(0), z: 0, length: 6.8, width: 2.65, deckHeight: .18 }
export const platform = {
  x: 0, z: 0,
  tiers: [{ apothem: 4.05, height: .13 }, { apothem: 3.75, height: .27 }, { apothem: 3.45, height: .4 }],
}

export function octagonalDistance(x: number, z: number) {
  return Math.max(Math.abs(x), Math.abs(z), (Math.abs(x) + Math.abs(z)) / Math.SQRT2)
}

/** The channel crosses the water height exactly at waterHalfWidth. */
export function groundHeight(x: number, z: number) {
  const d = Math.abs(x - creek(z))
  const bedHalfWidth = .82
  if (d <= bedHalfWidth) return stream.bedHeight
  if (d <= stream.waterHalfWidth) {
    const t = (d - bedHalfWidth) / (stream.waterHalfWidth - bedHalfWidth)
    return stream.bedHeight + (stream.waterHeight - stream.bedHeight) * t
  }
  const t = Math.min(1, (d - stream.waterHalfWidth) / (stream.bankHalfWidth - stream.waterHalfWidth))
  return stream.waterHeight * (1 - t)
}

export function onBridge(x: number, z: number, clearance = 0) {
  return Math.abs(x - bridge.x) <= bridge.length / 2 &&
    Math.abs(z - bridge.z) <= bridge.width / 2 - clearance
}

export function surfaceHeight(x: number, z: number) {
  if (onBridge(x, z)) return bridge.deckHeight
  const distance = octagonalDistance(x - platform.x, z - platform.z)
  for (let i = platform.tiers.length - 1; i >= 0; i--) {
    if (distance <= platform.tiers[i].apothem) return platform.tiers[i].height
  }
  return groundHeight(x, z)
}

export interface Scenery {
  kind: 'pine' | 'rock' | 'ore' | 'crate' | 'lantern' | 'flag'
  x: number
  z: number
  size: number
  rotation: number
}

function makeScenery(): Scenery[] {
  const rand = random(24463)
  const items: Scenery[] = [
    { kind: 'lantern', x: -2.25, z: 7.75, size: 2.05, rotation: 0 },
    { kind: 'lantern', x: 2.25, z: 7.75, size: 2.05, rotation: 0 },
    { kind: 'flag', x: -4.25, z: -2.25, size: 3.4, rotation: .1 },
    { kind: 'flag', x: 4.65, z: -1.9, size: 3, rotation: -.2 },
    { kind: 'crate', x: -4.15, z: 5.65, size: 1.1, rotation: .18 },
    { kind: 'crate', x: -3.12, z: 6.28, size: .82, rotation: -.09 },
    { kind: 'ore', x: 13, z: 2.7, size: 2.2, rotation: -.3 },
    { kind: 'ore', x: 14.8, z: 3.75, size: 1.6, rotation: .9 },
    { kind: 'rock', x: -10.65, z: -4, size: 1.55, rotation: .27 },
    { kind: 'pine', x: 11.9, z: -6.8, size: 4.4, rotation: 1.13 },
  ]
  for (let z0 = -38; z0 < 38; z0 += 3.3) {
    for (let x0 = -38; x0 < 38; x0 += 3.3) {
      const x = x0 + rand() * 2.3, z = z0 + rand() * 2.3
      const campDistance = Math.hypot(x, z * 1.12)
      if (campDistance < CAMP_RADIUS + 1 || Math.abs(x - creek(z)) < stream.bankHalfWidth + .6 ||
        Math.abs(z - lane(x)) < 2.2 || Math.abs(x - trail(z)) < 2.15) continue
      // Keep the south-facing view into the outpost clear of tall foreground crowns.
      if (z > 8 && z < 22 && Math.abs(x) < 10) continue
      const stand = Math.sin(x * .31) + Math.cos(z * .37)
      if (rand() > (stand > -.35 ? .91 : .36)) continue
      const kind = rand() < .85 ? 'pine' : 'rock'
      const size = kind === 'pine' ? 3.2 + rand() * 2.7 : .9 + rand() * .95
      items.push({ kind, x, z, size, rotation: rand() * 2 * Math.PI })
    }
  }
  return items
}

export const scenery = makeScenery()
