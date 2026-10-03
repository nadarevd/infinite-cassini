<script setup lang="ts">
import { Music2 } from "@lucide/vue";

/**
 * "Find songs hidden around you."
 *
 * The loop: you walk a short route across the map, and every seed you reach
 * opens from an anonymous dot into the song someone left there. Three open in
 * turn, and all three stay open to the end of the loop. A map with one song on
 * it looked like the app had found the only one there is.
 *
 * Walking, rather than sweeping a radius from a dot that never moves, is the
 * point: the earlier version could be read as "Meadow scans for songs", which
 * is exactly the thing Meadow does not do. Here the pickups only happen where
 * the walker actually goes, and the two seeds off the route stay anonymous for
 * the whole loop, and that gap is what the reveal radius looks like.
 *
 * Every timeline shares the tile's `--loop` clock and holds its finished state
 * from ~66% to ~90%, because reduced motion freezes the whole set at 70%. See
 * HomeFeatureTile.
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
      <!-- The route, drawn once and left there: the walker is easier to follow
           when you can already see where it is going. Its corners are the three
           seed centres, so the two never drift apart. -->
      <svg class="route" viewBox="0 0 300 300" aria-hidden="true">
        <path d="M150 150 L201 83 L77 193 L217 221" />
      </svg>

      <!-- Out of range for the whole loop. -->
      <span class="seed seed-far-a" />
      <span class="seed seed-far-b" />

      <template v-for="song in nearby" :key="song.key">
        <span class="seed" :class="`seed-${song.key}`" />
        <!-- The pickup: a ring that snaps outward where the seed was. -->
        <span class="pop" :class="`pop-${song.key}`" />
        <span class="chip" :class="`chip-${song.key}`">
          <img :src="`/images/${song.art}.webp`" alt="" width="26" height="26" loading="lazy" />
          <span class="chip-text">
            <b>{{ song.title }}</b>
            <i>{{ song.artist }}</i>
          </span>
          <Music2 :size="11" class="chip-icon" />
        </span>
      </template>

      <!--
        The walker.

        Two nested elements on purpose: the wrapper carries the route (a
        `translate` on the loop clock) and the puck inside carries the bob, so
        the two transforms never have to be composed into one keyframe set.
      -->
      <span class="walker">
        <span class="range" />
        <span class="range range-late" />
        <span class="you" />
      </span>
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

.route {
  position: absolute;
  inset: 0;
  width: 100%;
  height: 100%;
}

.route path {
  fill: none;
  stroke: #389e4b;
  stroke-width: 2;
  stroke-linecap: round;
  stroke-linejoin: round;
  stroke-dasharray: 1 7;
  opacity: 0.35;
  animation: route-crawl 1.4s linear infinite;
}

@keyframes route-crawl {
  to { stroke-dashoffset: -8; }
}

/*
 * The walker.
 *
 * Positioned at the stage centre and moved by `translate`, so the corners of
 * `stroll` are offsets from (150, 150), the same three points the route path
 * turns at. A pause at each one is what makes a pickup read as arriving
 * somewhere rather than passing through.
 */
.walker {
  position: absolute;
  left: 150px;
  top: 150px;
  width: 0;
  height: 0;
  animation: stroll var(--loop) cubic-bezier(0.45, 0, 0.35, 1) infinite;
}

@keyframes stroll {
  0%, 6% { transform: translate(0, 0); }
  20%, 28% { transform: translate(51px, -67px); }
  42%, 50% { transform: translate(-73px, 43px); }
  64%, 90% { transform: translate(67px, 71px); }
  100% { transform: translate(0, 0); }
}

.you {
  position: absolute;
  left: -7px;
  top: -7px;
  width: 14px;
  height: 14px;
  border-radius: 50%;
  background: #389e4b;
  box-shadow: 0 0 0 3px #fff, 0 2px 8px #1d2c2333;
  /* Its own clock, deliberately: a step in the walk should not stretch or
     shrink with the length of the leg the walker is on. */
  animation: bob 0.6s ease-in-out infinite;
}

