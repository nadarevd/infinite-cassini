<script setup lang="ts">
import "@fontsource/inter/400.css";
import "@fontsource/inter/500.css";
import "@fontsource/inter/600.css";
import "@fontsource/inter/700.css";
import "~/assets/css/demo.css";

/**
 * The demo page: Meadow itself, filling the window.
 *
 * No site header, footer or marketing column (`bare` in app.vue): the app is
 * the argument, and anything around it competes with it. The only way back
 * is the app's own "Home" pill.
 */
definePageMeta({ bare: true });

useMeadowSeo({
  title: "Try the Meadow demo",
  description:
    "Walk a map, find songs people left behind, and plant one of your own. The whole Meadow loop, running in your browser.",
});

// The page is the viewport: nothing behind the app may scroll, or a trackpad
// fling drags the map's chrome off screen on iOS Safari.
useHead({
  htmlAttrs: { class: "demo-locked" },
  meta: [{ name: "theme-color", content: "#0b0f0c" }],
});

/**
 * Boot progress, driven by what has actually happened rather than a timer.
 * Each step is a floor: a later step arriving first (a cached style can make
 * tiles and style land in one frame) never moves the bar backwards.
 */
const STEPS = { style: 25, tiles: 55, seeds: 80 } as const;
const progress = ref(0);
function onBoot(step: keyof typeof STEPS) {
  progress.value = Math.max(progress.value, STEPS[step]);
}
const percent = computed(() => (progress.value >= 80 && demoGlassReady.value ? 100 : progress.value));
</script>

<template>
  <main id="main" class="demo-full meadow-demo">
    <DemoApp @boot="onBoot" />
    <DemoLoading :progress="percent" />
  </main>
</template>

<style>
html.demo-locked,
html.demo-locked body {
  height: 100%;
  overflow: hidden;
  overscroll-behavior: none;
  background: #0b0f0c;
  color-scheme: dark;
}
</style>

<style scoped>
.demo-full {
  position: fixed;
  inset: 0;
  height: 100dvh;
  overflow: hidden;
  background: var(--m-paper);
}
</style>
