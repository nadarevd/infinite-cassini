<script setup lang="ts">
import { Heart } from "@lucide/vue";

/**
 * "A note comes with it."
 *
 * The loop: the card lands, then somebody's message types itself out under the
 * song. The typing is a width animation in `steps()`, which is why the string
 * and the step count have to stay in sync — see NOTE below.
 */

// 32 characters — keep --note-chars in sync so the reveal steps per letter.
const note = "played this on repeat all summer";
</script>

<template>
  <div class="stage">
    <div class="card">
      <div class="song">
        <img src="/images/volumealpha.jpg" alt="" width="42" height="42" loading="lazy" />
        <span class="song-text">
          <b>Sweden</b>
          <i>C418</i>
        </span>
        <Heart :size="13" class="heart" />
      </div>

      <div class="note">
        <p class="note-text">
          <span class="note-body">{{ note }}</span>
          <span class="caret" />
        </p>
      </div>
      <p class="by">— left by Maya, 2 days ago</p>
    </div>
  </div>
</template>

<style scoped>
.card {
  position: absolute;
  inset: 56px 30px;
  padding: 16px;
  border-radius: 18px;
  background: #fff;
  box-shadow: 0 10px 26px #1d2c2314, inset 0 0 0 1px #1d2c230d;
  animation: card-in var(--loop) cubic-bezier(0.23, 1, 0.32, 1) infinite;
}

@keyframes card-in {
  0% { opacity: 0; transform: translateY(10px) scale(0.97); }
  10%, 92% { opacity: 1; transform: none; }
  100% { opacity: 0; transform: translateY(-6px) scale(0.98); }
}

.song {
  display: flex;
  align-items: center;
  gap: 10px;
}

.song img {
  width: 42px;
  height: 42px;
  border-radius: 10px;
  object-fit: cover;
  flex-shrink: 0;
}

.song-text {
  display: flex;
  flex-direction: column;
  gap: 2px;
  min-width: 0;
}

.song-text b {
  font-size: 12px;
  font-weight: 600;
  color: #22331f;
}

.song-text i {
  font-style: normal;
  font-size: 10px;
  color: #7b8878;
}

.heart {
  margin-left: auto;
  color: #e0768f;
  flex-shrink: 0;
}

.note {
  display: inline-block;
  max-width: 100%;
  margin-top: 13px;
  padding: 10px 12px;
  border-radius: 12px 12px 12px 3px;
  background: #eef5ec;
}

/*
 * The typing effect.
 *
 * The line keeps its natural width and the text is revealed by clipping from
 * the right; the caret is a separate bar walking `left` from 0% to 100%. Both
 * are percentages of the same element, on the same `steps()` clock, so the
 * caret sits exactly on the clipping edge no matter how wide the font renders.
 *
 * An earlier version animated `width` in `ch`, which is the advance of "0" —
 * wider than the average lowercase letter — so the box finished noticeably
 * wider than the sentence and left the caret stranded in white space.
 */
.note-text {
  --note-chars: 32;
  position: relative;
  display: inline-block;
  margin: 0;
  white-space: nowrap;
  font-size: 11px;
  line-height: 1.5;
  color: #35513a;
}

.note-body {
  display: inline-block;
  clip-path: inset(0 100% 0 0);
  animation: type var(--loop) steps(var(--note-chars), end) infinite;
}

@keyframes type {
  0%, 18% { clip-path: inset(0 100% 0 0); }
  62%, 100% { clip-path: inset(0 0 0 0); }
}

.caret {
  position: absolute;
  top: 1px;
  bottom: 1px;
  left: 0;
  width: 1.5px;
  background: #389e4b;
  animation:
    walk var(--loop) steps(var(--note-chars), end) infinite,
    blink 0.8s steps(2, end) infinite;
}

@keyframes walk {
  0%, 18% { left: 0; }
  62%, 100% { left: 100%; }
}

@keyframes blink {
  0%, 50% { opacity: 1; }
  50.01%, 100% { opacity: 0; }
}

.by {
  margin: 10px 0 0;
  font-size: 9px;
  color: #8a9687;
}
</style>
