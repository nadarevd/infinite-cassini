<script setup lang="ts">
import { Minus, Plus, RotateCcw, SlidersHorizontal, Trophy } from "@lucide/vue";
import { vGlass } from "~/utils/demoGlass";

/**
 * The map's controls (web Figma 688:1264 / 688:1655): the seed compass, map
 * tools, quests and Locate, as round clear-glass buttons.
 *
 * On a desktop they sit in one row at the top right. On a phone the compass
 * leads its own row on the left, under the Home pill, and the rest stay
 * right, which is where the thumb is not.
 *
 * Quests only says it lives in the app. The tools menu holds zoom and reset,
 * which the app does not need (it has pinch) but a desktop visitor does.
 */
defineProps<{ following: boolean; canZoomIn: boolean; canZoomOut: boolean }>();
const emit = defineEmits<{
  locate: [];
  zoom: [delta: number];
  reset: [];
  frame: [];
  collect: [];
  unavailable: [name: string];
}>();

const toolsOpen = ref(false);
const tools = ref<HTMLElement>();

function closeOnOutside(event: PointerEvent) {
  if (toolsOpen.value && !tools.value?.contains(event.target as Node)) toolsOpen.value = false;
}
onMounted(() => document.addEventListener("pointerdown", closeOnOutside));
onBeforeUnmount(() => document.removeEventListener("pointerdown", closeOnOutside));

function pick(action: () => void) {
  action();
  toolsOpen.value = false;
}
</script>

<template>
  <div class="controls">
    <DemoCompass class="compass-slot" @frame="emit('frame')" @collect="emit('collect')" />

    <div ref="tools" class="tools">
      <button
        v-glass="{ radius: 'circle' }"
        class="round m-lglass m-press"
        aria-label="Map tools"
        aria-haspopup="menu"
        :aria-expanded="toolsOpen ? 'true' : 'false'"
        @click="toolsOpen = !toolsOpen"
        @keydown.esc="toolsOpen = false"
      >
        <SlidersHorizontal :size="20" :stroke-width="2" />
      </button>
      <Transition name="menu">
        <!-- Solid rather than glass: it opens over the other glass controls,
             and glass on glass is the one combination the rules forbid. -->
        <div v-if="toolsOpen" class="menu" role="menu" @keydown.esc="toolsOpen = false">
          <button role="menuitem" :disabled="!canZoomIn" @click="pick(() => emit('zoom', 1))">
            <Plus :size="16" /> Zoom in
          </button>
          <button role="menuitem" :disabled="!canZoomOut" @click="pick(() => emit('zoom', -1))">
            <Minus :size="16" /> Zoom out
          </button>
          <button role="menuitem" @click="pick(() => emit('reset'))"><RotateCcw :size="15" /> Reset the demo</button>
        </div>
      </Transition>
    </div>

    <button
      v-glass="{ radius: 'circle' }"
      class="round m-lglass m-press"
      aria-label="Quests"
      @click="emit('unavailable', 'Quests')"
    >
      <Trophy :size="20" :stroke-width="2" />
    </button>

    <button
      v-glass="following ? { radius: 'circle', tint: 'rgb(63 217 104 / 0.42)' } : { radius: 'circle', tint: null }"
      class="round m-lglass m-press"
      :class="{ tinted: following }"
      aria-label="Follow my location"
      :aria-pressed="following ? 'true' : 'false'"
      @click="emit('locate')"
    >
      <svg viewBox="0 0 24 24" width="20" height="20" aria-hidden="true">
        <path
          :fill="following ? 'currentColor' : 'none'"
          stroke="currentColor"
          stroke-width="1.9"
          stroke-linejoin="round"
          d="M20.6 3.4 3.8 10.6c-.6.3-.5 1.1.1 1.2l7.2 1.1 1.1 7.2c.1.6.9.7 1.2.1Z"
        />
      </svg>
    </button>
  </div>
</template>

<style scoped>
.controls {
  display: flex;
  align-items: center;
  gap: 10px;
  pointer-events: none;
}

.controls > *,
.menu {
  pointer-events: auto;
}

.round {
  display: grid;
  place-items: center;
  width: 48px;
  height: 48px;
  padding: 0;
  border: 0;
  border-radius: 50%;
  color: var(--m-ink);
  cursor: pointer;
}

/* Before the glass library arrives the CSS frost carries the tint. */
.tinted:not([data-liquid]) {
  background: color-mix(in srgb, var(--m-accent) 42%, var(--m-lglass-fill));
}

.round:focus-visible,
.menu button:focus-visible {
  outline: 2px solid #0a84ff;
  outline-offset: 2px;
}

.tools {
  position: relative;
}

.menu {
  position: absolute;
  top: 58px;
  right: 0;
  z-index: 2;
  display: flex;
  flex-direction: column;
  min-width: 200px;
  padding: 6px;
  border-radius: 20px;
  background: var(--m-surface);
  box-shadow:
    inset 0 1px 0 rgb(255 255 255 / 0.08),
    0 12px 28px rgb(0 0 0 / 0.45);
}

.menu button {
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 11px 12px;
  border: 0;
  border-radius: 14px;
  background: none;
  color: var(--m-ink);
  font: inherit;
  font-size: 15px;
  text-align: left;
  cursor: pointer;
}

.menu button:hover:not(:disabled) {
  background: var(--m-tab-selected);
}

.menu button:disabled {
  opacity: 0.35;
  cursor: default;
}

.menu-enter-active,
.menu-leave-active {
  transition:
    transform 220ms var(--m-enter),
    opacity 160ms ease;
  transform-origin: top right;
}

.menu-enter-from,
.menu-leave-to {
  transform: scale(0.9);
  opacity: 0;
}

/* Phone: the compass leads the row on the left, the rest pin right. */
@media (max-width: 760px) {
  .controls {
    gap: 8px;
  }
  .compass-slot {
    margin-right: auto;
  }
  .round {
    width: 44px;
    height: 44px;
  }
}
</style>
