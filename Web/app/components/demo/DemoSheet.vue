<script setup lang="ts">
import { X } from "@lucide/vue";

/**
 * The bottom sheet every modal in the demo is built on.
 *
 * One component owns the scrim, the grabber, the entrance curve and the glass,
 * so a sheet added later cannot invent its own. Presented inside the phone,
 * never the page — the parent is `position: relative`.
 *
 * `glass` opts into real refraction (`BaseLiquidGlass`); without it the sheet uses
 * the flat CSS treatment, which is enough for a sheet that covers whatever was
 * behind it anyway.
 */
withDefaults(
  defineProps<{
    open: boolean;
    maxHeight?: string;
    title?: string;
    glass?: boolean;
    /** Off when the sheet's own header carries a close control. */
    showClose?: boolean;
  }>(),
  { maxHeight: "86%", title: "", glass: false, showClose: true },
);

const emit = defineEmits<{ close: [] }>();
</script>

<template>
  <Transition name="scrim">
    <div v-if="open" class="scrim" @click="emit('close')" />
  </Transition>

  <Transition name="sheet">
    <section
      v-if="open"
      class="sheet"
      :class="glass ? 'is-glass' : 'm-glass-strong'"
      :style="{ maxHeight }"
      role="dialog"
      aria-modal="true"
      :aria-label="title || undefined"
      @keydown.esc="emit('close')"
    >
      <BaseLiquidGlass v-if="glass" :radius="28" class="surface">
        <div class="inner">
          <span class="grabber" aria-hidden="true" />
          <div class="sheet-body"><slot /></div>
        </div>
      </BaseLiquidGlass>

      <div v-else class="surface">
        <div class="inner">
          <span class="grabber" aria-hidden="true" />
          <div class="sheet-body"><slot /></div>
        </div>
      </div>

      <button v-if="showClose" class="close" aria-label="Close" @click="emit('close')">
        <X :size="15" :stroke-width="2.6" />
      </button>
    </section>
  </Transition>
</template>

<style scoped>
.scrim {
  position: absolute;
  inset: 0;
  z-index: 45;
  background: rgb(4 8 5 / 0.42);
}

.sheet {
  position: absolute;
  inset: auto 0 0;
  z-index: 46;
  display: flex;
  flex-direction: column;
  border-radius: 28px 28px 45px 45px;
  overflow: hidden;
}

/*
 * The glass draws its own edge, so the host must not clip it — but it spans
 * the full width of the screen. It used to sit inset by 5px so the pane's edge
 * was visible all the way round, which just read as a sheet that had not
 * finished opening.
 *
 * The package sets `border-radius` inline from its numeric prop, so the
 * bottom corners — which have to match the phone's screen — are set here.
 */
.sheet.is-glass {
  border-radius: 0;
  overflow: visible;
  padding: 0;
}

.sheet.is-glass :deep(.glass),
.sheet.is-glass :deep(.glass__warp) {
  border-radius: 28px 28px 45px 45px !important;
}

.surface,
.inner {
  display: flex;
  flex-direction: column;
  min-height: 0;
  max-height: 100%;
}

.inner {
  flex: 1;
}

.grabber {
  flex-shrink: 0;
  width: 38px;
  height: 5px;
  margin: 9px auto 2px;
  border-radius: 999px;
  background: rgb(246 248 245 / 0.3);
}

.sheet-body {
  flex: 1;
  min-height: 0;
  overflow-y: auto;
  overscroll-behavior: contain;
  padding: 6px 18px 34px;
}

.close {
  position: absolute;
  top: 14px;
  right: 18px;
  z-index: 2;
  display: grid;
  place-items: center;
  width: 27px;
  height: 27px;
  border: 0;
  border-radius: 50%;
  background: rgb(246 248 245 / 0.14);
  color: var(--m-ink);
  cursor: pointer;
}

.close:hover {
  background: rgb(246 248 245 / 0.22);
}

.sheet-enter-active {
  transition: transform 280ms var(--m-enter);
}

/* Exits are faster than entrances: the user has already decided. */
.sheet-leave-active {
  transition: transform 180ms var(--m-enter);
}

.sheet-enter-from,
.sheet-leave-to {
  transform: translateY(100%);
}

.scrim-enter-active,
.scrim-leave-active {
  transition: opacity 220ms var(--m-enter);
}

.scrim-enter-from,
.scrim-leave-to {
  opacity: 0;
}

/* Bare mode: no bezel to round off against. */
@media (max-width: 760px) {
  .sheet {
    border-radius: 28px 28px 0 0;
  }
  .sheet.is-glass :deep(.glass),
  .sheet.is-glass :deep(.glass__warp) {
    border-radius: 28px 28px 0 0 !important;
  }
  .sheet-body {
    padding-bottom: 22px;
  }
}
</style>
