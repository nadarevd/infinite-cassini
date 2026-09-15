<script setup lang="ts">
import { MapPin } from "@lucide/vue";

/**
 * "A garden that remembers."
 *
 * The loop: rows land one after another, hold, then clear and start again.
 * Every row runs the same undelayed clock and carries its own stop points
 * rather than using `animation-delay`, because a delayed cycle also *ends*
 * late, which would drop the first row while the last was still arriving.
 *
 * There is deliberately no running count beside the title. It would have to
 * agree with the rows on screen, and the two are separate animations whose
 * clocks are not guaranteed to line up — a garden reading "1" above three
 * songs is worse than no number at all.
 */
const rows = [
  { art: "pinkwhite", title: "Pink + White", place: "Riverdale Park" },
  { art: "seaofcloud", title: "Sea of Cloud", place: "Trinity Bellwoods" },
  { art: "lovemaze", title: "Love Maze", place: "Kensington Market" },
];
</script>

<template>
  <div class="stage">
    <div class="card">
      <p class="head">Your garden</p>

      <div v-for="row in rows" :key="row.art" class="row">
        <img :src="`/images/${row.art}.jpg`" alt="" width="34" height="34" loading="lazy" />
        <span class="text">
          <b>{{ row.title }}</b>
          <em><MapPin :size="8" /> {{ row.place }}</em>
        </span>
      </div>
    </div>
  </div>
</template>

<style scoped>
.card {
  position: absolute;
  inset: 44px 32px;
  padding: 16px;
  border-radius: 18px;
  background: #fff;
  box-shadow: 0 10px 26px #1d2c2314, inset 0 0 0 1px #1d2c230d;
}

.head {
  margin: 0 0 12px;
  font-size: 12px;
  font-weight: 600;
  color: #22331f;
}

.row {
  display: flex;
  align-items: center;
  gap: 9px;
  margin-top: 7px;
  padding: 7px;
  border-radius: 12px;
  background: #f6f8f4;
  opacity: 0;
  animation: var(--loop) cubic-bezier(0.23, 1, 0.32, 1) infinite;
}

.row:nth-child(2) { animation-name: land-one; }
.row:nth-child(3) { animation-name: land-two; }
.row:nth-child(4) { animation-name: land-three; }

@keyframes land-one {
  0%, 6% { opacity: 0; transform: translateY(12px) scale(0.96); }
  14%, 90% { opacity: 1; transform: none; }
  95%, 100% { opacity: 0; transform: translateY(-5px); }
}

@keyframes land-two {
  0%, 30% { opacity: 0; transform: translateY(12px) scale(0.96); }
  38%, 90% { opacity: 1; transform: none; }
  95%, 100% { opacity: 0; transform: translateY(-5px); }
}

@keyframes land-three {
  0%, 54% { opacity: 0; transform: translateY(12px) scale(0.96); }
  62%, 90% { opacity: 1; transform: none; }
  95%, 100% { opacity: 0; transform: translateY(-5px); }
}

.row img {
  width: 34px;
  height: 34px;
  border-radius: 8px;
  object-fit: cover;
  flex-shrink: 0;
}

.text {
  display: flex;
  flex-direction: column;
  gap: 2px;
  min-width: 0;
}

.text b {
  font-size: 11px;
  font-weight: 600;
  color: #22331f;
}

.text em {
  display: flex;
  align-items: center;
  gap: 3px;
  font-style: normal;
  font-size: 8.5px;
  color: #7b8878;
}
</style>
