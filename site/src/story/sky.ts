export type SkyPhase = 'dawn' | 'day' | 'sunset' | 'night'

/** The same hours as DayPhase in Environment.swift. */
export function phaseAt(hour: number): SkyPhase {
  if (hour === 5 || hour === 6) return 'dawn'
  if (hour >= 7 && hour <= 16) return 'day'
  if (hour === 17 || hour === 18) return 'sunset'
  return 'night'
}
