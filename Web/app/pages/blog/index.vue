<script setup lang="ts">
import { Search } from '@lucide/vue'
useMeadowSeo({
  title: 'Journal — Meadow',
  description: 'Guides to finding music on foot, notes from Toronto, and what is new in Meadow, written by the person who builds it.',
})

const posts = usePosts()
const topics = ['All', ...new Set(posts.map(post => post.topic))]
const topic = ref('All')
const query = ref('')

const filtered = computed(() => {
  const q = query.value.trim().toLowerCase()
  return posts.filter(post =>
    (topic.value === 'All' || post.topic === topic.value)
    && (!q || `${post.title} ${post.description}`.toLowerCase().includes(q)))
})
// The newest post leads only on the unfiltered list; a filter shows a plain grid.
const featured = computed(() => (topic.value === 'All' && !query.value.trim() ? (filtered.value.find(post => post.featured) ?? filtered.value[0]) : undefined))
const rest = computed(() => filtered.value.filter(post => post !== featured.value))
</script>

<template>
  <main id="main" class="content-page journal">
    <header class="page-intro">
      <p class="eyebrow">Journal</p>
      <h1>Field notes from Meadow</h1>
      <p class="page-description">Guides to finding music on foot, notes from Toronto, and what's new in the app. Written by the person who builds it.</p>
    </header>

    <template v-if="posts.length">
      <div class="topic-bar">
        <div class="topics" role="group" aria-label="Filter by topic">
          <button v-for="t in topics" :key="t" type="button" class="chip" :aria-pressed="topic === t" @click="topic = t">{{ t }}</button>
        </div>
        <label class="search">
          <Search :size="16" aria-hidden="true" />
          <span class="visually-hidden">Search the journal</span>
          <input v-model="query" type="search" placeholder="Search the journal">
        </label>
      </div>

      <NuxtLink v-if="featured" :to="`/blog/${featured.slug}`" class="featured">
        <img v-if="featured.cover" :src="featured.cover" alt="" width="620" height="420">
        <div>
          <p class="topic">Featured · {{ featured.topic }}</p>
          <h2>{{ featured.title }}</h2>
          <p class="dek">{{ featured.description }}</p>
          <p class="meta"><time :datetime="featured.published">{{ formatPostDate(featured.published) }}</time> · {{ featured.minutes }} min read</p>
        </div>
      </NuxtLink>

      <section v-if="rest.length" aria-labelledby="latest-title">
        <h2 id="latest-title" class="section-head">{{ featured ? 'Latest' : `${topic === 'All' ? 'Results' : topic}` }}</h2>
        <ul class="post-grid">
          <li v-for="post in rest" :key="post.slug"><BlogPostCard :post="post" /></li>
        </ul>
      </section>
      <p v-else-if="!featured" class="empty">Nothing matches that yet.</p>
    </template>
    <p v-else class="empty">The first posts are on their way.</p>
  </main>
</template>

<style scoped>
.topic-bar { display: flex; gap: 16px; align-items: center; justify-content: space-between; flex-wrap: wrap; margin-bottom: 48px; }
.topics { display: flex; gap: 8px; flex-wrap: wrap; }
.chip { border: 0; border-radius: 999px; padding: 9px 16px; font: inherit; font-size: 14px; font-weight: 500; background: #f2f2f7; color: var(--foreground); cursor: pointer; }
.chip[aria-pressed='true'] { background: var(--foreground); color: var(--background); }
.chip:focus-visible, .search:focus-within { outline: 2px solid var(--primary); outline-offset: 2px; }
.search { display: flex; gap: 8px; align-items: center; border: 1px solid var(--border); border-radius: 999px; padding: 8px 16px; color: var(--muted-foreground); width: 240px; }
.search input { border: 0; outline: 0; font: inherit; font-size: 14px; width: 100%; background: transparent; color: var(--foreground); }
.featured { display: grid; grid-template-columns: 1.3fr 1fr; gap: 48px; align-items: center; color: inherit; text-decoration: none; margin-bottom: 72px; }
.featured img { width: 100%; height: auto; aspect-ratio: 31 / 21; object-fit: cover; border-radius: 28px; }
.featured h2 { font-size: 36px; font-weight: 700; line-height: 1.1; margin: 12px 0 16px; text-wrap: balance; }
.featured:hover h2 { text-decoration: underline; text-underline-offset: 4px; }
.topic { color: var(--primary); font-size: 13px; font-weight: 600; margin: 0; }
.dek { color: var(--muted-foreground); font-size: 17px; line-height: 1.6; margin: 0 0 16px; }
.meta { color: var(--muted-foreground); font-size: 14px; margin: 0; }
.section-head { border-top: 1px solid var(--border); padding-top: 24px; margin-bottom: 32px; font-size: 28px; font-weight: 700; }
.post-grid { list-style: none; padding: 0; margin: 0; display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 56px 32px; }
.empty { color: var(--muted-foreground); font-size: 17px; }
.visually-hidden { position: absolute; width: 1px; height: 1px; overflow: hidden; clip: rect(0 0 0 0); }
@media (max-width: 900px) {
  .featured { grid-template-columns: 1fr; gap: 24px; }
  .featured h2 { font-size: 28px; }
  .post-grid { grid-template-columns: repeat(2, minmax(0, 1fr)); }
}
@media (max-width: 600px) {
  .post-grid { grid-template-columns: 1fr; }
  .search { width: 100%; }
}
</style>
