<script setup lang="ts">
import type { Post } from '~/utils/blog'
defineProps<{ post: Post }>()
</script>

<template>
  <NuxtLink :to="`/blog/${post.slug}`" class="post-card">
    <img v-if="post.cover" :src="post.cover" alt="" width="320" height="200" loading="lazy">
    <p class="topic">{{ post.topic }}</p>
    <h3>{{ post.title }}</h3>
    <p class="dek">{{ post.description }}</p>
    <p class="meta"><time :datetime="post.published">{{ formatPostDate(post.published) }}</time> · {{ post.minutes }} min read</p>
  </NuxtLink>
</template>

<style scoped>
.post-card { display: flex; flex-direction: column; gap: 10px; color: inherit; text-decoration: none; }
.post-card img { width: 100%; height: auto; aspect-ratio: 8 / 5; object-fit: cover; border-radius: 20px; margin-bottom: 4px; }
.topic { color: var(--primary); font-size: 13px; font-weight: 600; margin: 0; }
h3 { font-size: 22px; font-weight: 600; line-height: 1.25; margin: 0; text-wrap: balance; }
.post-card:hover h3 { text-decoration: underline; text-underline-offset: 4px; }
.dek { color: var(--muted-foreground); font-size: 15px; line-height: 1.55; margin: 0; }
.meta { color: var(--muted-foreground); font-size: 13px; margin: 0; }
</style>
