<script setup lang="ts">
/**
 * The auto-collect Lock Screen card, drawn to its Figma frame
 * (Meadow/External, "A · Collecting dark", 378×138, 24pt corners, #1C1C1E):
 * the last three covers stacked, the newest song, the time left, a progress
 * line with the count, and Stop. Every length below is that frame's points,
 * multiplied by --s so the card can be drawn at any size.
 *
 * Text, not an image, so it stays sharp and reads to a screen reader as the
 * example it is.
 */
withDefaults(defineProps<{ scale?: number }>(), { scale: 1 });
</script>

<template>
  <figure class="live-activity" :style="{ '--s': scale }" aria-label="Example Lock Screen card during auto-collect: Pink + White by Frank Ocean just picked up, 12 seeds collected, 42 minutes left">
    <div class="la-top">
      <div class="la-stack" aria-hidden="true">
        <img src="/images/nightjob.webp" alt="" width="50" height="50" />
        <img src="/images/sos.webp" alt="" width="50" height="50" />
        <img src="/images/pinkwhite.webp" alt="" width="50" height="50" />
      </div>
      <div class="la-song">
        <strong>Pink + White</strong>
        <span>Frank Ocean</span>
      </div>
      <div class="la-time">
        <strong>42:10</strong>
        <span>left</span>
      </div>
    </div>
    <div class="la-bottom">
      <div class="la-progress">
        <div class="la-track"><i /></div>
        <span>12 seeds &nbsp;·&nbsp; Ends 10:23 AM</span>
      </div>
      <span class="la-stop">Stop</span>
    </div>
  </figure>
</template>

<style scoped>
.live-activity {
  --u: calc(1px * var(--s));
  margin: 0;
  width: calc(378 * var(--u));
  max-width: 100%;
  padding: calc(14 * var(--u));
  border-radius: calc(24 * var(--u));
  background: #1c1c1e;
  color: #fff;
  display: grid;
  gap: calc(14 * var(--u));
  font-family: -apple-system, BlinkMacSystemFont, 'Inter', sans-serif;
  box-shadow: 0 calc(18 * var(--u)) calc(40 * var(--u)) #00000038;
}
.la-top {
  display: grid;
  grid-template-columns: calc(90 * var(--u)) 1fr auto;
  gap: calc(14 * var(--u));
  align-items: start;
  min-height: calc(64 * var(--u));
}
.la-stack {
  position: relative;
  height: calc(64 * var(--u));
}
.la-stack img {
  position: absolute;
  width: calc(50 * var(--u));
  height: calc(50 * var(--u));
  border-radius: calc(8 * var(--u));
  object-fit: cover;
  box-shadow: 0 0 0 calc(1.5 * var(--u)) #1c1c1e;
}
.la-stack img:nth-child(1) { left: calc(-6 * var(--u)); top: calc(14 * var(--u)); transform: rotate(-8deg); }
.la-stack img:nth-child(2) { left: calc(14 * var(--u)); top: calc(8 * var(--u)); transform: rotate(-3deg); }
.la-stack img:nth-child(3) { left: calc(36 * var(--u)); top: calc(5 * var(--u)); }
.la-song {
  display: grid;
  gap: calc(2 * var(--u));
  padding-top: calc(12 * var(--u));
  min-width: 0;
}
.la-song strong {
  font-size: calc(17 * var(--u));
  font-weight: 600;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}
.la-song span,
.la-time span,
.la-progress span {
  color: #98989f;
}
.la-song span { font-size: calc(15 * var(--u)); }
.la-time {
  display: grid;
  justify-items: end;
  padding-top: calc(12 * var(--u));
}
.la-time strong {
  font-size: calc(22 * var(--u));
  font-weight: 600;
  font-variant-numeric: tabular-nums;
  line-height: 1.15;
}
.la-time span { font-size: calc(13 * var(--u)); }
.la-bottom {
  display: flex;
  align-items: center;
  gap: calc(14 * var(--u));
  min-height: calc(32 * var(--u));
}
.la-progress {
  flex: 1;
  display: grid;
  gap: calc(7 * var(--u));
  font-size: calc(13 * var(--u));
}
.la-track {
  height: calc(4 * var(--u));
  border-radius: calc(2 * var(--u));
  background: #3a3a3c;
  overflow: hidden;
}
.la-track i {
  display: block;
  width: 30%;
  height: 100%;
  background: #42c77a;
  border-radius: inherit;
}
.la-stop {
  padding: calc(7 * var(--u)) calc(14 * var(--u));
  border-radius: 999px;
  background: #2c2c2e;
  font-size: calc(15 * var(--u));
  font-weight: 600;
}
</style>
