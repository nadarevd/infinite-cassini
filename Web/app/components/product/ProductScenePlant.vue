<script setup lang="ts">
import { Search, Sprout } from "@lucide/vue";

/**
 * "Leave a song."
 *
 * The loop: the plant sheet opens, a song is chosen from the catalogue, a note
 * types itself, the button is pressed, and a seed with your name on it appears
 * on the map.
 *
 *   0–10   map, tab bar, plant button pulses
 *   10–24  sheet in
 *   24–34  a row highlights
 *   34–44  note step swaps in
 *   44–62  note types
 *   62–70  press
 *   70–82  sheet out, marker lands
 *   82–100 hold, reset
 */
const rows = [
  { art: "pinkwhite", title: "Pink + White", artist: "Frank Ocean" },
  { art: "lovemaze", title: "Love Maze", artist: "BTS" },
  { art: "nightjob", title: "Night Job", artist: "Bas" },
];
</script>

<template>
  <div class="plant">
    <ProductSceneMap />

    <!-- What you leave behind. -->
    <div class="planted">
      <span class="planted-art"><img src="/images/pinkwhite.webp" alt="" width="200" height="200" /></span>
      <span class="planted-stem" />
      <span class="planted-tag">yours</span>
    </div>

    <div class="you"><span class="dot" /></div>

    <!-- The tab bar, with the plant button as the thing being pressed. -->
    <div class="tabbar">
      <span class="tab">Explore</span>
      <span class="plant-btn"><Sprout :size="17" /></span>
      <span class="tab">Garden</span>
    </div>

    <div class="sheet">
      <span class="grabber" />

      <div class="step step-pick">
        <p class="sheet-title">Plant a seed</p>
        <p class="sheet-sub">Trinity Bellwoods · 5 of 5 plants left</p>
        <div class="field"><Search :size="12" /> Search songs, artists</div>
        <div
          v-for="(row, index) in rows"
          :key="row.art"
          class="row"
          :class="{ chosen: index === 0 }"
        >
          <img :src="`/images/${row.art}.webp`" alt="" width="200" height="200" />
          <span>
            <b>{{ row.title }}</b>
            <i>{{ row.artist }}</i>
          </span>
        </div>
      </div>

      <div class="step step-note">
        <p class="sheet-title">Say why</p>
        <div class="chosen-card">
          <img src="/images/pinkwhite.webp" alt="" width="200" height="200" />
          <span>
            <b>Pink + White</b>
            <i>Frank Ocean</i>
          </span>
        </div>
        <div class="note">
          <!-- The hidden copy sets the width; the visible one is revealed
               across it, so the caret stops at the full stop instead of at the
               right edge of the box. -->
          <span class="note-line">
            <span class="note-sizer">We sat on this hill all summer.</span>
            <span class="note-typed">We sat on this hill all summer.</span>
          </span>
        </div>
        <div class="plant-cta"><Sprout :size="15" /> Plant it here</div>
      </div>
    </div>
  </div>
</template>

<style scoped>
.plant {
  position: absolute;
  inset: 0;
}

/* Map furniture ------------------------------------------------------- */

.you {
  position: absolute;
  top: 46%;
  left: 46%;
  display: grid;
  place-items: center;
}

.dot {
  width: 15px;
  height: 15px;
  border-radius: 50%;
  background: #fff;
  border: 3px solid var(--m-accent);
  box-shadow: 0 2px 8px rgb(0 0 0 / 0.5);
}

.planted {
  position: absolute;
  top: 46%;
  left: 46%;
  display: grid;
  place-items: center;
  transform: translate(-50%, -100%) scale(0);
  animation: planted-in var(--loop) cubic-bezier(0.23, 1, 0.32, 1) infinite;
}

@keyframes planted-in {
  0%,
  74% {
    transform: translate(-50%, -100%) scale(0);
    opacity: 0;
  }
  80% {
    transform: translate(-50%, -100%) scale(1.15);
    opacity: 1;
  }
  84%,
  94% {
    transform: translate(-50%, -100%) scale(1);
    opacity: 1;
  }
  100% {
    transform: translate(-50%, -100%) scale(0);
    opacity: 0;
  }
}

.planted-art {
  grid-area: 1 / 1;
  width: 42px;
  height: 42px;
  border-radius: 50%;
  border: 3px solid var(--m-accent);
  overflow: hidden;
}

.planted-art img {
  width: 100%;
  height: 100%;
  object-fit: cover;
}

.planted-stem {
  grid-area: 2 / 1;
  width: 3px;
  height: 8px;
  background: var(--m-accent);
}

.planted-tag {
  grid-area: 1 / 1;
  align-self: end;
  justify-self: center;
  transform: translateY(6px);
  padding: 1px 5px;
  border-radius: 999px;
  background: var(--m-accent);
  color: var(--m-on-accent);
  font-size: 8px;
  font-weight: 700;
}

/* Tab bar ------------------------------------------------------------- */

.tabbar {
  position: absolute;
  left: 50%;
  bottom: 26px;
  transform: translateX(-50%);
  display: flex;
  align-items: center;
  gap: 14px;
  padding: 7px 14px;
  border-radius: 999px;
  background: color-mix(in srgb, var(--m-surface) 62%, transparent);
  backdrop-filter: blur(18px) saturate(180%);
  border: 1px solid rgb(255 255 255 / 0.1);
}

.tab {
  font-size: 9px;
  font-weight: 600;
  color: var(--m-ink-2);
}

.plant-btn {
  display: grid;
  place-items: center;
  width: 40px;
  height: 40px;
  border-radius: 50%;
  background: var(--m-accent);
  color: var(--m-on-accent);
  animation: tap var(--loop) cubic-bezier(0.23, 1, 0.32, 1) infinite;
}

