<script setup lang="ts">
import { Link2 } from '@lucide/vue'
import { SITE_URL } from '#shared/utils/site'

const route = useRoute()
const posts = usePosts()
const post = posts.find(p => p.slug === route.params.slug)
if (!post) throw createError({ statusCode: 404, statusMessage: 'Post not found', fatal: true })

useMeadowSeo({ title: `${post.title} — Meadow`, description: post.description, image: post.cover, noindex: post.status !== 'published' })

const url = `${SITE_URL}/blog/${post.slug}`
// Article markup is what answer engines read for the author and the two dates.
useHead({
  script: [{
    key: 'article-ld',
    type: 'application/ld+json',
    innerHTML: JSON.stringify({
      '@context': 'https://schema.org',
      '@type': 'BlogPosting',
      headline: post.title,
      description: post.description,
      datePublished: post.published,
      dateModified: post.updated,
      author: { '@type': 'Person', name: POST_AUTHOR },
      publisher: { '@type': 'Organization', name: 'Meadow', url: SITE_URL },
      mainEntityOfPage: url,
      ...(post.cover ? { image: `${SITE_URL}${post.cover}` } : {}),
    }),
  }],
})

const related = posts.filter(p => p.slug !== post.slug).sort((a, b) => Number(b.topic === post.topic) - Number(a.topic === post.topic)).slice(0, 3)
const shareOnX = `https://x.com/intent/post?text=${encodeURIComponent(post.title)}&url=${encodeURIComponent(url)}`

const copied = ref(false)
async function copyLink() {
  try {
    await navigator.clipboard.writeText(url)
    copied.value = true
    setTimeout(() => { copied.value = false }, 2000)
  }
  catch { /* clipboard blocked; the address bar still has the link */ }
}

// The contents list follows the reader: the last heading scrolled past is current.
const current = ref('')
onMounted(() => {
  const observer = new IntersectionObserver((entries) => {
    for (const entry of entries) if (entry.isIntersecting) current.value = entry.target.id
  }, { rootMargin: '0px 0px -70% 0px' })
  for (const h of post.headings) {
    const el = document.getElementById(h.id)
    if (el) observer.observe(el)
  }
  onBeforeUnmount(() => observer.disconnect())
})
</script>

<template>
  <main id="main" class="content-page article-page">
    <nav class="breadcrumb" aria-label="Breadcrumb"><NuxtLink to="/blog">Journal</NuxtLink><span aria-hidden="true">/</span><span>{{ post.topic }}</span></nav>
    <div class="columns">
      <article>
        <p class="eyebrow">{{ post.topic }}</p>
        <h1>{{ post.title }}</h1>
        <p class="dek">{{ post.description }}</p>
        <div class="byline">
          <div>
            <p class="author">{{ POST_AUTHOR }}</p>
            <p class="dates">Published <time :datetime="post.published">{{ formatPostDate(post.published) }}</time><template v-if="post.updated !== post.published"> · Updated <time :datetime="post.updated">{{ formatPostDate(post.updated) }}</time></template> · {{ post.minutes }} min read</p>
          </div>
          <div class="share">
            <button type="button" @click="copyLink"><Link2 :size="15" aria-hidden="true" />{{ copied ? 'Copied' : 'Copy link' }}</button>
            <a :href="shareOnX" target="_blank" rel="noopener">Share on X</a>
          </div>
        </div>
        <p v-if="post.status !== 'published'" class="draft-flag">Draft preview. Not visible on the live site.</p>
        <img v-if="post.cover" class="cover" :src="post.cover" alt="" width="720" height="405">
        <aside v-if="post.shortAnswer" id="short-answer" class="short-answer" aria-label="The short answer">
          <p class="label">The short answer</p>
          <p v-html="post.shortAnswer" />
        </aside>
        <div class="prose" v-html="post.html" />
        <div class="inline-cta">
          <div><p class="cta-title">Try Meadow</p><p class="cta-sub">Free public beta for iPhone</p></div>
          <AppStoreLink class="button-app join">Join the beta</AppStoreLink>
        </div>
      </article>

      <aside class="sidebar">
        <nav v-if="post.headings.length" aria-label="On this page">
          <p class="toc-title">On this page</p>
          <ul>
            <li v-if="post.shortAnswer"><a href="#short-answer" :aria-current="current === 'short-answer' || !current ? 'true' : undefined">The short answer</a></li>
            <li v-for="h in post.headings" :key="h.id"><a :href="`#${h.id}`" :aria-current="current === h.id ? 'true' : undefined">{{ h.text }}</a></li>
          </ul>
        </nav>
        <div class="side-cta">
          <p class="cta-title">Leave a song somewhere</p>
          <p class="cta-sub">Meadow is free while it's in beta.</p>
          <AppStoreLink class="button-app join">Join the beta</AppStoreLink>
        </div>
      </aside>
    </div>

    <section v-if="related.length" class="related" aria-labelledby="related-title">
      <h2 id="related-title">Keep reading</h2>
      <ul><li v-for="p in related" :key="p.slug"><BlogPostCard :post="p" /></li></ul>
    </section>
  </main>
