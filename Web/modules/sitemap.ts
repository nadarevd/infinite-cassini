import { execFileSync } from 'node:child_process'
import { mkdirSync, readFileSync, readdirSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import { defineNuxtModule } from '@nuxt/kit'
import type { NuxtPage } from '@nuxt/schema'
import { isPublished, parsePost } from '../shared/utils/blog'
import { NOINDEX_PATHS, SITE_URL } from '../shared/utils/site'

/**
 * Writes sitemap.xml and robots.txt into the build output from the routes Nuxt
 * actually resolved, so a new page is listed without anybody remembering a
 * hand-kept XML file (the old one had every lastmod frozen on one day and the
 * apex host, which redirects).
 *
 * lastmod is the last commit that touched the page's own file. Shared
 * components are not counted, so it can understate how recently a page's
 * content changed, never overstate it. On a shallow clone, which is how Vercel
 * checks out, every file's history is the one grafted commit, so that date
 * would be a lie; entries then carry no lastmod at all.
 *
 * Plain files rather than server routes: there is nothing to render per
 * request, and a static file is what Vercel's CDN serves best.
 */
interface SitemapEntry {
  path: string
  lastmod?: string
}

function git(args: string[], cwd: string): string {
  try {
    return execFileSync('git', args, { cwd, encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] }).trim()
  }
  catch {
    return ''
  }
}

function staticPages(pages: NuxtPage[]): NuxtPage[] {
  return pages.flatMap(page => [
    ...(page.path.includes(':') ? [] : [page]),
    ...staticPages(page.children ?? []),
  ])
}

function sitemapXml(entries: SitemapEntry[]): string {
  const urls = entries.map(({ path, lastmod }) =>
    `  <url><loc>${SITE_URL}${path}</loc>${lastmod ? `<lastmod>${lastmod}</lastmod>` : ''}</url>`)
  return `<?xml version="1.0" encoding="UTF-8"?>
<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">
${urls.join('\n')}
</urlset>
`
}

/**
 * Answer-engine crawlers, named outright. `*` already lets them in, but an
 * explicit group is what some of their docs tell site owners to add, and it
 * keeps a later blanket Disallow from shutting them out by accident.
 */
const AI_CRAWLERS = [
  'meta-webindexer',
  'meta-externalagent',
  'GPTBot',
  'OAI-SearchBot',
  'ChatGPT-User',
  'ClaudeBot',
  'Claude-SearchBot',
  'PerplexityBot',
  'Google-Extended',
  'Applebot-Extended',
]

function robotsTxt(): string {
  const rules = ['Allow: /', ...NOINDEX_PATHS.map(path => `Disallow: ${path}`)]
  return [
    '# Meadow',
    'User-agent: *',
    ...rules,
    '',
    ...AI_CRAWLERS.map(agent => `User-agent: ${agent}`),
    ...rules,
    '',
    `Sitemap: ${SITE_URL}/sitemap.xml`,
    '',
  ].join('\n')
}

export default defineNuxtModule({
  meta: { name: 'meadow-sitemap' },
  setup(_, nuxt) {
    if (nuxt.options.dev) return

    const cwd = nuxt.options.rootDir
    const fullHistory = git(['rev-parse', '--is-shallow-repository'], cwd) === 'false'
    // Registered as a public-asset directory rather than written into the
    // output afterwards: Nitro lists its public files when it bundles the
    // server, and a file added after that is a 404 under `nuxt preview`.
    const outDir = join(nuxt.options.buildDir, 'meadow-seo')
    nuxt.options.nitro.publicAssets = [...(nuxt.options.nitro.publicAssets ?? []), { dir: outDir, baseURL: '/' }]

    nuxt.hook('pages:resolved', (pages) => {
      const entries: SitemapEntry[] = staticPages(pages)
        .filter(page => !NOINDEX_PATHS.includes(page.path))
        .sort((a, b) => a.path.localeCompare(b.path))
        .map((page) => {
          const lastmod = fullHistory && page.file ? git(['log', '-1', '--format=%cs', '--', page.file], cwd) : ''
          return lastmod ? { path: page.path, lastmod } : { path: page.path }
        })
      // Journal posts are one dynamic route, so list the published ones by hand,
      // dated by their own `updated` line rather than git.
      const blogDir = join(cwd, 'content/blog')
      for (const file of readdirSync(blogDir).filter(f => f.endsWith('.md'))) {
        const { meta } = parsePost(file.replace(/\.md$/, ''), readFileSync(join(blogDir, file), 'utf8'))
        if (isPublished(meta)) entries.push({ path: `/blog/${meta.slug}`, lastmod: meta.updated })
      }
      mkdirSync(outDir, { recursive: true })
      writeFileSync(join(outDir, 'sitemap.xml'), sitemapXml(entries))
      writeFileSync(join(outDir, 'robots.txt'), robotsTxt())
    })
  },
})