@keyframes tap {
  0%,
  4% {
    transform: scale(1);
  }
  7% {
    transform: scale(0.88);
  }
  11%,
  100% {
    transform: scale(1);
  }
}

/* The sheet ----------------------------------------------------------- */

.sheet {
  position: absolute;
  inset: auto 0 0;
  height: 74%;
  padding: 0 14px;
  border-radius: 26px 26px 38px 38px;
  background: color-mix(in srgb, var(--m-paper) 84%, transparent);
  backdrop-filter: blur(20px) saturate(170%);
  border-top: 1px solid rgb(255 255 255 / 0.1);
  overflow: hidden;
  transform: translateY(100%);
  animation: sheet var(--loop) cubic-bezier(0.23, 1, 0.32, 1) infinite;
}

@keyframes sheet {
  0%,
  10% {
    transform: translateY(100%);
  }
  20%,
  70% {
    transform: translateY(0);
  }
  80%,
  100% {
    transform: translateY(100%);
  }
}

.grabber {
  display: block;
  width: 34px;
  height: 4px;
  margin: 8px auto 10px;
  border-radius: 999px;
  background: rgb(246 248 245 / 0.3);
}

.step {
  position: absolute;
  inset: 30px 14px auto;
}

.step-pick {
  animation: step-out var(--loop) linear infinite;
}

.step-note {
  opacity: 0;
  animation: step-in var(--loop) linear infinite;
}

@keyframes step-out {
  0%,
  34% {
    opacity: 1;
  }
  38%,
  100% {
    opacity: 0;
  }
}

@keyframes step-in {
  0%,
  36% {
    opacity: 0;
  }
  42%,
  76% {
    opacity: 1;
  }
  100% {
    opacity: 0;
  }
}

.sheet-title {
  margin: 0;
  font-size: 17px;
  font-weight: 700;
  letter-spacing: -0.3px;
}

.sheet-sub {
  margin: 3px 0 0;
  font-size: 9.5px;
  color: var(--m-ink-2);
}

.field {
  display: flex;
  align-items: center;
  gap: 6px;
  height: 32px;
  margin-top: 11px;
  padding: 0 10px;
  border-radius: 11px;
  background: rgb(4 8 5 / 0.3);
  border: 1px solid rgb(246 248 245 / 0.08);
  color: var(--m-ink-2);
  font-size: 11px;
}

.row {
  display: flex;
  align-items: center;
  gap: 9px;
  margin-top: 7px;
  padding: 7px;
  border-radius: 12px;
  background: rgb(246 248 245 / 0.07);
  border: 1px solid transparent;
}

.row img {
  width: 32px;
  height: 32px;
  border-radius: 7px;
  object-fit: cover;
  box-shadow: inset 0 0 0 1px rgb(255 255 255 / 0.14);
}

.row span {
  display: flex;
  flex-direction: column;
}

.row b {
  font-size: 11.5px;
  font-weight: 600;
}

.row i {
  font-style: normal;
  font-size: 9.5px;
  color: var(--m-ink-2);
}

.row.chosen {
  animation: choose var(--loop) linear infinite;
}

@keyframes choose {
  0%,
  26% {
    background: rgb(246 248 245 / 0.07);
    border-color: transparent;
  }
  30%,
  100% {
    background: rgb(63 217 104 / 0.14);
    border-color: rgb(63 217 104 / 0.5);
  }
}

.chosen-card {
  display: flex;
  align-items: center;
  gap: 10px;
  margin-top: 12px;
  padding: 9px;
  border-radius: 13px;
  background: rgb(246 248 245 / 0.07);
}

.chosen-card img {
  width: 40px;
  height: 40px;
  border-radius: 9px;
  object-fit: cover;
}

.chosen-card span {
  display: flex;
  flex-direction: column;
}

.chosen-card b {
  font-size: 12px;
}

.chosen-card i {
  font-style: normal;
  font-size: 10px;
  color: var(--m-ink-2);
}

.note {
  height: 58px;
  margin-top: 10px;
  padding: 9px 10px;
  border-radius: 12px;
  background: rgb(4 8 5 / 0.3);
  border: 1px solid rgb(246 248 245 / 0.08);
  font-size: 11.5px;
  line-height: 1.5;
}

/*
 * Typing.
 *
 * Animating `width: 0 → 100%` on the text made 100% mean *the width of the
 * note box*, so the caret kept travelling long after the sentence ended and
 * left a gap the length of a thumb. The sizer holds the line's true width and
 * the animated copy is revealed across that instead.
 */
.note-line {
  position: relative;
  display: inline-block;
}

.note-sizer {
  visibility: hidden;
  white-space: nowrap;
}

.note-typed {
  position: absolute;
  inset: 0;
  overflow: hidden;
  white-space: nowrap;
  border-right: 1.5px solid var(--m-accent);
  width: 0;
  animation: type var(--loop) steps(31, end) infinite;
}

@keyframes type {
  0%,
  44% {
    width: 0;
  }
  60%,
  100% {
    width: 100%;
  }
}

.plant-cta {
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 7px;
  height: 40px;
  margin-top: 11px;
  border-radius: 13px;
  background: var(--m-accent);
  color: var(--m-on-accent);
  font-size: 13.5px;
  font-weight: 600;
  animation: press var(--loop) cubic-bezier(0.23, 1, 0.32, 1) infinite;
}

@keyframes press {
  0%,
  64% {
    transform: scale(1);
  }
  68% {
    transform: scale(0.95);
  }
  72%,
  100% {
    transform: scale(1);
  }
}
</style>
