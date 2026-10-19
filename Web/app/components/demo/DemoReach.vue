<script setup lang="ts">
import { vGlass } from "~/utils/demoGlass";

/**
 * "Someone left a song here" (web Figma 688:1264; "A song is here" on a
 * phone, 688:1655): the card that rises when you are inside a seed's collect
 * radius.
 *
 * The map marker alone was too easy to walk past: on a big screen the seed
 * under your puck is a 40 px dot among a dozen. This names the moment and
 * puts the one action of the loop, Collect, under the pointer. The distance
 * is the store's live figure, so it counts down as you walk in.
 */
defineProps<{ metres: number }>();
const emit = defineEmits<{ collect: []; open: [] }>();
</script>

<template>
  <div v-glass="{ radius: 24 }" class="reach m-lglass" role="region" aria-label="A song is here">
    <button class="body" @click="emit('open')">
      <svg class="face" viewBox="0 0 40 40" width="40" height="40" aria-hidden="true">
        <rect width="40" height="40" rx="11" fill="var(--m-soil)" />
        <circle cx="9.1" cy="27.1" r="1.1" fill="var(--m-soil-hi)" />
        <circle cx="29.8" cy="9.8" r="0.8" fill="var(--m-soil-hi)" />
        <circle cx="31.7" cy="29.2" r="1.2" fill="var(--m-soil-hi)" />
        <circle cx="11.7" cy="11.7" r="0.7" fill="var(--m-soil-hi)" />
        <path
          d="M14.5 15C14.5 11.6 17 9.2 20.2 9.2C23.4 9.2 25.8 11.5 25.8 14.5C25.8 17.2 24 18.5 22.3 19.7C20.9 20.7 20.2 21.8 20.2 23.5V24.6"
          stroke="var(--m-mystery-glyph)"
          stroke-width="3.4"
          stroke-linecap="round"
          stroke-linejoin="round"
          fill="none"
        />
        <path
          d="M20.2 27.6C21.9 29.1 22.5 30.2 22.5 31.2C22.5 32.5 21.5 33.5 20.2 33.5C18.9 33.5 17.9 32.5 17.9 31.2C17.9 30.2 18.5 29.1 20.2 27.6Z"
          fill="var(--m-mystery-glyph)"
        />
      </svg>
      <span class="text">
        <span class="title"><span class="wide">Someone left a song here</span><span class="narrow">A song is here</span></span>
        <span class="meta">
          <svg viewBox="0 0 24 24" width="13" height="13" aria-hidden="true">
            <circle cx="13" cy="3.6" r="2.1" fill="currentColor" />
            <path
              d="m10.2 8.2-3 2.1-1.4 4M12.2 8l-1.5 6.3 3.4 3.2.9 5M10.7 14.3l-2.4 3.9-3 3.6M12.2 8l2.6 3.3 3.4 1"
              stroke="currentColor"
              stroke-width="2.1"
              stroke-linecap="round"
              stroke-linejoin="round"
              fill="none"
            />
          </svg>
          {{ metres }} m away<span class="wide"> · tap to hear it</span>
        </span>
      </span>
    </button>
    <button class="m-button m-button-primary collect" @click="emit('collect')">Collect</button>
  </div>
</template>

<style scoped>
.reach {
  display: flex;
  align-items: center;
  gap: 12px;
  width: 100%;
  padding: 10px 12px 10px 10px;
  border-radius: 24px;
  color: var(--m-ink);
}

.body {
  flex: 1;
  display: flex;
  align-items: center;
  gap: 12px;
  min-width: 0;
  padding: 0;
  border: 0;
  border-radius: 14px;
  background: none;
  color: inherit;
  font: inherit;
  text-align: left;
  cursor: pointer;
}

.body:focus-visible {
  outline: 2px solid #0a84ff;
  outline-offset: 3px;
}

.face {
  flex: none;
  width: 40px;
  height: 40px;
}

.text {
  display: flex;
  flex-direction: column;
  gap: 2px;
  min-width: 0;
}

.title {
  font-size: 15px;
  font-weight: 600;
  letter-spacing: -0.2px;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}

.meta {
  display: flex;
  align-items: center;
  gap: 5px;
  color: var(--m-ink-2);
  font-size: 13px;
  font-variant-numeric: tabular-nums;
  white-space: nowrap;
}

.narrow {
  display: none;
}

.collect {
  flex: none;
}

@media (max-width: 760px) {
  .reach {
    padding: 12px 14px 12px 12px;
  }
  .face {
    width: 48px;
    height: 48px;
  }
  .title {
    font-size: 17px;
  }
  .wide {
    display: none;
  }
  .narrow {
    display: inline;
  }
  .collect {
    height: 40px;
    padding: 0 20px;
    font-size: 15px;
  }
}
</style>
