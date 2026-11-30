import assert from 'node:assert/strict'
import { createServer } from 'vite'

const server = await createServer({
  optimizeDeps: { noDiscovery: true, include: [] },
  server: { middlewareMode: true, hmr: false },
  appType: 'custom',
})
try {
  const { cellCenter, worldToCell } = await server.ssrLoadModule('/src/sim/grid.ts')
  const { World } = await server.ssrLoadModule('/src/sim/world.ts')
  const { bridge, creek } = await server.ssrLoadModule('/src/data/world.ts')
  const { GRID_SIZE } = await server.ssrLoadModule('/src/data/buildings.ts')
  const world = new World()
  const grid = world.grid
  const towerSites = []

  for (let gz = 0; gz < GRID_SIZE; gz++) {
    for (let gx = 0; gx < GRID_SIZE; gx++) {
      const point = cellCenter(gx, gz)
      assert.deepEqual(worldToCell(point.x, point.z), { gx, gz })
      if (grid.canPlace('watchtower', gx, gz)) towerSites.push({ gx, gz })
    }
  }

  for (const building of [...grid.buildings.values()]) {
    const { gx, gz, type } = building
    assert.equal(grid.walkable(building.x, building.z), false)
    if (type === 'hearth') {
      assert.equal(grid.remove(gx, gz), null)
      continue
    }
    assert.ok(grid.remove(gx, gz))
    assert.equal(grid.placementReason(type, gx, gz), '', JSON.stringify(building))
    assert.ok(grid.place(type, gx, gz))
  }

  // Find a 2x2 space to exercise the same three cells as both an L and a tower.
  assert.ok(towerSites.length)
  const { gx, gz } = towerSites[0]
  for (const [dx, dz] of [[0, 0], [1, 0], [1, 1]]) assert.ok(grid.place('wall', gx + dx, gz + dz))
  assert.equal(grid.wallMask(gx + 1, gz) & 12, 12)
  assert.equal(grid.wallMask(gx, gz) & 2, 2)
  assert.equal(grid.wallMask(gx + 1, gz + 1) & 1, 1)
  grid.remove(gx + 1, gz)
  assert.equal(grid.wallMask(gx, gz) & 2, 0)
  assert.equal(grid.wallMask(gx + 1, gz + 1) & 1, 0)
  grid.remove(gx, gz)
  grid.remove(gx + 1, gz + 1)

  const tower = grid.place('watchtower', gx, gz)
  assert.ok(tower)
  for (let dz = 0; dz <= 1; dz++) {
    for (let dx = 0; dx <= 1; dx++) assert.equal(grid.buildingAt(gx + dx, gz + dz)?.id, tower.id)
  }
  assert.equal(grid.remove(gx + 1, gz + 1)?.id, tower.id)
  assert.equal(grid.buildingAt(gx, gz), undefined)
  Object.assign(world, cellCenter(gx, gz))
  assert.equal(grid.canPlace('wall', gx, gz), false)
  assert.equal(grid.canPlace('wall', -1, 3), false)
  assert.equal(grid.canPlace('wall', 20, 20), false)
  assert.equal(grid.canPlace('wall', 2.5, 3), false)
  assert.equal(grid.walkable(bridge.x, bridge.z), true)
  // The end of the bridge extends into a shore cell beyond the water tag.
  const bridgeCorner = worldToCell(bridge.x + bridge.length / 2, bridge.z - bridge.width / 2)
  assert.equal(grid.canPlace('wall', bridgeCorner.gx, bridgeCorner.gz), false)
  for (let x = bridge.x - bridge.length / 2 - .5; x < bridge.x + bridge.length / 2 + .5; x += .1) {
    assert.equal(grid.walkable(x, bridge.z), true)
  }
  assert.equal(grid.walkable(bridge.x, bridge.z + bridge.width / 2), false)
  assert.equal(grid.walkable(creek(8), 8), false)
  const walker = new World()
  for (const [dx, dz, direction] of [[1, 0, 'east'], [-1, 0, 'west'], [0, 1, 'south'], [0, -1, 'north']]) {
    walker.step(1 / 60, dx, dz)
    assert.equal(walker.direction, direction)
    assert.equal(walker.moving, true)
  }
  for (let i = 0; i < 120; i++) walker.step(1 / 60, 0, -1)
  assert.equal(walker.moving, false)
  assert.ok(walker.z >= 3.3 && walker.z < 3.4)
  assert.equal(grid.walkable(walker.x, walker.z), true)
  walker.paused = true
  const beforePause = [walker.x, walker.z, walker.time]
  walker.step(1 / 60, 1, 1)
  assert.deepEqual([walker.x, walker.z, walker.time], beforePause)
  console.log('Grid checks passed. Initial legal 2x2 anchors:', towerSites.length)
} finally {
  await server.close()
}
