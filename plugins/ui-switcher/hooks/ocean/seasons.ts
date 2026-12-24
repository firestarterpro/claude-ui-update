// Seasonal calendar. Add new rows here when the art warning shows.
export const SEASONS: readonly (readonly [string, string, string, string])[] = [
  ['2026-12-21', '2026-12-28', 'christmas', 'Christmas'],
  ['2026-12-29', '2027-01-03', 'newyear', 'New Year'],
  ['2027-01-16', '2027-01-22', 'penguins', 'Penguin Awareness'],
  ['2027-02-05', '2027-02-09', 'lunar', 'Lunar New Year'],
  ['2027-02-12', '2027-02-15', 'valentine', 'Valentine’s'],
  ['2027-02-19', '2027-02-22', 'whaleday', 'World Whale Day'],
  ['2027-03-15', '2027-03-18', 'stpatrick', 'St. Patrick’s'],
  ['2027-03-19', '2027-03-23', 'spring', 'Spring hatchlings'],
  ['2027-03-26', '2027-03-29', 'easter', 'Easter'],
  ['2027-04-01', '2027-04-02', 'aprilfools', 'April Fools'],
  ['2027-04-20', '2027-04-25', 'earthday', 'Earth Day'],
]
export const ART_ENDS = '2027-04-30'
export const WARN_FROM = '2027-04-09'

export function day(now: number): string {
  const d = new Date(now)
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`
}

export function seasonOn(now: number): string {
  const today = day(now)
  return SEASONS.find(s => today >= s[0] && today <= s[1])?.[2] ?? 'none'
}

export function artWarning(now: number): string | null {
  const today = day(now)
  if (today < WARN_FROM) return null
  if (today > ART_ENDS) return '🎨 Seasonal art has run out. Ask Claude to update the UI switcher.'
  const left = Math.round((Date.parse(ART_ENDS) - Date.parse(today)) / 86_400_000)
  return `🎨 Seasonal art ends in ${left} days. Ask Claude to update it before then.`
}
