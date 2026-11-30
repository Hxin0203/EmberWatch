import sharp from 'sharp'

// Author at the delivery resolution. Each fallback passes through the same palette,
// anchoring, seamless-edge and PBR processing as the provider's source artwork.
const size = 128
const tau = Math.PI * 2
const swatches = {
  ground_grass: [93, 110, 72], ground_dirt: [137, 104, 75],
  ground_cobble: [138, 134, 121], water_stream: [65, 109, 106],
  wall_wood_stone: [130, 93, 65], roof_slate: [88, 110, 124],
  stone_masonry: [133, 131, 125], tent_canvas: [183, 169, 143],
  wrought_iron: [80, 83, 89], burnished_brass: [177, 132, 66],
}

function noise(x, y) {
  const bits = Math.imul(x + 1293, 374761393) ^ Math.imul(y + 847, 668265263)
  return (Math.imul(bits ^ (bits >>> 13), 1274126177) >>> 0) / 4294967296
}

function blocks(x, y, width, height) {
  const row = Math.floor(y / height)
  const localX = (x + (row % 2) * width / 2) % size
  const bevel = Math.min(localX % width, y % height)
  if (bevel < 2) return -32
  if (bevel === 2) return 13
  return noise(Math.floor(localX / width), row) * 23 - 11
}

function relief(name, x, y) {
  const speck = noise(x, y)
  switch (name) {
    case 'ground_grass':
      return (speck > .89 ? 16 : 0) + 9 * Math.sin(tau * (x / 32 + y / 64)) +
        14 * noise(Math.floor((x + y) / 3), Math.floor(y / 6))
    case 'ground_dirt':
      return (noise(x >> 1, y >> 1) > .97 ? 28 : 0) + 13 * Math.cos(tau * (x - y) / 64)
    case 'water_stream':
      return 8 * Math.sin(tau * y / 16 + Math.cos(tau * x / 32)) +
        (Math.sin(tau * y / 8 + 1.9 * Math.cos(tau * x / 64)) > .87 ? 24 : 0)
    case 'wall_wood_stone':
      return (y % 16 < 2 ? -36 : 0) + 12 * Math.cos(y * tau / 5 + Math.sin(x * tau / 64))
    case 'ground_cobble':
      return blocks(x + Math.round(2 * Math.sin(tau * y / 16)) + size, y, 16, 8)
    case 'stone_masonry': return blocks(x, y, 32, 16)
    case 'roof_slate': return blocks(x + (y % 16 >> 2), y, 16, 16)
    case 'tent_canvas': return ((x & 3) === 0 ? -10 : 3) + ((y & 3) === 0 ? -9 : 4)
    case 'wrought_iron': return 21 * noise(x >> 2, y >> 2) + (speck > .98 ? 22 : 0)
    case 'burnished_brass': return 13 * Math.sin(tau * (y / 32 + x / 128)) + 12 * noise(x >> 3, y)
    default: throw new Error('Missing fallback material recipe for ' + name)
  }
}

async function material(name) {
  const base = swatches[name]
  const pixels = Buffer.alloc(size * size * 3)
  for (let y = 0; y < size; y++) for (let x = 0; x < size; x++) {
    const value = relief(name, x, y) + (noise(x, y) - .5) * 13
    for (let c = 0; c < 3; c++) pixels[(y * size + x) * 3 + c] = Math.round(base[c] + value)
  }
  return sharp(pixels, { raw: { width: size, height: size, channels: 3 } }).png().toBuffer()
}

function sprite(name) {
  const path = (d, fill) => `<path d="${d}" fill="${fill}"/>`
  let parts = ''
  if (name === 'hearth_flame') {
    parts += path('M64 120 Q16 112 35 75 L42 49 L47 65 Q64 51 72 8 Q88 37 78 59 L91 45 Q110 93 82 114Z', '#d97a59')
    parts += path('M62 117 Q37 106 47 78 L53 88 Q70 67 72 44 Q88 64 77 88 L87 79 Q94 106 69 118Z', '#faca65')
    parts += path('M64 115 Q50 100 62 88 L67 73 Q84 98 67 116Z', '#fff5d7')
  } else if (name === 'pine_foliage') {
    for (let i = 3; i >= 0; i--) {
      const y = 6 + i * 20, w = 21 + 10 * i
      parts += path(`M64 ${y} l${w} 43 l-12 -4 4 10 -20 -5 -12 4 -15 -6 -15 7 5 -10 -14 3Z`, '#314535')
      parts += path(`M64 ${y} l-2 19 -9 9 9 -4 -11 11 -15 4Z`, '#77815b')
    }
  } else if (name.startsWith('hero_')) {
    const walk = name.endsWith('_walk'), side = name.includes('side'), back = name.includes('north')
    const dx = walk ? 5 : 0
    parts += path(`M46 90 h13 l-${dx} 23 h-16Z M68 90 h13 l${dx} 21 h-17Z`, '#342d2c')
    parts += path('M53 47 L75 46 Q85 58 88 84 L94 95 L74 100 L63 97 L46 103 L31 96 Q45 70 44 56Z', '#733d3d')
    parts += path('M50 54 l12 1 -10 29 -11 9 5 -22Z', '#ac5149')
    parts += path('M48 55 L38 44 L42 26 L57 13 L72 16 L83 30 L84 48 L71 57Z', '#924644')
    parts += path('M43 37 L48 27 L60 18 L68 21 L54 26Z', '#d97a59')
    if (!back) {
      parts += path(side ? 'M61 39 L80 33 L87 40 L82 43 L82 48 L68 50Z' :
        'M49 39 Q64 32 77 38 L75 48 L66 52 L56 49Z', '#b69572')
      parts += path(side ? 'M79 37 h3 v4 h-3Z' : 'M54 39 h4 v3 h-4Z M69 39 h4 v3 h-4Z', '#342d2c')
      parts += path('M54 51 L71 53 L79 49 L74 58 L61 58Z', '#c16451')
    }
    parts += path('M76 58 L87 65 L91 66 L90 72 L79 70Z', '#8d6d50')
    parts += path('M88 71 h5 l4 7 2 16 -6 5 -12 -3 1 -17Z', '#6c4c2e')
    parts += path('M85 80 h10 l1 12 -11 1Z', '#faca65')
    parts += path('M88 82 h4 v8 h-4Z', '#fff5d7')
  } else throw new Error('Missing fallback sprite recipe for ' + name)
  return sharp(Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128">${parts}</svg>`)).png().toBuffer()
}

export async function fallbackAtlas(group, manifest, output) {
  const columns = group.atlasColumns ?? manifest.atlasColumns
  const rows = group.atlasRows ?? manifest.atlasRows
  const tiles = await Promise.all(group.assets.map(async asset => ({
    input: await (group.alpha ? sprite(asset.name) : material(asset.name)),
    left: (asset.cell % columns) * size, top: Math.floor(asset.cell / columns) * size,
  })))
  await sharp({ create: {
    width: columns * size, height: rows * size, channels: 4, background: { r: 0, g: 0, b: 0, alpha: 0 },
  }}).composite(tiles).png().toFile(output)
}
