<script setup lang="ts">
import { CTA_LINK_ATTRS } from "~/utils/appStore";

/**
 * The site's one call-to-action link.
 *
 * Opens Meadow's App Store listing in a new tab (the App Store app itself on
 * an iPhone). The address lives in ~/utils/appStore.
 */
</script>

<template>
  <a class="app-store-link" v-bind="CTA_LINK_ATTRS">
    <slot />
  </a>
</template>

<style scoped>
/* Most callers pass `.button`, which brings its own layout and must win, hence
   the :not(). This is only for the bare uses, like the footer's link list. */
.app-store-link:not(.button) {
  display: inline-flex;
  align-items: center;
  gap: 10px;
}
</style>
