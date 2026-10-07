<script setup lang="ts">
import { CTA_LINK_ATTRS } from "~/utils/appStore";

/**
 * The site's one call-to-action link.
 *
 * Opens the public TestFlight beta in a new tab today, and the App Store
 * listing once `APP_STORE_RELEASED` is flipped in ~/utils/appStore.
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
