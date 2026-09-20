<script setup lang="ts">
import { X } from "@lucide/vue";
import BaseLiquidGlass from "~/components/BaseLiquidGlass.vue";

/**
 * The bottom sheet every modal in the demo is built on.
 *
 * One component owns the scrim, the grabber, the detents, the drag gesture and
 * the glass, so a sheet added later cannot invent its own. Presented inside the
 * phone, never the page — the parent is `position: relative`.
 *
 * `glass` opts into real refraction (`BaseLiquidGlass`); without it the sheet
 * uses the flat CSS treatment, which is enough for a sheet that covers whatever
 * was behind it anyway.
 *
 * ## Detents
 *
 * The sheet is always laid out at its tallest detent and *pushed down* to sit
 * at a shorter one, rather than being given a shorter height. Two reasons:
 * a transform animates on the compositor where a height does not, and a
 * percentage `translateY` is a fraction of the sheet's own box, so the offsets
 * are pure arithmetic on the detent fractions and nothing has to be measured.
 *
 * `detents` are fractions of the phone screen, ascending. The last one is the
 * full view an upward flick snaps to; dragging down past the first dismisses.
 */
const props = withDefaults(
  defineProps<{
    open: boolean;
    title?: string;
    glass?: boolean;
    /** Off when the sheet's own header carries a close control. */
    showClose?: boolean;
    /** Ascending fractions of the phone's height. */
    detents?: number[];
  }>(),
  {
    title: "",
    glass: false,
    showClose: true,
    detents: () => [0.54, 0.92],
  },
);

const emit = defineEmits<{ close: [] }>();

/** Which detent the sheet rests at, and the live finger travel in px on top of
 *  it. Both reset on every open: a sheet that reopens at the height you left
 *  the last one at is disorienting when the last one was a different sheet. */
const detent = ref(0);
const drag = ref(0);
const dragging = ref(false);

watch(
  () => props.open,
  (isOpen) => {
    if (!isOpen) return;
    detent.value = 0;
    drag.value = 0;
    dragging.value = false;
  },
);

const tallest = computed(() => props.detents[props.detents.length - 1]!);

/** How far down the sheet sits at a given detent, as a percentage of its own
 *  (full-height) box. The tallest detent is 0, flush with the top. */
function offsetFor(index: number) {
  const height = props.detents[index] ?? tallest.value;
  return ((tallest.value - height) / tallest.value) * 100;
}

const transform = computed(
  () => `translateY(calc(${offsetFor(detent.value)}% + ${drag.value}px))`,
);

let startY = 0;
let startedAt = 0;

/** Past the top there is nowhere to go, so the sheet follows at a third pace:
 *  the standard rubber band, and the only honest way to say "this is the end". */
function resist(dy: number) {
  const atTop = detent.value === props.detents.length - 1;
  return dy < 0 && atTop ? dy / 3 : dy;
}

function onGrab(event: PointerEvent) {
  dragging.value = true;
  startY = event.clientY;
  startedAt = event.timeStamp;
  drag.value = 0;
  (event.currentTarget as HTMLElement).setPointerCapture(event.pointerId);
}

function onDrag(event: PointerEvent) {
  if (!dragging.value) return;
  drag.value = resist(event.clientY - startY);
}

/**
 * Where the sheet lands.
 *
 * A flick is read by speed and goes all the way, up to the full view or off
 * the bottom of the screen, while a slow drag steps one detent and needs to
 * have covered real distance to count at all. Separating the two is what stops
 * a sheet being dismissed by a hurried tap that moved four pixels.
 */
function onRelease(event: PointerEvent) {
  if (!dragging.value) return;
  dragging.value = false;

  const dy = drag.value;
  const seconds = Math.max(1, event.timeStamp - startedAt) / 1000;
  const velocity = dy / seconds; // px/s, positive downward
  drag.value = 0;

  const FLICK = 600;
  const STEP = 56;

  if (velocity > FLICK) {
    emit("close");
    return;
  }
  if (velocity < -FLICK) {
    detent.value = props.detents.length - 1;
    return;
  }

  if (dy > STEP) {
    if (detent.value === 0) {
      emit("close");
      return;
    }
    detent.value -= 1;
  } else if (dy < -STEP) {
    detent.value = Math.min(detent.value + 1, props.detents.length - 1);
  }
}

