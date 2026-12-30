<script setup lang="ts">
/**
 * The frame round every page: top bar, content, footer. It stays put while
 * pages change under it. The bar floats over the top of the page, so the first
 * section should start with about 90px of its own ground behind it.
 *
 * Page meta: `bare` is the full-screen /demo, which gets no frame at all.
 */
import '@fontsource/inter/400.css'
import '@fontsource/inter/500.css'
import '@fontsource/inter/700.css'
import '@fontsource-variable/archivo/standard.css'
import '@fontsource/caveat/700.css'
import SiteFooter from '~/components/site/SiteFooter.vue'
import SiteNav from '~/components/site/SiteNav.vue'

const route = useRoute()
</script>

<template>
  <NuxtPage v-if="route.meta.bare" />
  <div v-else class="site">
    <SiteNav />
    <NuxtPage />
    <SiteFooter :walk="route.path === '/'" />
    <BaseToast />
  </div>
</template>
