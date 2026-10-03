<script setup lang="ts">
import { MapPin, Sprout } from "@lucide/vue";
import { useDemoStore } from "~/stores/demo";
import { relativeShort, type DemoSeed } from "~/stores/demo";

/**
 * The garden: what you collected, and what you left behind.
 *
 * Two segments rather than two screens, mirroring the app's "Picked up /
 * Placed by you" toggle. Empty states name the next action instead of
 * apologising — an empty garden on a demo is the most likely first state.
 */
const emit = defineEmits<{ select: [seed: DemoSeed]; explore: [] }>();

const demo = useDemoStore();
const segment = ref<"collected" | "planted">("collected");

const shown = computed(() =>
  segment.value === "collected" ? demo.garden : demo.myPlantedSeeds,
);
</script>

<template>
  <div class="garden">
    <header class="head">
      <h2 class="title">Your garden</h2>
      <p class="sub">
        {{ demo.garden.length }} collected · {{ demo.myPlantedSeeds.length }} planted
      </p>
    </header>

    <div class="segments" role="tablist">
      <button
        v-for="option in (['collected', 'planted'] as const)"
        :key="option"
        class="segment"
        role="tab"
        :aria-selected="segment === option"
        :class="{ active: segment === option }"
        @click="segment = option"
      >
        {{ option === "collected" ? "Picked up" : "Placed by you" }}
      </button>
    </div>

    <ul v-if="shown.length" class="list">
      <li v-for="seed in shown" :key="seed.id">
        <button class="row" @click="emit('select', seed)">
          <img
            :src="`/images/${demo.track(seed.trackId).art}.webp`"
            :alt="demo.track(seed.trackId).album"
            class="art"
            width="200"
            height="200"
          />
          <span class="text">
            <span class="song">{{ demo.track(seed.trackId).title }}</span>
            <span class="artist">{{ demo.track(seed.trackId).artist }}</span>
            <span class="meta">
              <MapPin :size="10" />
              {{ seed.placeName }} ·
              {{
                segment === "collected"
                  ? relativeShort(seed.collectedAt ?? seed.createdAt)
                  : relativeShort(seed.createdAt)
              }}
            </span>
          </span>
        </button>
      </li>
    </ul>

    <div v-else class="empty">
      <Sprout :size="26" />
      <p class="empty-title">
        {{ segment === "collected" ? "Nothing collected yet" : "You haven't planted one yet" }}
      </p>
      <p class="empty-body">
        {{
          segment === "collected"
            ? "Walk to a seed on the map and take it. It stays here even after it expires out there."
            : "Leave a song somewhere. Whoever walks past can take it for the next seven days."
        }}
      </p>
      <button class="empty-action" @click="emit('explore')">Back to the map</button>
    </div>
  </div>
</template>

<style scoped>
.garden {
  height: 100%;
  overflow-y: auto;
  padding: 66px 20px 108px;
  background: var(--m-paper);
}

@media (max-width: 760px) {
  .garden {
    padding-top: 20px;
  }
}

.head {
  margin-bottom: 16px;
}

.title {
  margin: 0;
  font-size: 28px;
  font-weight: 700;
  letter-spacing: -0.8px;
}

.sub {
  margin: 5px 0 0;
  font-size: 12.5px;
  color: var(--m-ink-2);
  font-variant-numeric: tabular-nums;
}

.segments {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 4px;
  padding: 4px;
  border: 1px solid var(--m-border);
  border-radius: 999px;
  background: var(--m-surface);
}

.segment {
  min-height: 34px;
  border: 0;
  border-radius: 999px;
  background: transparent;
  color: var(--m-ink-2);
  font-size: 12.5px;
  font-weight: 600;
  font-family: inherit;
  cursor: pointer;
  transition: background 140ms var(--m-enter);
}

.segment.active {
  background: var(--m-surface-raised);
  color: var(--m-ink);
}

.list {
  list-style: none;
  margin: 16px 0 0;
  padding: 0;
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.row {
  display: flex;
  align-items: center;
  gap: 12px;
  width: 100%;
  padding: 10px;
  border: 1px solid var(--m-border);
  border-radius: var(--m-radius-card);
  background: var(--m-surface);
  color: var(--m-ink);
  text-align: left;
  cursor: pointer;
  transition: background 140ms var(--m-enter);
  animation: rise 280ms var(--m-enter) both;
}

.row:hover {
  background: var(--m-surface-raised);
}

@keyframes rise {
  from {
    opacity: 0;
    transform: translateY(8px);
  }
}

.art {
  width: 52px;
  height: 52px;
  flex-shrink: 0;
  border-radius: 11px;
  object-fit: cover;
}

.text {
  display: flex;
  flex-direction: column;
  gap: 2px;
  min-width: 0;
}

.song {
  font-size: 14px;
  font-weight: 600;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}

.artist {
  font-size: 12px;
  color: var(--m-ink-2);
}

.meta {
  display: flex;
  align-items: center;
  gap: 4px;
  margin-top: 2px;
  font-size: 10.5px;
  color: var(--m-ink-2);
}

.empty {
  display: flex;
  flex-direction: column;
  align-items: center;
  text-align: center;
  margin-top: 54px;
  color: var(--m-ink-2);
}

.empty-title {
  margin: 14px 0 0;
  color: var(--m-ink);
  font-size: 16px;
  font-weight: 600;
}

.empty-body {
  max-width: 250px;
  margin: 7px 0 0;
  font-size: 12.5px;
  line-height: 1.6;
}

.empty-action {
  margin-top: 18px;
  padding: 10px 18px;
  border: 1px solid var(--m-border);
  border-radius: 999px;
  background: var(--m-surface);
  color: var(--m-ink);
  font-size: 12.5px;
  font-weight: 600;
  font-family: inherit;
  cursor: pointer;
}
</style>
