<script setup lang="ts">
import { Bell, Minus, Plus, RotateCcw, SlidersHorizontal, Trophy } from "@lucide/vue";

/**
 * The map's top bar (`ExploreMapView.topBar`): your avatar on the left; on the
 * right a row of 40 pt Liquid Glass circles (activity, auto-plant, map tools,
 * quests) and the 44 pt Locate button, with the seed compass hanging under
 * Locate.
 *
 * In the demo, activity and quests only say they live in the app; auto-plant
 * toggles its tint; the tools menu holds zoom and reset, which the app does
 * not need (it has pinch) but a desktop visitor does.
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

const autoPlant = ref(false);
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
  <div class="top-bar">
    <button class="avatar m-lglass" aria-label="Your profile" @click="emit('unavailable', 'Profile')">
      <span class="avatar-face">
        <svg viewBox="0 0 24 24" width="17" height="17" aria-hidden="true">
          <path fill="currentColor" d="M9 18.5a3 3 0 1 1-1.6-2.7V5.6c0-.5.3-.9.8-1l8.3-2.1c.6-.2 1.2.3 1.2.9v2.7c0 .5-.3.9-.8 1L10.5 8.6v9.9Z" />
        </svg>
      </span>
    </button>

    <div class="row">
      <button class="round m-lglass" aria-label="Activity" @click="emit('unavailable', 'Activity')">
        <Bell :size="22" :stroke-width="1.8" />
      </button>

      <button
        class="round m-lglass"
        :class="{ tinted: autoPlant }"
        aria-label="Auto-plant"
        :aria-pressed="autoPlant ? 'true' : 'false'"
        @click="autoPlant = !autoPlant"
      >
        <svg viewBox="0 0 24 24" width="23" height="23" fill="none" aria-hidden="true">
          <path d="M19.5 12a7.5 7.5 0 1 1-2.2-5.3" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" />
          <path d="M18.6 3.4v3.8h-3.8" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" />
          <path d="M9 15.6c0-3.6 2.4-6 6-6 0 3.6-2.4 6-6 6Zm0 0 3.4-3.4" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" />
        </svg>
      </button>

      <div ref="tools" class="tools">
        <button
          class="round m-lglass"
          aria-label="Map tools"
          aria-haspopup="menu"
          :aria-expanded="toolsOpen ? 'true' : 'false'"
          @click="toolsOpen = !toolsOpen"
        >
          <SlidersHorizontal :size="22" :stroke-width="1.8" />
        </button>
        <Transition name="menu">
          <div v-if="toolsOpen" class="menu m-lglass" role="menu">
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

      <button class="round m-lglass" aria-label="Quests" @click="emit('unavailable', 'Quests')">
        <Trophy :size="22" :stroke-width="1.8" />
      </button>

      <div class="locate-column">
        <button
          class="locate m-lglass"
          :class="{ tinted: following }"
          aria-label="Follow my location"
          :aria-pressed="following ? 'true' : 'false'"
          @click="emit('locate')"
        >
          <svg viewBox="0 0 24 24" width="22" height="22" aria-hidden="true">
            <path
              :fill="following ? 'currentColor' : 'none'"
              stroke="currentColor"
              stroke-width="1.8"
              stroke-linejoin="round"
              d="M20.6 3.4 3.8 10.6c-.6.3-.5 1.1.1 1.2l7.2 1.1 1.1 7.2c.1.6.9.7 1.2.1Z"
            />
          </svg>
        </button>
        <DemoCompass @frame="emit('frame')" @collect="emit('collect')" />
      </div>
    </div>
  </div>
</template>

<style scoped>
.top-bar {
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  padding: 0 16px;
  pointer-events: none;
}

.top-bar button,
.top-bar .menu {
  pointer-events: auto;
}

.row {
  display: flex;
  align-items: flex-start;
  gap: 8px;
}

/* The 40 pt circles centre on the 44 pt Locate (`alignmentGuide(.topBarRow)`). */
.round,
.avatar {
  display: grid;
  place-items: center;
  width: 40px;
  height: 40px;
  margin-top: 2px;
  padding: 0;
  border-radius: 50%;
  color: var(--m-accent);
  cursor: pointer;
  transition:
    transform 160ms var(--m-enter),
    background-color 200ms var(--m-enter);
}

.round:active,
.avatar:active,
.locate:active {
  transform: scale(0.94);
}

.avatar-face {
  display: grid;
  place-items: center;
  width: 32px;
  height: 32px;
  border-radius: 50%;
  background: #8e8e93;
  color: #fff;
}

.locate-column {
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.locate {
  display: grid;
  place-items: center;
  width: 44px;
  height: 44px;
  padding: 0;
  border-radius: 50%;
  color: var(--m-ink);
  cursor: pointer;
  transition: transform 160ms var(--m-enter);
}

/* `.glassEffect(.regular.tint(accent.opacity(0.5)))`. */
.tinted {
  background: color-mix(in srgb, var(--m-accent) 50%, var(--m-lglass-fill));
}

.round:focus-visible,
.avatar:focus-visible,
.locate:focus-visible,
.menu button:focus-visible {
  outline: 2px solid #0a84ff;
  outline-offset: 2px;
}

.tools {
  position: relative;
}

.menu {
  position: absolute;
  top: 50px;
  right: -60px;
  z-index: 2;
  display: flex;
  flex-direction: column;
  min-width: 190px;
  padding: 6px;
  border-radius: 22px;
  background: color-mix(in srgb, var(--m-surface) 80%, transparent);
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
</style>
