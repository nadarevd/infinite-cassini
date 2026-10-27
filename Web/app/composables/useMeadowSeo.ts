/**
 * Every page's head, in one call.
 *
 * `useSeoMeta({ title, description })` only writes the two tags you name, so
 * the site shipped with no og:* or twitter:* tags at all. Scrapers then guess:
 * Slack, iMessage and X were picking the first sizeable image on the page —
 * the album covers in the song carousel — instead of anything we chose.
 *
 * This writes the full set from one title/description pair, always with an
 * absolute URL (relative og:image is ignored by most scrapers) and always
 * naming Meadow, since the domain says plantasong.com and the product does not.
 */
// SITE_URL lives in shared/utils/site.ts so the sitemap and robots.txt use
// the same origin.

/**
 * The share card: album covers in a 3D fan under "Plant songs in real places",
 * after App Store panel 1 (Figma 900:3847). A new file name rather than a new
 * og-meadow.jpg, because X and iMessage cache the image by URL for days.
 */
export const DEFAULT_OG_IMAGE = '/images/og-meadow-albums.jpg'

interface MeadowSeoOptions {
  /** The <title>, which is also og:title. Include "Meadow" — see below. */
  title: string
  description: string
  /** Root-relative path to a page-specific share image. */
  image?: string
  /** Alt text for the share image, read aloud by Mastodon and screen readers. */
  imageAlt?: string
  /** Thin or private pages (login) that should not be in search results. */
  noindex?: boolean
}

export function useMeadowSeo(options: MeadowSeoOptions) {
  const route = useRoute()

  // One canonical spelling per page: no trailing slash except the root, and no
  // query string, so a shared /pricing?ref=x link still consolidates.
  const path = route.path.replace(/\/+$/, '')
  const url = `${SITE_URL}${path || '/'}`
  const image = `${SITE_URL}${options.image ?? DEFAULT_OG_IMAGE}`
  const imageAlt = options.imageAlt
    ?? 'The Meadow wordmark and "Plant songs in real places" over album covers by BTS, Taylor Swift, Drake, Kendrick Lamar, Niall Horan and SZA, standing in a fan above a timeline marked "planted Oct 19".'

  useSeoMeta({
    title: options.title,
    description: options.description,
    ogSiteName: 'Meadow',
    ogType: 'website',
    ogLocale: 'en_US',
    ogUrl: url,
    ogTitle: options.title,
    ogDescription: options.description,
    ogImage: image,
    ogImageWidth: 1200,
    ogImageHeight: 630,
    ogImageType: 'image/jpeg',
    ogImageAlt: imageAlt,
    twitterCard: 'summary_large_image',
    twitterTitle: options.title,
    twitterDescription: options.description,
    twitterImage: image,
    twitterImageAlt: imageAlt,
    themeColor: '#34C759',
    robots: options.noindex ? 'noindex, nofollow' : 'index, follow, max-image-preview:large',
  })

  useHead({ link: [{ rel: 'canonical', href: url }] })

  // Every page but the home page says where it sits under the home page.
  // JSON-LD only: the site's routes are one level deep and the header already
  // marks the current one, so a visible trail would repeat it.
  if (path && !options.noindex) {
    useHead({
      script: [{
        key: 'breadcrumb-ld',
        type: 'application/ld+json',
        innerHTML: JSON.stringify(breadcrumbSchema(breadcrumbName(options.title), url)),
      }],
    })
  }
}
