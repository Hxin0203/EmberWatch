import { readFile, readdir, writeFile } from 'node:fs/promises'
import path from 'node:path'
import { fileURLToPath } from 'node:url'

const dist = fileURLToPath(new URL('../dist/', import.meta.url))
let html = await readFile(path.join(dist, 'index.html'), 'utf8')
const assets = {}
for (const folder of ['sprites', 'textures']) {
  for (const name of await readdir(path.join(dist, 'assets', folder))) {
    if (!name.endsWith('.png')) continue
    const key = 'assets/' + folder + '/' + name
    const data = await readFile(path.join(dist, key))
    assets[key] = 'data:image/png;base64,' + data.toString('base64')
  }
}
const js = html.match(/<script\b[^>]*\bsrc="([^"]+)"[^>]*><\/script>/)
const css = html.match(/<link\b[^>]*\bhref="([^"]+\.css)"[^>]*>/)
if (!js || !css) throw new Error('Missing Vite entry script or stylesheet')
const bundle = await readFile(path.join(dist, js[1]), 'utf8')
const styles = await readFile(path.join(dist, css[1]), 'utf8')
html = html.replace(css[0], () => '<style>' + styles + '</style>')
html = html.replace(js[0], () => '<script>window.__EMBER_ASSETS__=' + JSON.stringify(assets) + '</script>\n' +
  '<script type="module">' + bundle.replace(/<\/script/gi, '<\\/script') + '</script>')
await writeFile(path.join(dist, 'Emberwatch.html'), html)
console.log('Offline edition embedded ' + Object.keys(assets).length + ' PNGs.')
