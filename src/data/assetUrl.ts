declare global {
  interface Window {
    __EMBER_ASSETS__?: Record<string, string>
  }
}

/** The standalone build embeds the same PNG bytes used by the served build. */
export function resolveAsset(path: string): string {
  const key = path.replace(/^(\.\/|\/)+/, '')
  return window.__EMBER_ASSETS__?.[key] ?? './' + key
}
