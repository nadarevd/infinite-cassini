<script setup lang="ts">
/**
 * A real Meadow screen in the iPhone frame from the design file (Figma, iOS
 * page, "iPhone bezel", iPhone 16 Pro). Screens are simulator captures of the
 * app, composited under the frame offline, so the browser draws one image
 * rather than stacking a frame over a screenshot. Sources are 1350×2760; the
 * 480 and 960 widths cover a phone-sized phone and a desktop hero at 2x.
 */
withDefaults(
  defineProps<{
    screen: string;
    alt: string;
    sizes?: string;
    eager?: boolean;
  }>(),
  { sizes: "300px", eager: false },
);
</script>

<template>
  <img
    class="home-phone"
    :src="`/images/app/phone-${screen}-480.webp`"
    :srcset="`/images/app/phone-${screen}-480.webp 480w, /images/app/phone-${screen}-960.webp 960w`"
    :sizes="sizes"
    width="1350"
    height="2760"
    :alt="alt"
    :loading="eager ? 'eager' : 'lazy'"
    :fetchpriority="eager ? 'high' : undefined"
    decoding="async"
  />
</template>

<style scoped>
/*
 * :where() keeps this default at the lowest specificity, so the width a parent
 * sets on the phone always wins, whatever order the two stylesheets load in.
 * Without it the phone could paint at the full stage width for a moment.
 */
:where(.home-phone) {
  display: block;
  width: 100%;
  height: auto;
}
</style>
