import { constructionSound, toggleSound, tone } from '../audio/sound'
import { BUILDINGS, type BuildType } from '../data/buildings'
import { phases } from '../data/world'
import type { createScene } from '../render/scene'
import type { World } from '../sim/world'
import { blueprintIcon } from './blueprints'
import { createMap } from './map'

const palette: BuildType[] = ['wall', 'watchtower', 'ember_mortar', 'barracks']
const movementKeys = new Set(['a', 'd', 'w', 's', 'arrowleft', 'arrowright', 'arrowup', 'arrowdown'])
const element = <T extends HTMLElement>(selector: string) => document.querySelector<T>(selector)!
type Cell = { gx: number; gz: number }
type Pointer = { x: number; y: number }

export function bindUI(world: World, scene: ReturnType<typeof createScene>) {
  const keys = new Set<string>()
  const field = element('#field')
  const dialog = element<HTMLDialogElement>('dialog')
  const toggle = element<HTMLButtonElement>('#build-toggle')
  const workshop = element('#workshop')
  const remove = element<HTMLButtonElement>('#dismantle')
  const phasesUI = Array.from(document.querySelectorAll<HTMLButtonElement>('[data-phase]'))
  const coords = element('#coords'), placeStatus = element('#placement')
  const announce = element('#announcement'), help = element('#build-help')
  const drawMap = createMap(world, element<HTMLCanvasElement>('#map'))
  let active = false, selected: BuildType = 'wall', pointer: Pointer | null = null
  let cell: Cell | null = null, armedTouch: string | null = null, lastPreview = ''
  let touchPointer = false

  function phase(value: number) {
    world.setPhase(value)
    phasesUI.forEach((button, i) => button.setAttribute('aria-pressed', String(i === world.phase)))
    tone([440, 330, 220][world.phase])
    document.title = '烬灯守望 · ' + phases[world.phase]
  }
  function pause() {
    keys.clear()
    world.paused = !world.paused
    if (world.paused) dialog.showModal()
    else dialog.close()
  }
  function updatePreview() {
    if (!active) return
    if (pointer) cell = scene.pick(pointer.x, pointer.y)
    const reason = cell ? world.grid.placementReason(selected, cell.gx, cell.gz) : ''
    const valid = !!cell && !reason
    const key = [selected, cell?.gx, cell?.gz, reason, world.grid.revision, armedTouch].join('|')
    if (key === lastPreview) return
    lastPreview = key
    scene.setBuildPreview(selected, cell, valid)
    const occupant = cell ? world.grid.buildingAt(cell.gx, cell.gz) : undefined
    remove.disabled = !occupant || occupant.type === 'hearth'
    placeStatus.dataset.valid = cell ? String(valid) : ''
    placeStatus.textContent = cell ? `(${cell.gx}, ${cell.gz}) · ${reason || (touchPointer ? '再点落成' : '可建造')}` : '选择地块'
    const compact = touchPointer || matchMedia('(pointer: coarse)').matches
    help.textContent = compact ? '点地面预览 · 再点同格落成' : '左键落成 · 右键取消'
  }
  function setBuild(open: boolean, type: BuildType = selected) {
    active = open
    selected = type
    armedTouch = null
    lastPreview = ''
    workshop.hidden = !active
    document.body.classList.toggle('building', active)
    toggle.setAttribute('aria-expanded', String(active))
    toggle.lastElementChild!.textContent = active ? '收起' : '营造'
    element('#activity').textContent = active ? '前哨营造中' : '守灯人巡行中'
    const spec = BUILDINGS[selected]
    element('#plan-title').textContent = `${spec.name}　${spec.width} × ${spec.depth}`
    document.querySelectorAll<HTMLButtonElement>('[data-build]').forEach(button =>
      button.setAttribute('aria-pressed', String(button.dataset.build === selected)))
    if (active) updatePreview()
    else { cell = null; scene.setBuildPreview(null, null, false) }
  }
  function place() {
    if (!cell || world.paused) return
    const building = world.grid.place(selected, cell.gx, cell.gz)
    if (building) { constructionSound(); announce.textContent = BUILDINGS[selected].name + '已落成' }
    else announce.textContent = world.grid.placementReason(selected, cell.gx, cell.gz)
    updatePreview()
  }
  function dismantle() {
    if (!active || !cell || world.paused) return
    const removed = world.grid.remove(cell.gx, cell.gz)
    if (removed) { tone(165); announce.textContent = BUILDINGS[removed.type].name + '已拆除'; updatePreview() }
  }
  for (const [index, type] of palette.entries()) {
    const button = document.createElement('button'), hotkey = document.createElement('kbd')
    const label = document.createElement('span')
    button.dataset.build = type
    label.textContent = BUILDINGS[type].name
    hotkey.textContent = String(index + 1)
    button.append(hotkey, blueprintIcon(type), label)
    button.onclick = () => setBuild(true, type)
    element('.blueprints').append(button)
  }
  toggle.onclick = () => setBuild(!active)
  remove.onclick = dismantle
  phasesUI.forEach((button, i) => button.onclick = () => phase(i))
  element('#pause').onclick = element('#resume').onclick = pause
  dialog.oncancel = e => { e.preventDefault(); pause() }
  element('#sound').onclick = e => {
    const on = toggleSound(), button = e.currentTarget as HTMLButtonElement
    button.textContent = on ? '♪' : '♫'
    button.setAttribute('aria-label', on ? '关闭音效' : '开启音效')
    button.setAttribute('aria-pressed', String(on))
  }
  window.addEventListener('keydown', event => {
    if (world.paused || event.altKey || event.ctrlKey || event.metaKey) return
    const key = event.key.toLowerCase()
    if (movementKeys.has(key)) { event.preventDefault(); keys.add(key); return }
    if (event.repeat) return
    if (key === 't') phase(world.phase + 1)
    else if (key === 'b') setBuild(!active)
    else if (key >= '1' && key <= '4' && key.length === 1) setBuild(true, palette[Number(key) - 1])
    else if (key === 'x' && active) dismantle()
    else if (key === 'escape') { if (active) setBuild(false); else pause() }
    else return
    event.preventDefault()
  })
  window.addEventListener('keyup', e => keys.delete(e.key.toLowerCase()))
  window.addEventListener('blur', () => keys.clear())
  document.querySelectorAll<HTMLButtonElement>('[data-key]').forEach(button => {
    button.onpointerdown = e => {
      button.setPointerCapture(e.pointerId)
      keys.add(button.dataset.key!)
    }
    button.onlostpointercapture = () => keys.delete(button.dataset.key!)
  })
  field.onpointermove = e => {
    pointer = { x: e.clientX, y: e.clientY }
    touchPointer = e.pointerType === 'touch'
    updatePreview()
  }
  field.onpointerup = e => {
    if (!active || world.paused || e.button !== 0) return
    pointer = { x: e.clientX, y: e.clientY }
    touchPointer = e.pointerType === 'touch'
    updatePreview()
    if (!cell) return
    const key = [selected, cell.gx, cell.gz].join(':')
    if (touchPointer && armedTouch !== key) { armedTouch = key; updatePreview(); return }
    armedTouch = null
    place()
  }
  field.oncontextmenu = e => { if (active) { e.preventDefault(); setBuild(false) } }
  phase(0)
  const down = (...names: string[]) => Number(names.some(k => keys.has(k)))
  return {
    move: () => [down('d', 'arrowright') - down('a', 'arrowleft'), down('s', 'arrowdown') - down('w', 'arrowup')],
    update() {
      element('#location').textContent = world.location
      coords.textContent = 'X ' + world.x.toFixed(1) + '　 Z ' + world.z.toFixed(1)
      drawMap()
      updatePreview()
    },
    getSelection: () => active ? { type: selected, cell: cell && { ...cell } } : null,
  }
}
