/**
 * Where "Get Meadow" goes.
 *
 * Meadow is in App Store review with no release date yet; until then there is a public TestFlight beta,
 * so every call-to-action opens the TestFlight invite in a new tab. When the
 * App Store listing exists: paste the real id, flip `APP_STORE_RELEASED`, and
 * `CTA_URL` switches every button on the site at once.
 */
export const APP_STORE_URL = 'https://apps.apple.com/app/meadow/id0000000000'

export const APP_STORE_RELEASED = false

/** The public TestFlight invite. iPhone only; needs Apple's TestFlight app. */
export const TESTFLIGHT_URL = 'https://testflight.apple.com/join/YaWctb12'

export const CTA_URL = APP_STORE_RELEASED ? APP_STORE_URL : TESTFLIGHT_URL

export const CTA_LINK_ATTRS = {
  href: CTA_URL,
  target: '_blank',
  rel: 'noopener noreferrer',
} as const
