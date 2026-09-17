<script setup lang="ts">
import { Heart, Repeat2 } from "@lucide/vue";

/**
 * "The meadow answers back."
 *
 * The fourth scene, written to pair with the community-feed screenshot in the
 * app tour. The loop: two posts land in turn, then the like on the first one
 * fills and its count ticks up — the smallest honest picture of "other people
 * are already here", which is the one thing the other three scenes never show.
 *
 * Same contract as its siblings: pure CSS on the shared `--loop` clock, every
 * timeline holding its finished state from ~66% so the reduced-motion freeze
 * frame at 70% is a full scene rather than an empty one.
 */
const posts = [
  { key: "a", who: "Riya", handle: "@torontomusiclover", art: "sos", title: "Kill Bill", artist: "SZA" },
  { key: "b", who: "Jules", handle: "@patiowave", art: "pinkwhite", title: "Pink + White", artist: "Frank Ocean" },
];
</script>

<template>
  <div class="stage">
    <div v-for="post in posts" :key="post.key" class="post" :class="`post-${post.key}`">
      <div class="who">
        <span class="avatar" />
        <b>{{ post.who }}</b>
        <i>{{ post.handle }}</i>
      </div>
      <p class="did">planted a seed nearby</p>
      <div class="song">
        <img :src="`/images/${post.art}.jpg`" alt="" width="34" height="34" loading="lazy" />
        <span class="song-text">
          <b>{{ post.title }}</b>
          <i>{{ post.artist }}</i>
        </span>
      </div>
      <div class="actions">
        <Repeat2 :size="13" />
        <span class="like">
          <Heart :size="13" class="heart-outline" />
          <Heart :size="13" class="heart-filled" />
        </span>
        <!-- Two stacked counts, one sliding out as the other slides in: a
             number that changes in place reads as a correction, not a gain. -->
        <span class="count">
          <em class="count-before">7</em>
          <em class="count-after">8</em>
        </span>
      </div>
    </div>
  </div>
</template>

<style scoped>
.post {
  position: absolute;
  left: 22px;
  right: 22px;
  padding: 11px 12px;
  border-radius: 16px;
  background: #fff;
  box-shadow: 0 10px 26px #1d2c2314, inset 0 0 0 1px #1d2c230d;
  opacity: 0;
}

.post-a { top: 22px; animation: post-in var(--loop) cubic-bezier(0.23, 1, 0.32, 1) infinite; }
.post-b { top: 164px; animation: post-in-late var(--loop) cubic-bezier(0.23, 1, 0.32, 1) infinite; }

@keyframes post-in {
  0%, 6% { opacity: 0; transform: translateY(10px) scale(0.97); }
  18%, 92% { opacity: 1; transform: none; }
  100% { opacity: 0; transform: translateY(-6px) scale(0.98); }
}

@keyframes post-in-late {
  0%, 26% { opacity: 0; transform: translateY(10px) scale(0.97); }
  38%, 92% { opacity: 1; transform: none; }
  100% { opacity: 0; transform: translateY(-6px) scale(0.98); }
}

.who {
  display: flex;
  align-items: center;
  gap: 7px;
  min-width: 0;
}

.avatar {
  width: 20px;
  height: 20px;
  border-radius: 50%;
  background: linear-gradient(140deg, #cfe8cf, #8fc39a);
  flex-shrink: 0;
}

.who b {
  font-size: 12px;
  font-weight: 600;
  color: #22331f;
}

.who i {
  font-style: normal;
  font-size: 11px;
  color: #98a399;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.did {
  margin: 5px 0 8px;
  font-size: 11px;
  color: #7b8878;
}

.song {
  display: flex;
  align-items: center;
  gap: 9px;
  padding: 8px;
  border-radius: 11px;
  background: #f4f7f1;
}

.song img {
  width: 34px;
  height: 34px;
  border-radius: 8px;
  object-fit: cover;
  flex-shrink: 0;
}

.song-text {
  display: flex;
  flex-direction: column;
  gap: 1px;
  min-width: 0;
}

.song-text b {
  font-size: 12px;
  font-weight: 600;
  color: #22331f;
}

.song-text i {
  font-style: normal;
  font-size: 10.5px;
  color: #7b8878;
}

.actions {
  display: flex;
  align-items: center;
  gap: 14px;
  margin-top: 10px;
  color: #a7b0a6;
}

/* The like: an outline heart with a filled one fading in over it, so the fill
   grows out of the same shape instead of swapping to a different glyph. */
.like {
  position: relative;
  display: inline-flex;
}

.post-a .heart-filled {
  position: absolute;
  inset: 0;
  color: var(--primary);
  opacity: 0;
  animation: heart-fill var(--loop) cubic-bezier(0.23, 1, 0.32, 1) infinite;
}

.post-b .heart-filled { display: none; }

@keyframes heart-fill {
  0%, 56% { opacity: 0; transform: scale(0.7); }
  62%, 92% { opacity: 1; transform: scale(1); }
  100% { opacity: 0; transform: scale(1); }
}

.count {
  position: relative;
  display: inline-block;
  width: 10px;
  height: 14px;
  font-size: 11.5px;
  font-weight: 600;
}

.count em {
  position: absolute;
  inset: 0;
  font-style: normal;
}

.post-b .count-after { display: none; }

.post-a .count-before { animation: count-out var(--loop) ease-out infinite; }
.post-a .count-after { opacity: 0; color: var(--primary); animation: count-in var(--loop) ease-out infinite; }

@keyframes count-out {
  0%, 56% { opacity: 1; transform: none; }
  62%, 100% { opacity: 0; transform: translateY(-7px); }
}

@keyframes count-in {
  0%, 56% { opacity: 0; transform: translateY(7px); }
  62%, 92% { opacity: 1; transform: none; }
  100% { opacity: 0; transform: none; }
}
</style>
