<script setup lang="ts">
import { MapPin } from "@lucide/vue";

/**
 * "Keep every song you collect."
 *
 * The loop: rows land one after another, a sheen runs across each as it
 * arrives, and the count above them ticks up to match. Every row runs the same
 * undelayed clock and carries its own stop points rather than using
 * `animation-delay`, because a delayed cycle also *ends* late, which would drop
 * the first row while the last was still arriving.
 *
 * The count used to be left out, on the grounds that a number and the rows
 * beside it are separate animations whose clocks are not guaranteed to line up
 * (a garden reading "1" above three songs is worse than no number at all). The
 * fix is not to drop the number but to stop it being a second clock: the three
 * digits are stacked in one box and each is visible exactly across its own
 * row's window of the same `--loop` timeline. There is nothing left to drift.
 *
 * Reduced motion freezes the set at 70%, which here is all three rows landed
 * and the count reading 3. See HomeFeatureTile.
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
      <div class="head">
        <p class="head-title">Your garden</p>
        <span class="tally">
          <em class="tally-1">1</em>
          <em class="tally-2">2</em>
          <em class="tally-3">3</em>
          <i>kept</i>
        </span>
      </div>

      <div v-for="(row, index) in rows" :key="row.art" class="row" :class="`row-${index + 1}`">
        <span class="art">
          <img :src="`/images/${row.art}.jpg`" alt="" width="34" height="34" loading="lazy" />
        </span>
        <span class="text">
          <b>{{ row.title }}</b>
          <em><MapPin :size="8" /> {{ row.place }}</em>
        </span>
        <!-- The sheen: a narrow highlight crossing the row on arrival, so a
             song landing reads as something gained rather than as a list
             redrawing itself. -->
        <span class="sheen" aria-hidden="true" />
      </div>
    </div>
  </div>
</template>

<style scoped>
.card {
  position: absolute;
  inset: 40px 30px;
  padding: 15px;
  border-radius: 18px;
  background: #fff;
  box-shadow: 0 10px 26px #1d2c2314, inset 0 0 0 1px #1d2c230d;
}

.head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  margin-bottom: 11px;
}

.head-title {
  margin: 0;
  font-size: 12px;
  font-weight: 600;
  color: #22331f;
}

/*
 * The count.
 *
 * The digits are stacked absolutely inside a fixed-width box so the word
 * "kept" beside them never moves, and each digit's window matches exactly one
 * row's. Same timeline, same file. See the note at the top.
 */
.tally {
  position: relative;
  display: flex;
  align-items: baseline;
  gap: 4px;
  font-size: 11px;
  color: #7b8878;
}

.tally em {
  position: absolute;
  font-style: normal;
  font-size: 12px;
  font-weight: 600;
  color: #389e4b;
}

.tally i {
  /* Reserves the digit's width; the digits themselves are taken out of flow. */
  margin-left: 9px;
  font-style: normal;
}

.tally em {
  opacity: 0;
  animation: var(--loop) ease-out infinite;
}

.tally-1 { animation-name: tally-one; }
.tally-2 { animation-name: tally-two; }
.tally-3 { animation-name: tally-three; }

@keyframes tally-one {
  0%, 12% { opacity: 0; transform: translateY(5px); }
  16%, 34% { opacity: 1; transform: none; }
  38%, 100% { opacity: 0; transform: translateY(-5px); }
}

@keyframes tally-two {
  0%, 36% { opacity: 0; transform: translateY(5px); }
  40%, 58% { opacity: 1; transform: none; }
  62%, 100% { opacity: 0; transform: translateY(-5px); }
}

@keyframes tally-three {
  0%, 60% { opacity: 0; transform: translateY(5px); }
  64%, 90% { opacity: 1; transform: none; }
  95%, 100% { opacity: 0; transform: translateY(-5px); }
}

.row {
  position: relative;
  display: flex;
  align-items: center;
  gap: 9px;
  margin-top: 7px;
  padding: 7px;
  border-radius: 12px;
  background: #f6f8f4;
  overflow: hidden;
  opacity: 0;
  animation: var(--loop) cubic-bezier(0.23, 1, 0.32, 1) infinite;
}

/* Keyed by an explicit class rather than `nth-of-type`: the header is a
   sibling <div>, so the rows are not the first three of their type. */
.row-1 { animation-name: land-one; }
.row-2 { animation-name: land-two; }
.row-3 { animation-name: land-three; }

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

.sheen {
  position: absolute;
  inset: 0;
  background: linear-gradient(105deg, transparent 38%, #ffffffe6 50%, transparent 62%);
  transform: translateX(-120%);
  animation: var(--loop) ease-out infinite;
}

.row-1 .sheen { animation-name: sheen-one; }
.row-2 .sheen { animation-name: sheen-two; }
.row-3 .sheen { animation-name: sheen-three; }

@keyframes sheen-one {
  0%, 10% { transform: translateX(-120%); }
  24%, 100% { transform: translateX(120%); }
}

@keyframes sheen-two {
  0%, 34% { transform: translateX(-120%); }
  48%, 100% { transform: translateX(120%); }
}

@keyframes sheen-three {
  0%, 58% { transform: translateX(-120%); }
  72%, 100% { transform: translateX(120%); }
}

/* A clipping wrapper, so the sheen passing over the row does not bleed past
   the corner of the artwork. */
.art {
  display: block;
  flex-shrink: 0;
  width: 34px;
  height: 34px;
  border-radius: 8px;
  overflow: hidden;
}

.row img {
  display: block;
  width: 34px;
  height: 34px;
  object-fit: cover;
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