/** The grabber is a real control, so it answers the arrow keys too. */
function onGrabKey(event: KeyboardEvent) {
  if (event.key === "ArrowUp") {
    detent.value = Math.min(detent.value + 1, props.detents.length - 1);
  } else if (event.key === "ArrowDown") {
    if (detent.value === 0) emit("close");
    else detent.value -= 1;
  } else {
    return;
  }
  event.preventDefault();
}
</script>

<template>
  <Transition name="scrim">
    <div v-if="open" class="scrim" @click="emit('close')" />
  </Transition>

  <!--
    A shell around the sheet, purely so the enter/leave transition has a
    transform of its own. The sheet's own `transform` is an inline style that
    changes on every frame of a drag, and an inline style beats the transition
    class, so the two cannot live on the same element.
  -->
  <Transition name="sheet">
    <div v-if="open" class="sheet-shell">
      <section
        class="sheet"
        :class="[glass ? 'is-glass' : 'm-glass-strong', { 'is-dragging': dragging }]"
        :style="{ height: `${tallest * 100}%`, transform }"
        role="dialog"
        aria-modal="true"
        :aria-label="title || undefined"
        @keydown.esc="emit('close')"
      >
        <!--
          One surface, drawn by the glass package or by a plain div. Written as
          a dynamic component rather than a `v-if` pair so the grabber and the
          body exist once: duplicating them meant a fix to the drag handlers had
          two places to land, and one of them would eventually be missed.
        -->
        <component
          :is="glass ? BaseLiquidGlass : 'div'"
          class="surface"
          v-bind="glass ? { radius: 28 } : {}"
        >
          <div class="inner">
            <span
              class="grab"
              role="button"
              tabindex="0"
              aria-label="Resize sheet. Arrow up to expand, arrow down to collapse."
              @pointerdown="onGrab"
              @pointermove="onDrag"
              @pointerup="onRelease"
              @pointercancel="onRelease"
              @keydown="onGrabKey"
            ><span class="grabber" aria-hidden="true" /></span>
            <div class="sheet-body"><slot /></div>
          </div>
        </component>

        <button v-if="showClose" class="close" aria-label="Close" @click="emit('close')">
          <X :size="15" :stroke-width="2.6" />
        </button>
      </section>
    </div>
  </Transition>
</template>

<style scoped>
.scrim {
  position: absolute;
  inset: 0;
  z-index: 45;
  background: rgb(4 8 5 / 0.42);
}

.sheet-shell {
  position: absolute;
  inset: 0;
  z-index: 46;
  pointer-events: none;
}

.sheet {
  position: absolute;
  inset: auto 0 0;
  display: flex;
  flex-direction: column;
  border-radius: 28px 28px 45px 45px;
  overflow: hidden;
  pointer-events: auto;
  transition: transform 340ms var(--m-enter);
}

/* While a finger is on it the sheet is not animating toward anything. It is
   tracking, and a transition here would add a frame of lag to every move. */
.sheet.is-dragging {
  transition: none;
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

/*
 * The grab strip.
 *
 * Wider and taller than the bar it draws, because the bar is 5px and a 5px
 * drag target is a decoration rather than a control. `touch-action: none` is
 * what stops the browser claiming the vertical gesture for a scroll before the
 * pointer handlers ever see it.
 */
.grab {
  display: block;
  flex-shrink: 0;
  padding: 10px 0 8px;
  touch-action: none;
  cursor: grab;
}

.grab:active {
  cursor: grabbing;
}

.grab:focus-visible {
  outline: 2px solid var(--m-accent);
  outline-offset: -4px;
  border-radius: 12px;
}

.grabber {
  display: block;
  width: 38px;
  height: 5px;
  margin: 0 auto;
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

@media (prefers-reduced-motion: reduce) {
  .sheet {
    transition: none;
  }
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
