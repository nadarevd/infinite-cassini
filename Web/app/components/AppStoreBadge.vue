<script setup lang="ts">
import { CTA_LINK_ATTRS } from "~/utils/appStore";

/**
 * Apple's "Download on the App Store" badge, linking to the listing.
 *
 * The artwork in /images/badges is Apple's own file, unmodified, as their
 * marketing guidelines require: do not recolour, crop or redraw it, keep it
 * at least 40px tall, and leave clear space of a quarter of its height around
 * it (the margin on the image below).
 */
withDefaults(defineProps<{ height?: number }>(), { height: 52 });
</script>

<template>
  <a class="app-store-badge" v-bind="CTA_LINK_ATTRS" aria-label="Download Meadow on the App Store">
    <img
      src="/images/badges/app-store-black.svg"
      alt="Download on the App Store"
      :height="height"
      :width="Math.round(height * 2.9916)"
    />
  </a>
</template>

<style scoped>
.app-store-badge {
  display: inline-flex;
  border-radius: 9px;
  transition: transform 160ms ease, opacity 160ms ease;
}
.app-store-badge:hover { transform: translateY(-1px); }
.app-store-badge:active { transform: none; opacity: 0.85; }
.app-store-badge:focus-visible { outline: 2px solid var(--primary); outline-offset: 4px; }
.app-store-badge img { display: block; }
@media (prefers-reduced-motion: reduce) {
  .app-store-badge { transition: none; }
  .app-store-badge:hover { transform: none; }
}
</style>
