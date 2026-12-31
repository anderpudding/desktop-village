import { describe, expect, test } from 'vitest'
import town from '../public/art/town.json'
import { KINDS } from '../src/story/kinds'
import { poseAt, type StoryContext, type StoryPose } from '../src/story/pose'
import { SCENES } from '../src/story/timeline'

const steps = Array.from({ length: 101 }, (_, i) => i / 100)
const shownSky = (p: StoryPose) => {
  expect([0, 1]).toContain(p.sky.mix)
  return p.sky.mix === 1 ? p.sky.to : p.sky.from
}

for (const { id: kind } of KINDS) {
  for (const viewWidth of [168, 640]) {
    describe(`${kind} at ${viewWidth}`, () => {
      const c: StoryContext = { kind, hour: 12, viewWidth, town }

      test.each(SCENES.slice(1).map((s, i) => [SCENES[i]!.id, s.id] as const))('%s meets %s without a jump', (a, b) => {
        for (const hour of [3, 6, 12, 18]) {
          const p = poseAt(a, 1, { ...c, hour })
          const q = poseAt(b, 0, { ...c, hour })
          for (const k of ['x', 'y'] as const) expect(Math.abs(p.camera[k] - q.camera[k])).toBeLessThanOrEqual(1)
          expect(p.camera.zoom).toBeCloseTo(q.camera.zoom, 2)
          for (const k of ['deskZoom', 'windows', 'relic', 'smoke'] as const) expect(p[k]).toBeCloseTo(q[k], 2)
          expect(shownSky(p)).toBe(shownSky(q))
          for (const k of ['file', 'resident'] as const) {
            expect(p[k].visible).toBe(q[k].visible)
            if (p[k].visible) expect(Math.abs(p[k].x - q[k].x)).toBeLessThanOrEqual(1)
          }
          if (p.file.visible) expect(Math.abs(p.file.y - q.file.y)).toBeLessThanOrEqual(1)
          // High in the sky no roof can be seen, so the village may start over there.
          if (p.camera.y < 400) expect(p.level).toBeCloseTo(q.level, 2)
        }
      })

      test('the story tells what it should', () => {
        const desk = poseAt('desk', 0, c)
        expect([desk.deskZoom, shownSky(desk)]).toEqual([0, 'dawn'])
        const fall = poseAt('fall', 0, c)
        expect(fall.deskZoom).toBe(1)
        expect(fall.camera.y).toBeGreaterThanOrEqual(400)

        const walk = steps.map((t) => poseAt('meet', t, c))
        for (let i = 1; i < walk.length; i++) expect(walk[i]!.resident.x).toBeGreaterThanOrEqual(walk[i - 1]!.resident.x)
        expect(walk.at(-1)!.resident.carrying).toBe(true)

        const lab = town.villages[kind][0]!.find((i) => i.key === `building:${kind}`)!
        const x = poseAt('study', 1, c).resident.x
        expect(x).toBeGreaterThan(lab.x)
        expect(x).toBeLessThan(lab.x + 20)
        expect(poseAt('study', 1, c).relic).toBe(1)

        const growth = steps.map((t) => poseAt('grow', t, c).level)
        expect([growth[0], growth.at(-1)]).toEqual([1, 8])
        for (let i = 1; i < growth.length; i++) expect(growth[i]!).toBeGreaterThanOrEqual(growth[i - 1]!)

        expect(shownSky(poseAt('promise', 0.3, c))).toBe('night')
        expect([poseAt('promise', 0, c).windows, poseAt('promise', 1, c).windows]).toEqual([0, 1])

        const home = poseAt('home', 1, { ...c, hour: 17 })
        expect([home.deskZoom, home.level, shownSky(home), home.windows]).toEqual([0, 1, 'sunset', 0])
        expect(poseAt('home', 1, { ...c, hour: 23 }).windows).toBe(1)
      })

      test('the camera never shows past the ends of the street', () => {
        for (const { id } of SCENES) {
          for (const t of steps) {
            const { camera, deskZoom } = poseAt(id, t, c)
            if (camera.y >= 400 || deskZoom < 1) continue
            const half = viewWidth / 2 / camera.zoom
            expect(camera.x).toBeGreaterThanOrEqual(half - 0.01)
            expect(camera.x).toBeLessThanOrEqual(640 - half + 0.01)
          }
        }
      })

      test('the one we follow stays in view', () => {
        for (const id of ['fall', 'meet', 'study'] as const) {
          for (const t of steps) {
            const p = poseAt(id, t, c)
            const it = id === 'fall' ? p.file : p.resident
            // The villager walks in from outside a narrow view, and is followed once they have the file.
            if (!it.visible || (id !== 'fall' && !p.resident.carrying)) continue
            expect(Math.abs(it.x - p.camera.x)).toBeLessThan(viewWidth / 2 / p.camera.zoom)
          }
        }
      })
    })
  }
}
