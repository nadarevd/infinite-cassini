/**
 * Journal posts are Markdown files in `content/blog/`, one per post, named by
 * slug. Shared so the pages (through Vite's raw import) and the sitemap module
 * (through the file system) read the same frontmatter the same way.
 *
 * The frontmatter is flat `key: value` lines; values may be quoted. That is
 * all the posts use, so no YAML parser.
 */
export interface PostMeta {
  slug: string
  title: string
  description: string
  topic: string
  published: string
  updated: string
  cover?: string
  /** Leads the journal index while it is the newest featured post. */
  featured: boolean
  /** `draft` and `review` posts only render outside production. */
  status: string
}

export function parsePost(slug: string, raw: string): { meta: PostMeta, body: string } {
  const match = raw.match(/^---\n([\s\S]*?)\n---\n?/)
  const fields: Record<string, string> = {}
  for (const line of match?.[1]?.split('\n') ?? []) {
    const at = line.indexOf(':')
    if (at < 1) continue
    fields[line.slice(0, at).trim()] = line.slice(at + 1).trim().replace(/^"(.*)"$/, '$1')
  }
  return {
    meta: {
      slug,
      title: fields.title ?? slug,
      description: fields.description ?? '',
      topic: fields.topic ?? 'Journal',
      published: fields.published ?? '',
      updated: fields.updated ?? fields.published ?? '',
      cover: fields.cover,
      featured: fields.featured === 'true',
      status: fields.status ?? 'draft',
    },
    body: match ? raw.slice(match[0].length) : raw,
  }
}

export const isPublished = (meta: PostMeta) => meta.status === 'published'
