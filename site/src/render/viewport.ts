const ROWS = 360
/** The street the app exported is this wide. */
const COLUMNS = 640

/** The size of the picture in its own pixels, each `scale` device pixels wide. */
export function fitViewport(cssW: number, cssH: number, dpr: number): { width: number; height: number; scale: number } {
  const w = cssW * dpr
  const h = cssH * dpr
  const scale = Math.max(1, Math.round(h / ROWS), Math.ceil(w / COLUMNS))
  return { width: Math.ceil(w / scale), height: Math.ceil(h / scale), scale }
}
