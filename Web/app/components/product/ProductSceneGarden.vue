<script setup lang="ts">
import { MapPin } from "@lucide/vue";

/**
 * "Take the feeling with you."
 *
 * The loop: the garden fills. Rows arrive one after another, each carrying the
 * place it was found, and the count climbs with them. Nothing is pressed —
 * this scene is about accumulation, so the only motion is things landing.
 */
const rows = [
  { art: "seaofcloud", title: "Sea of Cloud", artist: "Nujabes", place: "Trinity Bellwoods" },
  { art: "lovemaze", title: "Love Maze", artist: "BTS", place: "Kensington Market" },
  { art: "pinkwhite", title: "Pink + White", artist: "Frank Ocean", place: "Riverdale Park" },
  { art: "nightjob", title: "Night Job", artist: "Bas", place: "The Beaches" },
];
</script>

<template>
  <div class="garden">
    <p class="title">Your garden</p>
    <p class="sub">
      <span class="count">
        <b v-for="n in 4" :key="n">{{ n }}</b>
      </span>
      collected · 2 planted
    </p>

    <div class="segments">
      <span class="segment active">Picked up</span>
      <span class="segment">Placed by you</span>
    </div>

    <div v-for="row in rows" :key="row.art" class="row">
      <img :src="`/images/${row.art}.webp`" alt="" width="200" height="200" />
      <span class="text">
        <b>{{ row.title }}</b>
        <i>{{ row.artist }}</i>
        <em><MapPin :size="9" /> {{ row.place }}</em>
      </span>
    </div>
  </div>
</template>

<style scoped>
.garden {
  position: absolute;
  inset: 0;
  padding: 62px 16px 0;
  background: var(--m-paper);
}

.title {
  margin: 0;
  font-size: 22px;
  font-weight: 700;
  letter-spacing: -0.6px;
}

.sub {
  display: flex;
  align-items: baseline;
  gap: 4px;
  margin: 4px 0 0;
  font-size: 11px;
  color: var(--m-ink-2);
}

/*
 * One timeline, stated four times.
 *
 * Rows and the counter have to agree — a garden showing three songs above the
 * number 4 is worse than no counter at all — and per-element `animation-delay`
 * cannot do that: a delayed cycle also *ends* late, so rows started to drop
 * out from the top while the count was still climbing. Instead every element
 * runs the same undelayed clock and carries its own stop points, so they
 * appear one after another and all reset together at 96%.
 *
 *   row 1 @  8%   row 2 @ 26%   row 3 @ 44%   row 4 @ 62%
 *   digit 1 @ 12% digit 2 @ 30% digit 3 @ 48% digit 4 @ 66%
 *   everything holds to 92%, clears by 96%
 */
.count {
  position: relative;
  display: inline-block;
  width: 7px;
  height: 13px;
}

.count b {
  position: absolute;
  inset: 0;
  color: var(--m-ink);
  font-variant-numeric: tabular-nums;
  opacity: 0;
  animation: var(--loop) linear infinite;
}

.count b:nth-child(1) {
  animation-name: digit-one;
}
.count b:nth-child(2) {
  animation-name: digit-two;
}
.count b:nth-child(3) {
  animation-name: digit-three;
}
.count b:nth-child(4) {
  animation-name: digit-four;
}

@keyframes digit-one {
  0%,
  11% {
    opacity: 0;
  }
  12%,
  29% {
    opacity: 1;
  }
  30%,
  100% {
    opacity: 0;
  }
}

@keyframes digit-two {
  0%,
  29% {
    opacity: 0;
  }
  30%,
  47% {
    opacity: 1;
  }
  48%,
  100% {
    opacity: 0;
  }
}

@keyframes digit-three {
  0%,
  47% {
    opacity: 0;
  }
  48%,
  65% {
    opacity: 1;
  }
  66%,
  100% {
    opacity: 0;
  }
}

@keyframes digit-four {
  0%,
  65% {
    opacity: 0;
  }
  66%,
  92% {
    opacity: 1;
  }
  96%,
  100% {
    opacity: 0;
  }
}

.segments {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 3px;
  margin-top: 12px;
  padding: 3px;
  border: 1px solid var(--m-border);
  border-radius: 999px;
}

.segment {
  padding: 7px 0;
  border-radius: 999px;
  text-align: center;
  font-size: 10px;
  font-weight: 600;
  color: var(--m-ink-2);
}

.segment.active {
  background: var(--m-surface-raised);
  color: var(--m-ink);
}

.row {
  display: flex;
  align-items: center;
  gap: 10px;
  margin-top: 7px;
  padding: 8px;
  border: 1px solid var(--m-border);
  border-radius: 15px;
  background: var(--m-surface);
  opacity: 0;
  animation: var(--loop) cubic-bezier(0.23, 1, 0.32, 1) infinite;
}

.row:nth-child(4) {
  animation-name: land-one;
}
.row:nth-child(5) {
  animation-name: land-two;
}
.row:nth-child(6) {
  animation-name: land-three;
}
.row:nth-child(7) {
  animation-name: land-four;
}

@keyframes land-one {
  0%,
  4% {
    opacity: 0;
    transform: translateY(14px) scale(0.96);
  }
  12%,
  92% {
    opacity: 1;
    transform: none;
  }
  96%,
  100% {
    opacity: 0;
    transform: translateY(-6px);
  }
}

@keyframes land-two {
  0%,
  22% {
    opacity: 0;
    transform: translateY(14px) scale(0.96);
  }
  30%,
  92% {
    opacity: 1;
    transform: none;
  }
  96%,
  100% {
    opacity: 0;
    transform: translateY(-6px);
  }
}

@keyframes land-three {
  0%,
  40% {
    opacity: 0;
    transform: translateY(14px) scale(0.96);
  }
  48%,
  92% {
    opacity: 1;
    transform: none;
  }
  96%,
  100% {
    opacity: 0;
    transform: translateY(-6px);
  }
}

@keyframes land-four {
  0%,
  58% {
    opacity: 0;
    transform: translateY(14px) scale(0.96);
  }
  66%,
  92% {
    opacity: 1;
    transform: none;
  }
  96%,
  100% {
    opacity: 0;
    transform: translateY(-6px);
  }
}

.row img {
  width: 40px;
  height: 40px;
  border-radius: 9px;
  object-fit: cover;
  box-shadow: inset 0 0 0 1px rgb(255 255 255 / 0.14);
}

.text {
  display: flex;
  flex-direction: column;
  gap: 1px;
  min-width: 0;
}

.text b {
  font-size: 12px;
  font-weight: 600;
}

.text i {
  font-style: normal;
  font-size: 10px;
  color: var(--m-ink-2);
}

.text em {
  display: flex;
  align-items: center;
  gap: 3px;
  font-style: normal;
  font-size: 8.5px;
  color: var(--m-ink-2);
}
</style>
