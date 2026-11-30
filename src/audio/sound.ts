let ctx: AudioContext | undefined
export let enabled = false

function voice(frequency: number, end: number, duration: number, volume: number, wave: OscillatorType, delay = 0) {
  if (!enabled || !ctx) return
  const t = ctx.currentTime + delay
  const oscillator = ctx.createOscillator()
  const gain = ctx.createGain()
  oscillator.type = wave
  oscillator.frequency.setValueAtTime(frequency, t)
  oscillator.frequency.exponentialRampToValueAtTime(end, t + duration)
  gain.gain.setValueAtTime(.0001, t)
  gain.gain.exponentialRampToValueAtTime(volume, t + .009)
  gain.gain.exponentialRampToValueAtTime(.0001, t + duration)
  oscillator.connect(gain).connect(ctx.destination)
  oscillator.start(t)
  oscillator.stop(t + duration)
}

export function tone(hz: number) { voice(hz, hz, .24, .065, 'sine') }
export function constructionSound() {
  voice(145, 48, .15, .14, 'triangle')
  voice(850, 320, .055, .037, 'square', .013)
}
export function toggleSound() {
  ctx ??= new AudioContext()
  void ctx.resume()
  enabled = !enabled
  tone(392)
  return enabled
}
