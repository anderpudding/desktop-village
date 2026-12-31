const SAMPLES = 60
/** Under 30 frames a second, with a little room for browsers that keep to exactly 30. */
const SLOW = 34

/** 0: everything, 1: a single band of clouds, 2: the desk in coarse pixels as well. It only ever goes down. */
export class Quality {
  level: 0 | 1 | 2 = 0
  private times: number[] = []

  sample(frameMs: number) {
    // Longer than that, the tab was in the background.
    if (frameMs > 1000 || this.level === 2) return
    this.times.push(frameMs)
    if (this.times.length < SAMPLES) return
    const median = this.times.sort((a, b) => a - b)[SAMPLES / 2]!
    this.times = []
    if (median > SLOW) this.level++
  }
}
