<script setup lang="ts">
import { Music2 } from "@lucide/vue";

/**
 * "Close enough to hear it."
 *
 * The loop: your radius sweeps outward, and when it reaches the near seed the
 * anonymous dot opens into the song. The two far dots stay shut for the whole
 * loop — that gap is the point of the scene, so it has to stay visible.
 */
</script>

<template>
  <div class="stage">
    <div class="map">
      <span class="ring ring-a" />
      <span class="ring ring-b" />
      <span class="you" />

      <span class="seed seed-far-a" />
      <span class="seed seed-far-b" />

      <span class="seed seed-near" />
      <span class="chip">
        <img src="/images/nightjob.jpg" alt="" width="26" height="26" loading="lazy" />
        <span class="chip-text">
          <b>Night Job</b>
          <i>Bas</i>
        </span>
        <Music2 :size="11" class="chip-icon" />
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

.seed-far-a { left: 30px; top: 46px; }
.seed-far-b { right: 38px; bottom: 52px; }

/* The near seed hands off to the chip: it fades as the chip lands, so there is
   never a moment with both, or with neither. */
.seed-near {
  left: 196px;
  top: 78px;
  background: #389e4b;
  animation: seed-open var(--loop) linear infinite;
}

@keyframes seed-open {
  0%, 36% { opacity: 1; transform: scale(1); }
  42%, 90% { opacity: 0; transform: scale(0.4); }
  96%, 100% { opacity: 1; transform: scale(1); }
}

.chip {
  position: absolute;
  left: 128px;
  top: 58px;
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
  animation: chip-in var(--loop) cubic-bezier(0.23, 1, 0.32, 1) infinite;
}

@keyframes chip-in {
  0%, 36% { opacity: 0; transform: translateY(8px) scale(0.9); }
  46%, 88% { opacity: 1; transform: none; }
  94%, 100% { opacity: 0; transform: translateY(-4px) scale(0.96); }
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
