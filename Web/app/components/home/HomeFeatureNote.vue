<script setup lang="ts">
import { Check, Heart, Sprout } from "@lucide/vue";

/**
 * "Read the note left with it."
 *
 * The loop: the card lands, somebody's message types itself out under the song,
 * and then a hand comes in and plants it. The button takes the press, goes
 * down, and comes back up as "Planted".
 *
 * The press is the part worth having. Typing alone showed that a seed carries a
 * note but never showed what you do with one; the button turns the scene into
 * the actual gesture, and because the tap lands on a real control that visibly
 * depresses, it reads as the app rather than as an illustration of it.
 *
 * The typing is a clip animation in `steps()`, which is why the string and the
 * step count have to stay in sync. See NOTE below. Everything holds its
 * finished state from ~66% so reduced motion's freeze frame at 70% is a
 * planted seed rather than a half-typed sentence. See HomeFeatureTile.
 */

// 32 characters — keep --note-chars in sync so the reveal steps per letter.
const note = "played this on repeat all summer";
</script>

<template>
  <div class="stage">
    <div class="card">
      <div class="song">
        <img src="/images/volumealpha.webp" alt="" width="42" height="42" loading="lazy" />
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
      <p class="by">Left by Maya, 2 days ago</p>

      <!--
        The button, and the hand that presses it.

        Two labels stacked in one box rather than a swap: the button keeps the
        width of the longer word either way, so it cannot resize under the
        finger mid-press.
      -->
      <div class="plant-row">
        <span class="plant">
          <span class="plant-label plant-idle"><Sprout :size="13" /> Plant</span>
          <span class="plant-label plant-done"><Check :size="13" :stroke-width="3" /> Planted</span>
        </span>
        <span class="tap" aria-hidden="true">
          <span class="tap-ripple" />
          <span class="tap-dot" />
        </span>
      </div>
    </div>
  </div>
</template>

<style scoped>
.card {
  position: absolute;
  inset: 40px 26px;
  padding: 15px;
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
  margin-top: 12px;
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
  0%, 12% { clip-path: inset(0 100% 0 0); }
  48%, 100% { clip-path: inset(0 0 0 0); }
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
  0%, 12% { left: 0; }
  48%, 100% { left: 100%; }
}

@keyframes blink {
  0%, 50% { opacity: 1; }
  50.01%, 100% { opacity: 0; }
}

.by {
  margin: 9px 0 0;
  font-size: 9px;
  color: #8a9687;
}

.plant-row {
  position: relative;
  margin-top: 12px;
}

/*
 * The button.
 *
 * `translateY` plus a tighter shadow for the down state rather than a scale:
 * scaling a pill with 11px type inside it makes the label visibly blur for the
 * two frames it is down, which is exactly when you are looking at it.
 */
.plant {
  position: relative;
  display: grid;
  place-items: center;
  height: 30px;
  border-radius: 999px;
  background: #389e4b;
  color: #fff;
  box-shadow: 0 3px 8px #389e4b40;
  animation: press var(--loop) cubic-bezier(0.34, 1.3, 0.5, 1) infinite;
}

@keyframes press {
  0%, 52% { transform: none; background: #389e4b; box-shadow: 0 3px 8px #389e4b40; }
  /* Down, and held down for a beat. An instant rebound reads as a glitch
     rather than as a press. */
  58%, 62% { transform: translateY(2px); background: #2b7d3b; box-shadow: 0 1px 3px #389e4b30; }
  68%, 100% { transform: none; background: #389e4b; box-shadow: 0 3px 8px #389e4b40; }
}

/* Both labels occupy the same cell, so the pill is as wide as "Planted" from
   the first frame and nothing shifts when the word changes. */
.plant-label {
  grid-area: 1 / 1;
  display: flex;
  align-items: center;
  gap: 5px;
  font-size: 11px;
  font-weight: 600;
  line-height: 1;
}

.plant-idle { animation: label-out var(--loop) ease-out infinite; }
.plant-done { opacity: 0; animation: label-in var(--loop) ease-out infinite; }

@keyframes label-out {
  0%, 60% { opacity: 1; }
  64%, 100% { opacity: 0; }
}

@keyframes label-in {
  0%, 60% { opacity: 0; transform: scale(0.85); }
  66%, 92% { opacity: 1; transform: none; }
  100% { opacity: 0; transform: none; }
}

/*
 * The finger.
 *
 * Comes in from below and to the right, the direction a thumb actually
 * arrives from on a phone, lands on the button, and leaves once the label has
 * changed. It is `pointer-events: none` decoration; the card is not a control.
 */
.tap {
  position: absolute;
  left: 50%;
  top: 50%;
  width: 0;
  height: 0;
  pointer-events: none;
  animation: tap-move var(--loop) cubic-bezier(0.3, 0.9, 0.4, 1) infinite;
}

@keyframes tap-move {
  0%, 40% { opacity: 0; transform: translate(46px, 34px); }
  50% { opacity: 1; transform: translate(10px, 8px); }
  56%, 72% { opacity: 1; transform: translate(0, 0); }
  84%, 100% { opacity: 0; transform: translate(26px, 26px); }
}

.tap-dot {
  position: absolute;
  left: -9px;
  top: -9px;
  width: 18px;
  height: 18px;
  border-radius: 50%;
  background: rgb(29 44 35 / 0.28);
  box-shadow: inset 0 0 0 1.5px rgb(255 255 255 / 0.6);
}

.tap-ripple {
  position: absolute;
  left: -13px;
  top: -13px;
  width: 26px;
  height: 26px;
  border-radius: 50%;
  border: 2px solid #fff;
  opacity: 0;
  animation: ripple var(--loop) ease-out infinite;
}

@keyframes ripple {
  0%, 56% { opacity: 0; transform: scale(0.4); }
  60% { opacity: 0.9; }
  74%, 100% { opacity: 0; transform: scale(1.9); }
}
</style>
