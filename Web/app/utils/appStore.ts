/**
 * Where "Get Meadow" goes.
 *
 * Meadow has been on the App Store since 15 December 2026 (version 1.2.2), so
 * every call-to-action opens the App Store listing. On an iPhone the link
 * opens the App Store app directly; elsewhere it opens the listing's web page.
 * The link has no country code, so Apple sends each visitor to their own
 * storefront.
 *
 * `APP_STORE_ID` also feeds the Smart App Banner in nuxt.config.ts (the bar
 * Safari on iPhone shows at the top of the page with a "View" or "Open"
 * button). Keep the two in step: nuxt.config.ts cannot import from here.
 */
export const APP_STORE_ID = '6819078888'

export const APP_STORE_URL = `https://apps.apple.com/app/meadow/id${APP_STORE_ID}`

export const CTA_URL = APP_STORE_URL

export const CTA_LINK_ATTRS = {
  href: CTA_URL,
  target: '_blank',
  rel: 'noopener noreferrer',
} as const
