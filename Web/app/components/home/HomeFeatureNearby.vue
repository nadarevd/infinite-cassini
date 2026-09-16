<script setup lang="ts">
import { Music2 } from "@lucide/vue";

/**
 * "Close enough to hear it."
 *
 * The loop: your radius sweeps outward, and each seed it reaches opens from an
 * anonymous dot into the song someone left there. Three open in turn, nearest
 * first, and all three are on screen together by the end of the sweep — a map
 * with one song on it looked like the app had found the only one there is.
 *
 * One dot never opens. That gap is the point of the scene: it is outside the
 * radius, so it stays anonymous, which is what the 200 m rule looks like.
 */
const nearby = [
  { key: "a", title: "Night Job", artist: "Bas", art: "nightjob" },
  { key: "b", title: "Pink + White", artist: "Frank Ocean", art: "pinkwhite" },
  { key: "c", title: "SOS", artist: "SZA", art: "sos" },
];
</script>

<template>
  <div class="stage">
    <div class="map">
      <span class="ring ring-a" />
      <span class="ring ring-b" />
      <span class="you" />

      <!-- Out of range for the whole loop. -->
      <span class="seed seed-far-a" />
      <span class="seed seed-far-b" />

      <template v-for="song in nearby" :key="song.key">
        <span class="seed" :class="`seed-${song.key}`" />
        <span class="chip" :class="`chip-${song.key}`">
          <img :src="`/images/${song.art}.jpg`" alt="" width="26" height="26" loading="lazy" />
          <span class="chip-text">
            <b>{{ song.title }}</b>
            <i>{{ song.artist }}</i>
          </span>
          <Music2 :size="11" class="chip-icon" />
        </span>
      </template>
    </div>
  </div>
</template>

<style scoped>
.map {
  position: absolute;
  inset: 0;
  /* A street grid, drawn rather than fetched: two repeating gradients cost
     nothing and never block the loop on a network round trip. */
  background:
    repeating-linear-gradient(0deg, #1d2c2309 0 1px, transparent 1px 38px),
    repeating-linear-gradient(90deg, #1d2c2309 0 1px, transparent 1px 38px);
}

.you {
  position: absolute;
  left: 50%;
  top: 50%;
  width: 14px;
  height: 14px;
  margin: -7px 0 0 -7px;
  border-radius: 50%;
  background: #389e4b;
  box-shadow: 0 0 0 3px #fff, 0 2px 8px #1d2c2333;
}

.ring {
  position: absolute;
  left: 50%;
  top: 50%;
  width: 170px;
  height: 170px;
  margin: -85px 0 0 -85px;
  border: 1.5px solid #389e4b;
  border-radius: 50%;
  opacity: 0;
  animation: sweep var(--loop) ease-out infinite;
}

/* Half a loop apart, so the radius always reads as moving outward rather than
   as one ring that keeps vanishing. */
.ring-b {
  animation-delay: calc(var(--loop) / -2);
}

@keyframes sweep {
  0% { transform: scale(0.15); opacity: 0; }
  12% { opacity: 0.7; }
  100% { transform: scale(1); opacity: 0; }
}

.seed {
  position: absolute;
  width: 10px;
  height: 10px;
  border-radius: 50%;
  background: #8fa891;
  box-shadow: 0 0 0 2.5px #ffffffcc;
}

.seed-far-a { left: 30px; top: 42px; }
.seed-far-b { left: 40px; top: 108px; }

/*
 * Three seeds, placed at increasing distance from the centre so the sweep
 * reaches them in the order they open. Each hands off to its chip: the dot
 * fades as the chip lands, so there is never a moment with both, or neither.
 */
.seed-a { left: 196px; top: 78px; background: #389e4b; animation: seed-open-a var(--loop) linear infinite; }
.seed-b { left: 72px; top: 188px; background: #389e4b; animation: seed-open-b var(--loop) linear infinite; }
.seed-c { left: 212px; top: 216px; background: #389e4b; animation: seed-open-c var(--loop) linear infinite; }

@keyframes seed-open-a {
  0%, 20% { opacity: 1; transform: scale(1); }
  26%, 92% { opacity: 0; transform: scale(0.4); }
  97%, 100% { opacity: 1; transform: scale(1); }
}

@keyframes seed-open-b {
  0%, 40% { opacity: 1; transform: scale(1); }
  46%, 92% { opacity: 0; transform: scale(0.4); }
  97%, 100% { opacity: 1; transform: scale(1); }
}

@keyframes seed-open-c {
  0%, 60% { opacity: 1; transform: scale(1); }
  66%, 92% { opacity: 0; transform: scale(0.4); }
  97%, 100% { opacity: 1; transform: scale(1); }
}

.chip {
  position: absolute;
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 7px 10px 7px 7px;
  border-radius: 999px;
  /* Frosted, not solid: this is the one surface sitting straight on the
     gradient, so it picks the colour up the way the app's own glass would.
     Kept opaque enough (0.72) that 9px type still clears contrast — the
     displacement-map glass used elsewhere on the site is far too soft to put
     text this small on. */
  background: rgb(255 255 255 / 0.72);
  backdrop-filter: blur(12px) saturate(1.5);
  box-shadow:
    inset 0 1px 0 rgb(255 255 255 / 0.9),
    inset 0 0 0 1px rgb(29 44 35 / 0.06),
    0 8px 20px #1d2c2320;
  opacity: 0;
}

/* Each chip sits beside its own dot, and they are spread to three corners of
   the stage so all three can be open at once without overlapping. */
.chip-a { left: 118px; top: 56px; animation: chip-in-a var(--loop) cubic-bezier(0.23, 1, 0.32, 1) infinite; }
.chip-b { left: 6px; top: 196px; animation: chip-in-b var(--loop) cubic-bezier(0.23, 1, 0.32, 1) infinite; }
.chip-c { left: 150px; top: 244px; animation: chip-in-c var(--loop) cubic-bezier(0.23, 1, 0.32, 1) infinite; }

/*
 * Each chip lands as the sweep passes its dot and stays put until the loop
 * resets, so the scene builds to all three rather than passing them one at a
 * time. The 70% hold is also the frame reduced motion freezes on — see
 * HomeFeatureTile.
 */
@keyframes chip-in-a {
  0%, 20% { opacity: 0; transform: translateY(8px) scale(0.9); }
  30%, 90% { opacity: 1; transform: none; }
  96%, 100% { opacity: 0; transform: translateY(-4px) scale(0.96); }
}

@keyframes chip-in-b {
  0%, 40% { opacity: 0; transform: translateY(8px) scale(0.9); }
  50%, 90% { opacity: 1; transform: none; }
  96%, 100% { opacity: 0; transform: translateY(-4px) scale(0.96); }
}

@keyframes chip-in-c {
  0%, 60% { opacity: 0; transform: translateY(8px) scale(0.9); }
  70%, 90% { opacity: 1; transform: none; }
  96%, 100% { opacity: 0; transform: translateY(-4px) scale(0.96); }
}

.chip img {
  width: 26px;
  height: 26px;
  border-radius: 50%;
  object-fit: cover;
  flex-shrink: 0;
}

.chip-text {
  display: flex;
  flex-direction: column;
  gap: 1px;
  line-height: 1.25;
  white-space: nowrap;
}

.chip-text b {
  font-size: 11px;
  font-weight: 600;
  color: #22331f;
}

.chip-text i {
  font-style: normal;
  font-size: 9px;
  color: #7b8878;
}

.chip-icon {
  color: #389e4b;
  flex-shrink: 0;
}
</style>
