<script setup lang="ts">
import { GlassContainer } from "@wxperia/liquid-glass-vue";

/**
 * Liquid Glass, via `@wxperia/liquid-glass-vue`. The site's only glass.
 *
 * The package refracts what is behind an element through an SVG displacement
 * map, which is the part CSS cannot do — a blur alone stays flat, and iOS 26's
 * glass bends what is under it.
 *
 * Three things it does that have to be worked around:
 *
 * 1. **It builds the displacement map at `glassSize`, which defaults to
 *    270×69.** The filter region is that map, so on anything larger only a
 *    corner of the element frosts and the rest stays clear. This measures the
 *    host and feeds the real size back in.
 * 2. It reads `window.navigator` during setup, so it cannot be server
 *    rendered. `<ClientOnly>`, with the CSS treatment as the fallback, so the
 *    prerendered HTML still paints a pane rather than a hole.
 * 3. Its inner element is hardcoded to `display: inline-flex; align-items:
 *    center` with its own padding, and nothing in its chain lets a child
 *    shrink — it was written for pill-shaped buttons. `padding: 0`, one
 *    full-width child, and `min-height: 0` all the way down turn it back into
 *    a plain container that can hold something scrollable.
 *
 * On Firefox the package drops the SVG filter itself and leaves the blur, so it
 * degrades the same way the fallback does.
 */
withDefaults(
  defineProps<{
    radius?: number;
    /** How hard the backdrop bends. Low: this sits under readable text. */
    displacement?: number;
    blur?: number;
    saturation?: number;
    /**
     * Glass over a light background. The package lifts its own blur for this,
     * and the pane's highlights have to invert with it: on white, a bright top
     * bevel is invisible and a dark one is what reads as an edge.
     */
    overLight?: boolean;
    /** Colour laid over the refraction. A pane with no tint is just a lens. */
    tint?: string;
  }>(),
  {
    radius: 28,
    displacement: 16,
    blur: 0.42,
    saturation: 170,
    overLight: false,
    tint: "",
  },
);

const host = ref<HTMLElement>();
/** Seeded large enough that the first paint is never a 270×69 patch. */
const size = ref({ width: 360, height: 640 });
let observer: ResizeObserver | undefined;

onMounted(() => {
  if (!host.value) return;
  observer = new ResizeObserver(([entry]) => {
    const box = entry?.contentRect;
    if (!box?.width || !box?.height) return;
    // Whole pixels: the map is raster, and resizing it every fractional pixel
    // during a sheet's open animation would rebuild it dozens of times.
    const width = Math.round(box.width);
    const height = Math.round(box.height);
    if (width !== size.value.width || height !== size.value.height) {
      size.value = { width, height };
    }
  });
  observer.observe(host.value);
});

onBeforeUnmount(() => observer?.disconnect());
</script>

<template>
  <div
    ref="host"
    class="glass-host"
    :class="{ 'over-light': overLight }"
    :style="tint ? { '--glass-tint': tint } : undefined"
  >
    <ClientOnly>
      <GlassContainer
        :corner-radius="radius"
        :displacement-scale="displacement"
        :blur-amount="blur"
        :saturation="saturation"
        :aberration-intensity="1"
        :glass-size="size"
        :over-light="overLight"
        padding="0"
        class-name="demo-glass"
      >
        <div class="glass-child">
          <slot />
        </div>
      </GlassContainer>

      <!-- Rendered during prerender and before hydration: the same pane,
           without the refraction. -->
      <template #fallback>
        <div
          class="fallback"
          :class="overLight ? 'fallback-light' : 'm-glass'"
          :style="{ borderRadius: `${radius}px` }"
        >
          <div class="glass-child"><slot /></div>
        </div>
      </template>
    </ClientOnly>
  </div>
</template>

<style scoped>
/*
 * Height has to survive the trip down.
 *
 * The package nests a wrapper of its own between `.glass` and the slot, and
 * nothing in that chain lets a child shrink — so a sheet taller than the
 * screen was clipped by `.glass`'s `overflow: hidden` instead of scrolling
 * inside it. Every link gets `min-height: 0` and permission to flex.
 */
.glass-host {
  display: flex;
  flex: 1;
  width: 100%;
  min-height: 0;
}

.glass-child {
  display: flex;
  flex-direction: column;
  flex: 1;
  width: 100%;
  min-width: 0;
  min-height: 0;
}

.fallback {
  display: flex;
  width: 100%;
  min-height: 0;
  overflow: hidden;
}

.fallback-light {
  background: var(--glass-tint, rgb(255 255 255 / 0.78));
  backdrop-filter: blur(20px) saturate(1.4);
  border: 1px solid rgb(255 255 255 / 0.9);
  box-shadow:
    inset 0 1px 0 rgb(255 255 255 / 0.9),
    0 6px 22px rgb(29 44 35 / 0.1);
}

.glass-host :deep(.demo-glass) {
  display: flex;
  flex: 1;
  width: 100%;
  min-height: 0;
}

.glass-host :deep(.glass),
.glass-host :deep(.glass > div) {
  flex: 1 1 auto !important;
  min-height: 0 !important;
}

.glass-host :deep(.glass > div) {
  display: flex !important;
  flex-direction: column;
}

/* The backdrop element is a plain rectangle, so on a pill it frosted the
   corners the pill does not have. It takes the pane's radius. */
.glass-host :deep(.glass__warp) {
  border-radius: inherit;
}

.glass-host :deep(.glass) {
  width: 100%;
  display: flex !important;
  align-items: stretch !important;
  flex-direction: column;
  background: var(--glass-tint, transparent);
  /* A lit top bevel and a dark lower edge: without them the refraction reads
     as a smudge rather than as a pane with thickness. */
  box-shadow:
    inset 0 1px 0 rgb(255 255 255 / 0.16),
    inset 0 0 0 1px rgb(255 255 255 / 0.08),
    inset 0 -1px 0 rgb(0 0 0 / 0.3),
    0 -10px 44px rgb(0 0 0 / 0.45) !important;
}

/* On white, the highlights invert: the edge is a shadow, not a shine. */
.glass-host.over-light :deep(.glass) {
  box-shadow:
    inset 0 1px 0 rgb(255 255 255 / 0.95),
    inset 0 0 0 1px rgb(29 44 35 / 0.07),
    0 6px 22px rgb(29 44 35 / 0.1) !important;
}
</style>
