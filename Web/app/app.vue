<script setup lang="ts">
/* A page that sets `bare: true` in its page meta (the full-screen /demo) is
   the whole viewport: the site header and footer would sit over the app. */
const route = useRoute()
</script>

<template>
  <NuxtPage v-if="route.meta.bare" />
  <MeadowSite v-else><NuxtPage /></MeadowSite>
</template>
