<script setup lang="ts">
import { ShoppingBasket } from "@lucide/vue";

/**
 * "Walk a little closer."
 *
 * The loop: a seed sits as an anonymous dot outside your radius, you walk, it
 * resolves into album art as the radius reaches it, the sheet opens, you
 * collect. It is the demo's central lesson with the interaction taken out.
 *
 * One clock, one set of percentages — every element below animates over the
 * same `--loop` and the keyframe stops are the storyboard:
 *
 *   0–08   still, seed unknown
 *   08–42  walking
 *   38     seed resolves
 *   46–62  sheet in, distance settles at 12 m
 *   62–74  collect pressed
 *   74–92  collected state holds
 *   92–100 reset
 */
</script>

<template>
  <div class="walk">
    <ProductSceneMap />

    <!-- The seed: a dot until the radius reaches it. -->
    <div class="seed">
      <span class="seed-unknown" />
      <span class="seed-art">
        <img src="/images/seaofcloud.webp" alt="" width="200" height="200" />
      </span>
      <span class="seed-stem" />
    </div>

    <!-- You, and the two radii. -->
    <div class="you">
      <span class="ring discovery" />
      <span class="ring collect" />
      <span class="dot" />
    </div>

    <div class="sheet">
      <span class="grabber" />
      <div class="sheet-head">
        <img src="/images/seaofcloud.webp" alt="" class="sheet-art" width="200" height="200" />
        <div>
          <p class="sheet-title">Sea of Cloud</p>
          <p class="sheet-artist">Nujabes</p>
        </div>
      </div>
      <div class="sheet-stats">
        <span><b>6</b>pickups</span>
        <span><b>312</b>likes</span>
        <span class="distance"><b>12 m</b>away</span>
      </div>
      <div class="sheet-action">
        <span class="collect-btn"><ShoppingBasket :size="15" /> Collect</span>
        <span class="collected">Collected</span>
      </div>
    </div>
  </div>
</template>

<style scoped>
.walk {
  position: absolute;
  inset: 0;
}

/* The seed ------------------------------------------------------------ */

.seed {
  position: absolute;
  top: 30%;
  left: 62%;
  display: grid;
  place-items: center;
  transform: translate(-50%, -100%);
}

.seed-unknown {
  grid-area: 1 / 1;
  width: 11px;
  height: 11px;
  border-radius: 50%;
  background: rgb(246 248 245 / 0.34);
  border: 1px solid rgb(246 248 245 / 0.5);
  animation: seed-unknown var(--loop) linear infinite;
}

.seed-art {
  grid-area: 1 / 1;
  display: block;
  width: 44px;
  height: 44px;
  border-radius: 50%;
  border: 3px solid var(--m-accent);
  overflow: hidden;
  transform: scale(0);
  animation: seed-art var(--loop) linear infinite;
}

.seed-art img {
  width: 100%;
  height: 100%;
  object-fit: cover;
}

.seed-stem {
  grid-area: 2 / 1;
  width: 3px;
  height: 8px;
  background: var(--m-accent);
  opacity: 0;
  animation: seed-art var(--loop) linear infinite;
}

@keyframes seed-unknown {
  0%,
  36% {
    opacity: 1;
    transform: scale(1);
  }
  40%,
  100% {
    opacity: 0;
    transform: scale(0.3);
  }
}

@keyframes seed-art {
  0%,
  36% {
    opacity: 0;
    transform: scale(0.2);
  }
  44%,
  92% {
    opacity: 1;
    transform: scale(1);
  }
  /* A beat of overshoot as it lands, then settle. */
  40% {
    opacity: 1;
    transform: scale(1.18);
  }
  100% {
    opacity: 0;
    transform: scale(0.2);
  }
}

/* You ----------------------------------------------------------------- */

.you {
  position: absolute;
  top: 58%;
  left: 20%;
  display: grid;
  place-items: center;
  animation: walk var(--loop) cubic-bezier(0.65, 0, 0.35, 1) infinite;
}

