<script setup lang="ts">
import { vGlass } from "~/utils/demoGlass";

/**
 * The app's tab bar, as iOS 26 draws it: one Liquid Glass capsule holding
 * Explore, Garden, Feed and Profile, the selected tab on a soft pill of its
 * own, and the round "New post" button beside it (here: plant a seed).
 *
 * Geometry from the app on an iPhone 17 Pro: the bar 62 pt tall, 22 pt off
 * the bottom edge; the compose button a 62 pt circle; 24 pt glyphs over 10 pt
 * labels; the selected tab in the accent.
 *
 * Feed and Profile are not part of the demo: they say so instead of opening.
 */
type Tab = "map" | "garden";
const tab = defineModel<Tab>({ required: true });

const emit = defineEmits<{ plant: []; unavailable: [name: string] }>();

defineProps<{ gardenCount: number; canPlant: boolean }>();

const TABS = [
  { id: "map", label: "Explore" },
  { id: "garden", label: "Garden" },
  { id: "feed", label: "Feed" },
  { id: "profile", label: "Profile" },
] as const;

function choose(id: (typeof TABS)[number]["id"], label: string) {
  if (id === "map" || id === "garden") tab.value = id;
  else emit("unavailable", label);
}
</script>

<template>
  <nav class="tabs" aria-label="App tabs">
    <div v-glass="{ radius: 'capsule' }" class="bar m-lglass">
      <button
        v-for="item in TABS"
        :key="item.id"
        class="tab"
        :class="{ active: tab === item.id }"
        :aria-current="tab === item.id ? 'page' : undefined"
        @click="choose(item.id, item.label)"
      >
        <span class="glyph" aria-hidden="true">
          <svg v-if="item.id === 'map'" viewBox="0 0 24 24" width="26" height="26">
            <path fill="currentColor" d="M2.5 5.6c0-.5.3-.9.8-1.1l4.7-1.8v16.6l-4.3 1.6c-.6.2-1.2-.2-1.2-.9ZM9.4 2.7l5.2 2v16.6l-5.2-2ZM16 4.7l4.3-1.6c.6-.2 1.2.2 1.2.9v14.4c0 .5-.3.9-.8 1.1L16 21.3Z" />
          </svg>
          <svg v-else-if="item.id === 'garden'" viewBox="0 0 24 24" width="26" height="26">
            <path fill="currentColor" d="M21 3c-9.6.1-15.4 3.6-16.7 10.2-.4 2-.1 3.7.6 5.1L2.6 20.6l1.1 1.1 2.3-2.3c1.4.8 3.1 1 5 .7C17.6 18.9 21 12.8 21 3ZM7.4 17.8c1.9-4.4 5-8 9.3-10.4-3.6 3-6.4 6.5-8.1 11.2Z" />
          </svg>
          <svg v-else-if="item.id === 'feed'" viewBox="0 0 24 24" width="26" height="26">
            <path fill="currentColor" d="M3.6 3h11.3c1 0 1.8.8 1.8 1.8v7.3c0 1-.8 1.8-1.8 1.8H8.2L4.6 17v-3.1h-1c-1 0-1.8-.8-1.8-1.8V4.8C1.8 3.8 2.6 3 3.6 3Zm14.6 4.5h2.2c1 0 1.8.8 1.8 1.8v7.3c0 1-.8 1.8-1.8 1.8h-.9v3.1l-3.6-3.1h-6.3c-1 0-1.8-.8-1.8-1.8v-1.1h7c1.9 0 3.4-1.5 3.4-3.4Z" />
          </svg>
          <svg v-else viewBox="0 0 24 24" width="26" height="26">
            <path fill="currentColor" fill-rule="evenodd" d="M12 2a10 10 0 1 1 0 20 10 10 0 0 1 0-20Zm0 4.2a3.6 3.6 0 1 0 0 7.2 3.6 3.6 0 0 0 0-7.2Zm0 9c-2.6 0-4.9 1-6.3 2.6A8 8 0 0 0 12 20.8a8 8 0 0 0 6.3-3C16.9 16.2 14.6 15.2 12 15.2Z" />
          </svg>
          <span v-if="item.id === 'garden' && gardenCount" class="count">{{ gardenCount }}</span>
        </span>
        <span class="label">{{ item.label }}</span>
      </button>
    </div>

    <button v-glass="{ radius: 'circle' }" class="compose m-lglass m-press" :disabled="!canPlant" aria-label="Plant a seed here" @click="emit('plant')">
      <svg viewBox="0 0 24 24" width="22" height="22" aria-hidden="true">
        <path d="M12 3v18M3 12h18" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" />
      </svg>
    </button>
  </nav>
</template>

<style scoped>
/* Placed by DemoApp's dock. */
.tabs {
  width: 100%;
  display: flex;
  align-items: center;
  gap: 10px;
}

.bar {
  flex: 1;
  display: flex;
  align-items: stretch;
  height: 62px;
  padding: 4px;
  border-radius: 999px;
}

.tab {
  flex: 1;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 1px;
  min-width: 0;
  padding: 0;
  border: 0;
  border-radius: 999px;
  background: transparent;
  color: var(--m-ink);
  font-family: inherit;
  font-size: 10px;
  position: relative;
  font-weight: 600;
  letter-spacing: 0.01em;
  cursor: pointer;
  transition:
    color 160ms var(--m-enter),
    background-color 150ms ease,
    transform 260ms cubic-bezier(0.34, 1.56, 0.64, 1);
}

.tab:hover:not(.active) {
  background: rgb(255 255 255 / 0.05);
}

.tab:active {
  transform: scale(0.96);
}

.tab.active {
  color: var(--m-accent);
  background: var(--m-tab-selected);
}

.tab:focus-visible,
.compose:focus-visible {
  outline: 2px solid #0a84ff;
  outline-offset: 1px;
}

.glyph {
  position: relative;
  display: grid;
  place-items: center;
  height: 27px;
}

.count {
  position: absolute;
  top: -3px;
  right: -11px;
  min-width: 16px;
  padding: 0 4px;
  border-radius: 999px;
  background: var(--m-accent);
  color: #fff;
  font-size: 10px;
  font-weight: 700;
  line-height: 16px;
  font-variant-numeric: tabular-nums;
}

.compose {
  flex: 0 0 62px;
  display: grid;
  place-items: center;
  height: 62px;
  padding: 0;
  border: 0;
  border-radius: 50%;
  color: var(--m-ink);
  cursor: pointer;
}

.compose:disabled {
  color: var(--m-ink-4);
  cursor: not-allowed;
}
</style>
