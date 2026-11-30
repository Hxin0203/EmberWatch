import type { BuildType } from '../data/buildings'

// Small construction-plan pictograms keep the toolbar legible over the terrain.
export function blueprintIcon(type: BuildType) {
  const canvas = document.createElement('canvas')
  canvas.width = 40
  canvas.height = 25
  canvas.setAttribute('aria-hidden', 'true')
  const ctx = canvas.getContext('2d')!
  const ink = '#30332e', timber = '#ad8055', edge = '#e3bf80', slate = '#728382', red = '#ad5d44'
  function poly(color: string, points: number[]) {
    ctx.fillStyle = color
    ctx.beginPath()
    ctx.moveTo(points[0], points[1])
    for (let i = 2; i < points.length; i += 2) ctx.lineTo(points[i], points[i + 1])
    ctx.closePath()
    ctx.fill()
  }
  function bar(x: number, y: number, w: number, h: number, c: string) {
    ctx.fillStyle = c
    ctx.fillRect(x, y, w, h)
  }
  if (type === 'wall') {
    for (let i = 0; i < 6; i++) {
      const x = 5 + i * 5, y = 9 - Math.floor(i / 2)
      poly(timber, [x, y, x + 2, y - 4, x + 4, y, x + 4, y + 12, x, y + 12])
      bar(x, y, 1, 10, edge)
    }
    poly(ink, [4, 14, 35, 10, 35, 13, 4, 17])
    poly(slate, [4, 19, 35, 15, 35, 18, 4, 22])
  } else if (type === 'watchtower') {
    for (const x of [12, 26]) bar(x, 10, 3, 13, timber)
    poly(edge, [14, 15, 16, 15, 27, 22, 24, 22])
    poly(timber, [13, 22, 25, 14, 28, 14, 16, 22])
    bar(9, 12, 22, 4, timber)
    poly(slate, [5, 10, 15, 2, 25, 1, 35, 9, 23, 12])
    poly(edge, [5, 10, 23, 11, 35, 8, 35, 10, 23, 13, 5, 12])
  } else if (type === 'ember_mortar') {
    poly(slate, [8, 21, 13, 15, 26, 14, 32, 20, 27, 23, 12, 24])
    bar(15, 13, 3, 7, timber); bar(23, 12, 3, 7, timber)
    poly(timber, [7, 10, 31, 9, 26, 16, 13, 17])
    poly(red, [12, 10, 14, 4, 17, 7, 20, 0, 23, 6, 28, 3, 26, 11])
    poly(edge, [16, 11, 20, 5, 21, 8, 24, 6, 23, 11])
  } else {
    poly(timber, [3, 21, 16, 5, 27, 3, 37, 18, 22, 23])
    poly(red, [4, 20, 16, 5, 26, 3, 19, 19])
    poly(ink, [21, 21, 27, 8, 32, 19])
    poly(edge, [3, 21, 15, 5, 27, 2, 28, 4, 17, 7, 5, 22])
  }
  return canvas
}
