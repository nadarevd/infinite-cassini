<script setup lang="ts">
/**
 * The iPhone the demo lives inside — on a desktop.
 *
 * There the bezel is the honest frame for an iOS app shown in a browser: it
 * sets the aspect ratio the layout was designed for, and stops anyone
 * mistaking this for a web product.
 *
 * On a phone it is removed entirely. Drawing a phone inside a phone wastes the
 * screen and reads as a toy; below 760px the app simply fills the section, at
 * which point the visitor is holding the bezel.
 *
 * `framed` opts out of that. The app tour is the opposite case: it is a gallery
 * of screenshots rather than something you drive, and bare on a narrow screen
 * it reads as the website having turned into the app.
 */
withDefaults(defineProps<{ framed?: boolean }>(), { framed: false })
</script>

<template>
  <div class="phone-frame" :class="{ framed }">
    <div class="phone-body">
      <div class="phone-screen">
        <slot />
      </div>
      <div class="phone-island" aria-hidden="true" />
      <div class="phone-indicator" aria-hidden="true" />
    </div>
  </div>
</template>

<style scoped>
.phone-frame {
  --screen-width: 390px;
  --screen-height: 844px;
  width: min(var(--screen-width), 100%);
}

.phone-body {
  position: relative;
  /* The island and the home indicator are raised above the screen, and without
     a context of their own those z-indexes compete with the page's — which is
     how the island ended up drawn over the site header. */
  isolation: isolate;
  aspect-ratio: 390 / 844;
  padding: 11px;
  border-radius: 56px;
  /* Titanium: a lit left edge, a shadowed right one. */
  background: linear-gradient(150deg, #55585a 0%, #23262a 28%, #17191c 60%, #3a3e42 100%);
  box-shadow:
    0 0 0 1px rgb(255 255 255 / 0.1),
    0 2px 2px rgb(0 0 0 / 0.5) inset,
    0 42px 80px rgb(20 28 22 / 0.34),
    0 12px 26px rgb(20 28 22 / 0.22);
}

.phone-screen {
  position: relative;
  width: 100%;
  height: 100%;
  overflow: hidden;
  border-radius: 45px;
  background: var(--m-paper);
  /* The screen is its own stacking and containment context: sheets and the
     tab bar position against the phone, never against the page. */
  isolation: isolate;
  contain: paint;
}

.phone-island {
  position: absolute;
  top: 22px;
  left: 50%;
  width: 108px;
  height: 31px;
  transform: translateX(-50%);
  border-radius: 999px;
  background: #05070a;
  z-index: 40;
  pointer-events: none;
}

.phone-indicator {
  position: absolute;
  bottom: 19px;
  left: 50%;
  width: 132px;
  height: 5px;
  transform: translateX(-50%);
  border-radius: 999px;
  background: rgb(246 248 245 / 0.6);
  z-index: 40;
  pointer-events: none;
}

/* Bare mode: the device is the device. Skipped when `framed`. */
@media (max-width: 760px) {
  .phone-frame:not(.framed) {
    width: 100%;
  }

  .phone-frame:not(.framed) .phone-body {
    /* Tall enough to be a real screen, short enough to leave the page
       obviously scrollable underneath. `svh` so a mobile browser's collapsing
       toolbar cannot crop the tab bar. The header floats over this rather than
       sitting above it, so the map can take the height the header used to. */
    aspect-ratio: auto;
    height: min(88svh, 820px);
    padding: 0;
    border-radius: 0;
    background: none;
    box-shadow: none;
  }

  .phone-frame:not(.framed) .phone-screen {
    border-radius: 0;
  }

  .phone-frame:not(.framed) .phone-island,
  .phone-frame:not(.framed) .phone-indicator {
    display: none;
  }
}
</style>
