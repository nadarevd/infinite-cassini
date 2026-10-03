<script setup lang="ts">
import { ChevronRight, Search } from "@lucide/vue";
import type { DemoTrack } from "~/data/demoWorld";

/**
 * Catalogue search.
 *
 * The app searches Apple's catalogue; the demo searches ten songs that ship
 * with it. Filtering is over title, artist and album so typing "drake" or
 * "blonde" both work — the failure to avoid is a search box that looks real
 * and then finds nothing.
 */
defineProps<{ results: DemoTrack[] }>();

const query = defineModel<string>({ required: true });

const emit = defineEmits<{ choose: [trackId: string] }>();
</script>

<template>
  <div>
    <div class="field">
      <Search :size="15" class="field-icon" />
      <input
        v-model="query"
        class="input"
        type="search"
        placeholder="Search songs, artists, albums"
        aria-label="Search the catalogue"
      />
    </div>

    <p v-if="!results.length" class="empty">
      Nothing matches “{{ query }}”. The demo ships with ten songs.
    </p>

    <ul v-else class="list">
      <li v-for="track in results" :key="track.id">
        <button class="row" @click="emit('choose', track.id)">
          <img :src="`/images/${track.art}.webp`" :alt="track.album" class="art" width="200" height="200" />
          <span class="text">
            <span class="title">{{ track.title }}</span>
            <span class="artist">{{ track.artist }}</span>
          </span>
          <ChevronRight :size="16" class="chevron" />
        </button>
      </li>
    </ul>
  </div>
</template>

<style scoped>
.field {
  position: relative;
  display: flex;
  align-items: center;
}

.field-icon {
  position: absolute;
  left: 13px;
  color: var(--m-ink-2);
  pointer-events: none;
}

.input {
  width: 100%;
  height: 44px;
  padding: 0 14px 0 36px;
  border: 1px solid rgb(246 248 245 / 0.08);
  border-radius: 15px;
  background: rgb(4 8 5 / 0.25);
  color: var(--m-ink);
  font-size: 14px;
  font-family: inherit;
}

.input::placeholder {
  color: var(--m-ink-2);
}

.input:focus {
  outline: none;
  border-color: rgb(63 217 104 / 0.5);
}

.input::-webkit-search-cancel-button {
  filter: invert(0.7);
}

.empty {
  margin: 18px 2px;
  font-size: 13px;
  color: var(--m-ink-2);
}

.list {
  list-style: none;
  margin: 14px 0 0;
  padding: 0;
  display: flex;
  flex-direction: column;
  gap: 7px;
}

.row {
  display: flex;
  align-items: center;
  gap: 12px;
  width: 100%;
  padding: 9px 11px 9px 9px;
  border: 1px solid rgb(246 248 245 / 0.07);
  border-radius: 15px;
  background: rgb(246 248 245 / 0.07);
  color: var(--m-ink);
  text-align: left;
  cursor: pointer;
  transition: background 140ms var(--m-enter);
}

.row:hover {
  background: rgb(246 248 245 / 0.13);
}

.row:active {
  transform: scale(0.99);
}

/*
 * Half this catalogue is near-black artwork — Love Maze, Night Job, Peace of
 * Mind — and on a dark sheet those covers disappeared into the row. The tile
 * gets its own lit edge and a light base so an all-black cover still reads as
 * a piece of artwork sitting there.
 */
.art {
  width: 44px;
  height: 44px;
  flex-shrink: 0;
  border-radius: 9px;
  object-fit: cover;
  background: rgb(246 248 245 / 0.1);
  box-shadow:
    inset 0 0 0 1px rgb(255 255 255 / 0.14),
    0 2px 6px rgb(0 0 0 / 0.35);
}

.text {
  display: flex;
  flex-direction: column;
  gap: 2px;
  min-width: 0;
  flex: 1;
}

.title {
  font-size: 14px;
  font-weight: 600;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}

.artist {
  font-size: 12px;
  color: var(--m-ink-2);
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}

.chevron {
  color: var(--m-ink-2);
  flex-shrink: 0;
}
</style>