</template>

<style scoped>
.breadcrumb { display: flex; gap: 8px; font-size: 14px; color: var(--muted-foreground); margin-bottom: 40px; }
.breadcrumb a { color: var(--primary); text-decoration: none; font-weight: 500; }
.columns { display: grid; grid-template-columns: minmax(0, 720px) 240px; gap: 80px; justify-content: space-between; }
article h1 { font-size: 52px; font-weight: 700; line-height: 1.08; letter-spacing: -0.02em; }
.dek { color: var(--muted-foreground); font-size: 21px; line-height: 1.5; margin: 24px 0 28px; }
.byline { display: flex; align-items: center; justify-content: space-between; gap: 16px; flex-wrap: wrap; padding-bottom: 20px; border-bottom: 1px solid var(--border); margin-bottom: 28px; }
.author { font-weight: 600; font-size: 15px; margin: 0; }
.dates { color: var(--muted-foreground); font-size: 13px; margin: 2px 0 0; }
.share { display: flex; gap: 8px; }
.share button, .share a { display: inline-flex; align-items: center; gap: 6px; border: 1px solid var(--border); border-radius: 999px; padding: 8px 14px; font: inherit; font-size: 13px; font-weight: 500; background: none; color: var(--foreground); text-decoration: none; cursor: pointer; }
.draft-flag { background: #fff4d6; border-radius: 12px; padding: 10px 14px; font-size: 14px; }
.cover { width: 100%; height: auto; aspect-ratio: 16 / 9; object-fit: cover; border-radius: 24px; margin-bottom: 28px; }
.short-answer { background: #e7f8ec; border-radius: 20px; padding: 24px 28px; margin-bottom: 12px; scroll-margin-top: 100px; }
.short-answer .label { color: var(--primary); font-size: 12px; font-weight: 700; text-transform: uppercase; letter-spacing: 0.04em; margin: 0 0 8px; }
.short-answer p:last-child { font-size: 16px; line-height: 1.6; margin: 0; }
.prose { font-size: 18px; line-height: 1.7; }
.prose :deep(h2) { font-size: 30px; font-weight: 700; line-height: 1.2; margin: 48px 0 16px; scroll-margin-top: 100px; }
.prose :deep(p), .prose :deep(ul) { margin: 0 0 20px; }
.prose :deep(a) { color: var(--primary); }
.prose :deep(blockquote) { border-left: 4px solid var(--accent); margin: 32px 0; padding-left: 24px; font-size: 24px; font-weight: 600; line-height: 1.35; }
.prose :deep(table) { width: 100%; border-collapse: collapse; font-size: 15px; margin: 0 0 20px; display: block; overflow-x: auto; }
.prose :deep(th), .prose :deep(td) { text-align: left; padding: 10px 12px; border-bottom: 1px solid var(--border); vertical-align: top; }
.inline-cta { display: flex; align-items: center; justify-content: space-between; gap: 16px; border: 1px solid var(--border); border-radius: 20px; padding: 20px 24px; margin-top: 40px; }
.cta-title { font-weight: 600; font-size: 16px; margin: 0; }
.cta-sub { color: var(--muted-foreground); font-size: 14px; margin: 2px 0 12px; }
.inline-cta .cta-sub { margin-bottom: 0; }
.join { background: var(--accent); color: var(--on-accent); min-height: 44px; padding: 0 20px; border-radius: 999px; font-size: 15px; font-weight: 600; text-decoration: none; }
.join:hover { background: var(--accent-hover); }
.sidebar { position: sticky; top: 110px; align-self: start; display: flex; flex-direction: column; gap: 28px; }
.toc-title { font-size: 12px; font-weight: 700; color: var(--muted-foreground); text-transform: uppercase; letter-spacing: 0.04em; margin: 0 0 12px; }
.sidebar ul { list-style: none; margin: 0; padding: 0; display: flex; flex-direction: column; gap: 10px; }
.sidebar li a { display: block; border-left: 2px solid var(--border); padding-left: 12px; font-size: 14px; color: var(--muted-foreground); text-decoration: none; }
.sidebar li a[aria-current='true'] { border-color: var(--accent); color: var(--foreground); font-weight: 600; }
.side-cta { background: #f2f2f7; border-radius: 20px; padding: 20px; }
.related { border-top: 1px solid var(--border); margin-top: 72px; padding-top: 40px; }
.related h2 { font-size: 28px; font-weight: 700; margin-bottom: 24px; }
.related ul { list-style: none; padding: 0; margin: 0; display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 32px; }
@media (max-width: 960px) {
  .columns { grid-template-columns: 1fr; gap: 40px; }
  .sidebar { position: static; }
  .sidebar nav { display: none; }
  .related ul { grid-template-columns: 1fr; }
}
@media (max-width: 600px) {
  article h1 { font-size: 36px; }
  .dek { font-size: 18px; }
  .inline-cta { flex-direction: column; align-items: flex-start; }
}
</style>
