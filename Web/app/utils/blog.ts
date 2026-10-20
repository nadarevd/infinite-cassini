import { marked } from 'marked'
import { isPublished, parsePost, type PostMeta } from '#shared/utils/blog'

export type { PostMeta }

export interface Post extends PostMeta {
  /** The opening blockquote, shown as the "short answer" box. */
  shortAnswer: string
  html: string
  headings: { id: string, text: string }[]
  minutes: number
}

// Bundled at build time; the site is static, so there is nothing to fetch.
const files = import.meta.glob('../../content/blog/*.md', { query: '?raw', import: 'default', eager: true }) as Record<string, string>

const slugify = (text: string) => text.toLowerCase().replace(/<[^>]+>/g, '').replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '')

function render(slug: string, raw: string): Post {
  const { meta, body } = parsePost(slug, raw)

  // The first blockquote is the short answer; its bold lead-in is the box's label.
  let shortAnswer = ''
  const rest = body.replace(/^> ([\s\S]*?)(?:\n\n|$)/m, (_, quote: string) => {
    shortAnswer = marked.parseInline(quote.replace(/\n> ?/g, ' ').replace(/^\*\*The short answer\.\*\*\s*/, '')) as string
    return ''
  })

  const headings: Post['headings'] = []
  const renderer = new marked.Renderer()
  renderer.heading = function ({ tokens, depth }) {
    const text = this.parser.parseInline(tokens)
    const id = slugify(text)
    if (depth === 2) headings.push({ id, text: text.replace(/<[^>]+>/g, '') })
    return `<h${depth} id="${id}">${text}</h${depth}>`
  }
  const html = marked.parse(rest, { renderer, async: false }) as string
  const words = body.split(/\s+/).length

  return { ...meta, shortAnswer, html, headings, minutes: Math.max(1, Math.round(words / 220)) }
}

const all: Post[] = Object.entries(files)
  .map(([path, raw]) => render(path.split('/').pop()!.replace(/\.md$/, ''), raw))
  .sort((a, b) => b.published.localeCompare(a.published) || a.title.localeCompare(b.title))

/** Drafts show in dev and on Vercel previews, never on the production site. */
export function usePosts(): Post[] {
  const { showDrafts } = useRuntimeConfig().public
  return showDrafts ? all : all.filter(isPublished)
}

export function formatPostDate(iso: string): string {
  if (!iso) return ''
  return new Date(`${iso}T12:00:00Z`).toLocaleDateString('en-CA', { year: 'numeric', month: 'short', day: 'numeric', timeZone: 'UTC' })
}

/** Who signs the posts. One place, so a name can replace it later. */
export const POST_AUTHOR = 'The maker of Meadow'
