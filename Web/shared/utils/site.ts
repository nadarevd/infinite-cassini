/**
 * The site's one public origin, shared by the app (canonical, og:url, JSON-LD)
 * and the server (sitemap.xml, robots.txt).
 *
 * www, not the apex: Vercel 308-redirects plantasong.com to www.plantasong.com,
 * so a canonical or sitemap entry on the apex points search engines at a
 * redirect, and Google treated every page as a duplicate of a URL it could not
 * index. Change the domain setup and this together.
 */
export const SITE_URL = 'https://www.plantasong.com'

/**
 * Paths kept out of search: robots.txt disallows them and the sitemap omits
 * them. The page itself still sets `noindex` through useMeadowSeo.
 */
export const NOINDEX_PATHS = ['/login']
