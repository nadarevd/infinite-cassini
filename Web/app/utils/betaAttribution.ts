/**
 * Where a /download (or old /beta) visitor came from, and the two counts the page sends.
 *
 * The counts go to Meadow's own server (`log_beta_visit`, sheepjet migration
 * 037), never to a third party. What is sent is the link's tags and nothing
 * about the visitor: no id, no cookie, no storage, and the request omits
 * credentials and the referrer. The server keeps no IP and rounds the time to
 * the hour. A browser that asks not to be tracked (Do Not Track or Global
 * Privacy Control) sends nothing at all.
 *
 * The rules below mirror 037's, so a malformed tag is dropped here rather
 * than refused there and the visit still counts.
 */

export interface BetaAttribution {
  source: string | null
  medium: string | null
  campaign: string | null
  content: string | null
  ref: string | null
}

export type BetaEvent = 'visit' | 'testflight_click'

const TAG = /^[a-z0-9][a-z0-9._-]{0,63}$/
const CODE = /^[0-9A-HJKMNP-TV-Z]{8}$/

function first(value: unknown): string {
  const v = Array.isArray(value) ? value[0] : value
  return typeof v === 'string' ? v : ''
}

export function normalizeTag(raw: unknown): string | null {
  const v = first(raw).trim().toLowerCase()
  return TAG.test(v) ? v : null
}

/** As typed or linked: case, dashes and spaces ignored; O, I and L read as 0, 1, 1. */
export function normalizeReferralCode(raw: unknown): string | null {
  const v = first(raw)
    .toUpperCase()
    .replace(/[\s-]/g, '')
    .replace(/O/g, '0')
    .replace(/[IL]/g, '1')
  return CODE.test(v) ? v : null
}

export function readBetaAttribution(query: Record<string, unknown>): BetaAttribution {
  return {
    source: normalizeTag(query.utm_source),
    medium: normalizeTag(query.utm_medium),
    campaign: normalizeTag(query.utm_campaign),
    content: normalizeTag(query.utm_content),
    ref: normalizeReferralCode(query.ref),
  }
}

/** Do Not Track or Global Privacy Control, in any of the places browsers put them. */
export function prefersNoTracking(): boolean {
  if (typeof navigator === 'undefined') return true
  const nav = navigator as Navigator & { globalPrivacyControl?: boolean; msDoNotTrack?: string }
  const win = window as Window & { doNotTrack?: string }
  return nav.globalPrivacyControl === true
    || nav.doNotTrack === '1' || nav.doNotTrack === 'yes'
    || win.doNotTrack === '1' || nav.msDoNotTrack === '1'
}

/**
 * Fire and forget. `keepalive` lets the click's request outlive the tab
 * switching to the App Store (`testflight_click` is that tap; the name dates
 * from the beta and the server accepts only these two); a failure costs one count and is never shown.
 */
export function logBetaEvent(api: string, event: BetaEvent, attribution: BetaAttribution): void {
  if (prefersNoTracking()) return
  fetch(`${api.replace(/\/+$/, '')}/rpc/log_beta_visit`, {
    method: 'POST',
    keepalive: true,
    credentials: 'omit',
    referrerPolicy: 'no-referrer',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ event, ...attribution }),
  }).catch(() => {})
}
