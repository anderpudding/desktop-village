import { DataTexture, NearestFilter, RGBAFormat } from 'three'

/** As in ChimneySmoke.swift: two small wisps per chimney, 64 frames in 16 seconds. */
export const SMOKE = { frames: 64, seconds: 16, width: 13, height: 18, originX: 5 } as const

export const smokeFrame = (seconds: number, seed: number) =>
  (Math.floor((seconds % SMOKE.seconds) * 4) + seed) % SMOKE.frames

/** White wisps side by side; the hour gives them their colour. Their strength is the app's by day. */
export function smokeTexture(): DataTexture {
  const { frames, width, height, originX, seconds } = SMOKE
  const w = frames * width
  const data = new Uint8Array(w * height * 4).fill(255)
  for (let i = 3; i < data.length; i += 4) data[i] = 0
  for (let index = 0; index < frames; index++) {
    for (const delay of [0, 8]) {
      const age = (index / 4 + delay) % seconds
      if (age >= 11) continue
      const alpha = 0.3 * (delay ? 0.86 : 1) * Math.min(1, age / 1.25) * (1 - age / 11) ** 1.25
      const x = originX + Math.round(age * 0.18 + Math.sin(age * 0.55) * 0.55)
      const y = 1 + Math.floor(age * 1.15)
      const [rx, ry] = [age < 4 ? 1 : 2, age < 7 ? 1 : 2]
      for (let dy = -ry; dy <= ry; dy++) {
        for (let dx = -rx; dx <= rx; dx++) {
          if (((dx + 0.35) / (rx + 0.2)) ** 2 + ((dy - 0.25) / (ry + 0.2)) ** 2 > 1) continue
          if (x + dx < 0 || x + dx >= width || y + dy < 0 || y + dy >= height) continue
          const at = ((y + dy) * w + index * width + x + dx) * 4 + 3
          const under = data[at]! / 255
          data[at] = Math.round((under + (1 - under) * alpha * (dy < 0 ? 0.8 : 1)) * 255)
        }
      }
    }
  }
  const t = new DataTexture(data, w, height, RGBAFormat)
  t.magFilter = t.minFilter = NearestFilter
  t.needsUpdate = true
  return t
}
