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
const props = withDefaults(
  defineProps<{
    radius?: number;
    /** How hard the backdrop bends. Low: this sits under readable text. */
    displacement?: number;
    blur?: number;
    saturation?: number;
    /** Chromatic fringing at the rim. 0 is a clean, colourless edge. */
    aberration?: number;
    /**
     * How far the pane stretches toward the pointer as it comes near, 0 to 1.
     * The package only offers this on its `LiquidGlass` wrapper, which
     * positions itself with `translate(-50%, -50%)` and so cannot be a sticky
     * full-width header — so the effect is reproduced here, with the
     * package's own numbers, on top of the container we can lay out.
     * 0 disables it, as does prefers-reduced-motion.
     */
    elasticity?: number;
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
    aberration: 1,
    elasticity: 0,
    overLight: false,
    tint: "",
  },
);

const host = ref<HTMLElement>();
/** Seeded large enough that the first paint is never a 270×69 patch. */
const size = ref({ width: 360, height: 640 });
let observer: ResizeObserver | undefined;

/**
 * The elastic stretch, lifted from the package's `LiquidGlass`.
 *
 * Same constants it uses: nothing happens until the pointer is within 200px of
 * the pane's edge, the pull ramps in over that distance, and the pane stretches
 * along the axis the pointer is on while narrowing slightly on the other — glass
 * being drawn toward a finger rather than a box growing.
 */
const stretch = ref("");

function applyStretch(event: MouseEvent) {
  const rect = host.value?.getBoundingClientRect();
  if (!rect) return;

  const centerX = rect.left + rect.width / 2;
  const centerY = rect.top + rect.height / 2;
  const deltaX = event.clientX - centerX;
  const deltaY = event.clientY - centerY;

  const edgeX = Math.max(0, Math.abs(deltaX) - rect.width / 2);
  const edgeY = Math.max(0, Math.abs(deltaY) - rect.height / 2);
  const edgeDistance = Math.hypot(edgeX, edgeY);
  const ACTIVATION_ZONE = 200;
  if (edgeDistance > ACTIVATION_ZONE) {
    stretch.value = "";
    return;
  }

  const fade = 1 - edgeDistance / ACTIVATION_ZONE;
  const centerDistance = Math.hypot(deltaX, deltaY);
  if (centerDistance === 0) {
    stretch.value = "";
    return;
  }

  const normalX = Math.abs(deltaX / centerDistance);
  const normalY = Math.abs(deltaY / centerDistance);
  const intensity = Math.min(centerDistance / 300, 1) * props.elasticity * fade;
  const scaleX = 1 + normalX * intensity * 0.3 - normalY * intensity * 0.15;
  const scaleY = 1 + normalY * intensity * 0.3 - normalX * intensity * 0.15;
  const shiftX = deltaX * props.elasticity * 0.1 * fade;
  const shiftY = deltaY * props.elasticity * 0.1 * fade;

  stretch.value = `translate(${shiftX.toFixed(2)}px, ${shiftY.toFixed(2)}px) scaleX(${Math.max(0.8, scaleX).toFixed(4)}) scaleY(${Math.max(0.8, scaleY).toFixed(4)})`;
}

// One rAF per frame at most: mousemove fires far faster than the page paints.
let frame = 0;
function onPointerMove(event: MouseEvent) {
  if (frame) return;
  frame = requestAnimationFrame(() => {
    frame = 0;
    applyStretch(event);
  });
}

onMounted(() => {
  if (!host.value) return;

  if (props.elasticity > 0 && !window.matchMedia("(prefers-reduced-motion: reduce)").matches) {
    // On window, not on the pane: the pull has to begin before the pointer
    // arrives, which is the whole point of it.
    window.addEventListener("mousemove", onPointerMove, { passive: true });
  }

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

onBeforeUnmount(() => {
  observer?.disconnect();
  window.removeEventListener("mousemove", onPointerMove);
  if (frame) cancelAnimationFrame(frame);
});
</script>

<template>
  <div
    ref="host"
    class="glass-host"
    :class="{ 'over-light': overLight }"
    :style="{
      ...(tint ? { '--glass-tint': tint } : {}),
      '--glass-fallback-blur': `${(blur * 24).toFixed(2)}px`,
      '--glass-stretch': stretch || 'none',
    }"
  >
    <ClientOnly>
      <GlassContainer
        :corner-radius="radius"
        :displacement-scale="displacement"
        :blur-amount="blur"
        :saturation="saturation"
        :aberration-intensity="aberration"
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

/*
 * The stretch lands on the pane, not on the host.
 *
 * The host carries whatever positioning its owner gave it — the demo's tab bar
 * centres itself with `translateX(-50%)` — and an inline transform here would
 * replace that and throw the element across the screen. Matches the package's
 * own easing.
 */
.glass-host :deep(.demo-glass),
.glass-host > .fallback {
  transform: var(--glass-stretch, none);
  transition: transform 200ms ease-out;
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
  background: var(--glass-tint, rgb(255 255 255 / 0.45));
  /* Light blur on purpose: this is the pre-hydration and Firefox paint, and a
     heavy frost here is exactly the look the refraction replaces. */
  backdrop-filter: blur(var(--glass-fallback-blur, 7px)) saturate(1.7);
  border: 1px solid rgb(255 255 255 / 0.55);
  box-shadow:
    inset 0 1px 0 rgb(255 255 255 / 0.8),
    inset 0 -1px 1px rgb(255 255 255 / 0.4),
    0 8px 26px rgb(29 44 35 / 0.13);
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

/*
 * Over light, the pane is read from its edges rather than its fill.
 *
 * With the tint down at ~0.2-0.5 alpha there is almost no milk left to see, so
 * what says "glass" is the rim: a lit top bevel, a second lit line along the
 * bottom inside edge where light bounces back up through the body, a hairline
 * of the page's own green in the border, and a close contact shadow so the
 * pill sits above the page instead of being printed on it.
 */
.glass-host.over-light :deep(.glass) {
  box-shadow:
    inset 0 1.5px 0 rgb(255 255 255 / 0.9),
    inset 0 -1.5px 1px rgb(255 255 255 / 0.55),
    inset 0 0 0 1px rgb(255 255 255 / 0.35),
    inset 0 0 22px rgb(255 255 255 / 0.18),
    0 1px 1px rgb(29 44 35 / 0.06),
    0 10px 30px rgb(29 44 35 / 0.14) !important;
}
</style>