@keyframes bob {
  50% { transform: scale(1.12); }
}

/* What you can hear from where you are standing. It travels with the walker,
   so the range is a property of you rather than of the map. */
.range {
  position: absolute;
  left: -52px;
  top: -52px;
  width: 104px;
  height: 104px;
  border: 1.5px solid #389e4b;
  border-radius: 50%;
  opacity: 0;
  animation: pulse 2s ease-out infinite;
}

.range-late {
  animation-delay: -1s;
}

@keyframes pulse {
  0% { transform: scale(0.25); opacity: 0; }
  14% { opacity: 0.55; }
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
 * The three on the route. Each hands off to its chip as the walker arrives:
 * the dot goes at the same moment the chip lands, so there is never a frame
 * with both or with neither.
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
  0%, 42% { opacity: 1; transform: scale(1); }
  48%, 92% { opacity: 0; transform: scale(0.4); }
  97%, 100% { opacity: 1; transform: scale(1); }
}

@keyframes seed-open-c {
  0%, 64% { opacity: 1; transform: scale(1); }
  70%, 92% { opacity: 0; transform: scale(0.4); }
  97%, 100% { opacity: 1; transform: scale(1); }
}

/* Centred on its seed (10px dot, 34px ring), so the burst comes out of the
   thing that was picked up rather than from near it. */
.pop {
  position: absolute;
  width: 34px;
  height: 34px;
  margin: -12px 0 0 -12px;
  border: 2px solid #389e4b;
  border-radius: 50%;
  opacity: 0;
}

.pop-a { left: 196px; top: 78px; animation: pick var(--loop) ease-out infinite; }
.pop-b { left: 72px; top: 188px; animation: pick-b var(--loop) ease-out infinite; }
.pop-c { left: 212px; top: 216px; animation: pick-c var(--loop) ease-out infinite; }

@keyframes pick {
  0%, 20% { opacity: 0; transform: scale(0.2); }
  24% { opacity: 0.8; }
  34%, 100% { opacity: 0; transform: scale(1.3); }
}

@keyframes pick-b {
  0%, 42% { opacity: 0; transform: scale(0.2); }
  46% { opacity: 0.8; }
  56%, 100% { opacity: 0; transform: scale(1.3); }
}

@keyframes pick-c {
  0%, 64% { opacity: 0; transform: scale(0.2); }
  68% { opacity: 0.8; }
  78%, 100% { opacity: 0; transform: scale(1.3); }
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
.chip-a { left: 118px; top: 46px; animation: chip-in-a var(--loop) cubic-bezier(0.23, 1, 0.32, 1) infinite; }
.chip-b { left: 6px; top: 206px; animation: chip-in-b var(--loop) cubic-bezier(0.23, 1, 0.32, 1) infinite; }
.chip-c { left: 146px; top: 250px; animation: chip-in-c var(--loop) cubic-bezier(0.23, 1, 0.32, 1) infinite; }

/*
 * Each chip lands as the walker reaches its dot and stays put until the loop
 * resets, so the scene builds to all three rather than showing them one at a
 * time. The hold through 90% is also the frame reduced motion freezes on.
 */
@keyframes chip-in-a {
  0%, 20% { opacity: 0; transform: translateY(8px) scale(0.9); }
  28%, 90% { opacity: 1; transform: none; }
  96%, 100% { opacity: 0; transform: translateY(-4px) scale(0.96); }
}

@keyframes chip-in-b {
  0%, 42% { opacity: 0; transform: translateY(8px) scale(0.9); }
  50%, 90% { opacity: 1; transform: none; }
  96%, 100% { opacity: 0; transform: translateY(-4px) scale(0.96); }
}

@keyframes chip-in-c {
  0%, 64% { opacity: 0; transform: translateY(8px) scale(0.9); }
  72%, 90% { opacity: 1; transform: none; }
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