@keyframes walk {
  0%,
  8% {
    transform: translate(0, 0);
  }
  42%,
  100% {
    /* Stops short of the marker: standing on top of a seed hides it. */
    transform: translate(112px, -95px);
  }
}

.ring {
  position: absolute;
  border-radius: 50%;
}

.discovery {
  width: 230px;
  height: 230px;
  border: 1px solid rgb(63 217 104 / 0.32);
  background: rgb(63 217 104 / 0.035);
}

.collect {
  width: 40px;
  height: 40px;
  border: 1.5px solid rgb(63 217 104 / 0.85);
  background: rgb(63 217 104 / 0.16);
}

.dot {
  position: absolute;
  width: 15px;
  height: 15px;
  border-radius: 50%;
  background: #fff;
  border: 3px solid var(--m-accent);
  box-shadow: 0 2px 8px rgb(0 0 0 / 0.5);
}

/* The sheet ----------------------------------------------------------- */

.sheet {
  position: absolute;
  inset: auto 0 0;
  padding: 0 14px 18px;
  border-radius: 26px 26px 38px 38px;
  background: color-mix(in srgb, var(--m-paper) 82%, transparent);
  backdrop-filter: blur(20px) saturate(170%);
  border-top: 1px solid rgb(255 255 255 / 0.1);
  transform: translateY(100%);
  animation: sheet-in var(--loop) cubic-bezier(0.23, 1, 0.32, 1) infinite;
}

@keyframes sheet-in {
  0%,
  46% {
    transform: translateY(100%);
  }
  56%,
  92% {
    transform: translateY(0);
  }
  100% {
    transform: translateY(100%);
  }
}

.grabber {
  display: block;
  width: 34px;
  height: 4px;
  margin: 8px auto 12px;
  border-radius: 999px;
  background: rgb(246 248 245 / 0.3);
}

.sheet-head {
  display: flex;
  align-items: center;
  gap: 11px;
}

.sheet-art {
  width: 50px;
  height: 50px;
  border-radius: 11px;
  object-fit: cover;
}

.sheet-title {
  margin: 0;
  font-size: 17px;
  font-weight: 700;
  letter-spacing: -0.3px;
}

.sheet-artist {
  margin: 2px 0 0;
  font-size: 12px;
  color: var(--m-ink-2);
}

.sheet-stats {
  display: grid;
  grid-template-columns: repeat(3, 1fr);
  gap: 6px;
  margin-top: 12px;
}

.sheet-stats span {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 1px;
  padding: 8px 2px;
  border-radius: 12px;
  background: rgb(246 248 245 / 0.07);
  font-size: 9px;
  color: var(--m-ink-2);
}

.sheet-stats b {
  font-size: 14px;
  color: var(--m-ink);
  font-variant-numeric: tabular-nums;
}

.sheet-action {
  position: relative;
  height: 42px;
  margin-top: 11px;
}

.collect-btn,
.collected {
  position: absolute;
  inset: 0;
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 7px;
  border-radius: 13px;
  font-size: 14px;
  font-weight: 600;
}

.collect-btn {
  background: var(--m-accent);
  color: var(--m-on-accent);
  animation: collect-press var(--loop) cubic-bezier(0.23, 1, 0.32, 1) infinite;
}

.collected {
  background: rgb(63 217 104 / 0.1);
  border: 1px solid rgb(63 217 104 / 0.35);
  color: var(--m-accent);
  opacity: 0;
  animation: collected-in var(--loop) linear infinite;
}

@keyframes collect-press {
  0%,
  64% {
    transform: scale(1);
    opacity: 1;
  }
  /* The press itself. */
  68% {
    transform: scale(0.95);
    opacity: 1;
  }
  72%,
  100% {
    transform: scale(1);
    opacity: 0;
  }
}

@keyframes collected-in {
  0%,
  70% {
    opacity: 0;
  }
  74%,
  92% {
    opacity: 1;
  }
  100% {
    opacity: 0;
  }
}
</style>
