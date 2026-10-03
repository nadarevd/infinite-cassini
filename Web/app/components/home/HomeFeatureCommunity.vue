<script setup lang="ts">
import { Heart, Repeat2 } from "@lucide/vue";

/**
 * "See what people plant nearby."
 *
 * A feed being scrolled, not a list being built.
 *
 * Two earlier versions got this wrong in the same way. Both animated the posts
 * themselves, so the scene read as cards stacking up one by one, which is what
 * an empty feed filling in looks like rather than what a busy one looks like.
 * The claim is that other people are already out there, and a feed that starts
 * empty every few seconds argues the opposite.
 *
 * So nothing here lands. The post list is rendered twice and the whole column
 * slides upward at a constant rate; when it has travelled exactly half its own
 * height the second copy is sitting where the first began, and the loop
 * restarts on an identical frame. The seam is invisible and the feed has no
 * beginning or end, which is the point.
 *
 * The exact-half trick only works if every item contributes the same amount of
 * height, so the gutter is `margin-bottom` on each post rather than a `gap` on
 * the column: a `gap` puts one fewer space than there are posts, and the two
 * copies drift apart by that one gap per cycle.
 */
const posts = [
  { key: "a", who: "Riya", handle: "@torontomusiclover", art: "sos", title: "Kill Bill", artist: "SZA", did: "planted a seed nearby", likes: 7 },
  { key: "b", who: "Jules", handle: "@patiowave", art: "pinkwhite", title: "Pink + White", artist: "Frank Ocean", did: "planted a seed nearby", likes: 12 },
  { key: "c", who: "Sam", handle: "@nightbus", art: "seaofcloud", title: "Sea of Cloud", artist: "Tycho", did: "picked one up in the park", likes: 4 },
  { key: "d", who: "Nour", handle: "@westendwalks", art: "lovemaze", title: "Love Maze", artist: "BTS", did: "planted a seed nearby", likes: 9 },
];

/** Rendered twice, so the column can loop on itself. The copy index only
 *  exists to key the duplicates apart; the two copies are otherwise identical,
 *  which is what keeps the seam invisible. */
const reel = [...posts.map((post) => ({ post, copy: 0 })), ...posts.map((post) => ({ post, copy: 1 }))];
</script>

<template>
  <div class="stage">
    <div class="feed">
      <div class="column">
        <article
          v-for="{ post, copy } in reel"
          :key="`${copy}-${post.key}`"
          class="post"
          :class="`post-${post.key}`"
        >
          <div class="who">
            <span class="avatar" :class="`avatar-${post.key}`" />
            <b>{{ post.who }}</b>
            <i>{{ post.handle }}</i>
          </div>
          <p class="did">{{ post.did }}</p>
          <div class="song">
            <img :src="`/images/${post.art}.webp`" alt="" width="32" height="32" loading="lazy" />
            <span class="song-text">
              <b>{{ post.title }}</b>
              <i>{{ post.artist }}</i>
            </span>
          </div>
          <div class="actions">
            <Repeat2 :size="12" />
            <span class="like">
              <Heart :size="12" class="heart-outline" />
              <Heart :size="12" class="heart-filled" />
            </span>
            <!-- Two stacked counts, one sliding out as the other slides in: a
                 number that changes in place reads as a correction, not a gain. -->
            <span class="count">
              <em class="count-before">{{ post.likes }}</em>
              <em class="count-after">{{ post.likes + 1 }}</em>
            </span>
          </div>
        </article>
      </div>
    </div>
  </div>
</template>

<style scoped>
.feed {
  position: absolute;
  inset: 0;
  overflow: hidden;
  /*
   * Posts arrive and leave through a soft edge rather than a cut. The feed
   * continues past the tile in both directions, and a card sliced off mid-row
   * by a hard boundary reads as a rendering bug.
   *
   * A mask, not a pair of gradient overlays: the tile's backdrop is a photo, so
   * an overlay would have to guess a flat colour to fade into and would sit as
   * a visible band across it.
   */
  mask-image: linear-gradient(transparent, #000 18%, #000 84%, transparent);
}

/*
 * Constant speed, no easing: someone scrolling a feed with their thumb does
 * not accelerate into it and decelerate out of it four times a minute.
 *
 * Slower than the shared clock because the other three scenes are single
 * gestures and this one is continuous travel. The tile freezes reduced motion
 * at 70% of `--loop`, which lands somewhere in the middle of this scroll: not
 * the frame it was tuned for, but any frame of this scene is a full feed, so
 * there is nothing to hold still for.
 */
.column {
  position: absolute;
  inset: 0 14px auto;
  animation: reel calc(var(--loop) * 2.2) linear infinite;
}

@keyframes reel {
  to { transform: translateY(-50%); }
}

.post {
  /* The gutter, as margin rather than gap. See the note at the top of the
     file: the loop is exactly half the column's height, and only a margin puts
     the same amount of space after every post including the last. */
  margin-bottom: 11px;
  padding: 11px 12px;
  border-radius: 15px;
  background: #fff;
  box-shadow: 0 8px 20px #1d2c2312, inset 0 0 0 1px #1d2c230d;
}

.who {
  display: flex;
  align-items: center;
  gap: 6px;
  min-width: 0;
}

.avatar {
  width: 18px;
  height: 18px;
  border-radius: 50%;
  background: linear-gradient(140deg, #cfe8cf, #8fc39a);
  flex-shrink: 0;
}

/* Four people, four faces. One gradient on all of them read as a single
   account posting over and over, which is the opposite of the claim. */
.avatar-b { background: linear-gradient(140deg, #e3d6f0, #b294d6); }
.avatar-c { background: linear-gradient(140deg, #f6dfc3, #e0a869); }
.avatar-d { background: linear-gradient(140deg, #cfe0f2, #7fa8d4); }

.who b {
  font-size: 11px;
  font-weight: 600;
  color: #22331f;
}

.who i {
  font-style: normal;
  font-size: 10px;
  color: #98a399;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.did {
  margin: 4px 0 7px;
  font-size: 10px;
  color: #7b8878;
}

.song {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 7px;
  border-radius: 10px;
  background: #f4f7f1;
}

.song img {
  width: 32px;
  height: 32px;
  border-radius: 7px;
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
  font-size: 11px;
  font-weight: 600;
  color: #22331f;
}

.song-text i {
  font-style: normal;
  font-size: 10px;
  color: #7b8878;
}

.actions {
  display: flex;
  align-items: center;
  gap: 13px;
  margin-top: 9px;
  color: #a7b0a6;
}

/*
 * One post takes a like as it goes past.
 *
 * Keyed off the post's own class, so both copies of Riya's post animate
 * identically. If only one copy liked, the seam would announce itself every
 * cycle. It runs on `--loop` rather than the slower scroll clock: a like is a
 * gesture, and it should take about as long as the gestures in the other three
 * scenes do.
 */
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

.post-b .heart-filled,
.post-c .heart-filled,
.post-d .heart-filled { display: none; }

@keyframes heart-fill {
  0%, 46% { opacity: 0; transform: scale(0.7); }
  54%, 94% { opacity: 1; transform: scale(1); }
  100% { opacity: 0; transform: scale(1); }
}

.count {
  position: relative;
  display: inline-block;
  width: 14px;
  height: 13px;
  font-size: 11px;
  font-weight: 600;
}

.count em {
  position: absolute;
  inset: 0;
  font-style: normal;
}

.post-b .count-after,
.post-c .count-after,
.post-d .count-after { display: none; }

.post-a .count-before { animation: count-out var(--loop) ease-out infinite; }
.post-a .count-after { opacity: 0; color: var(--primary); animation: count-in var(--loop) ease-out infinite; }

@keyframes count-out {
  0%, 46% { opacity: 1; transform: none; }
  54%, 100% { opacity: 0; transform: translateY(-7px); }
}

@keyframes count-in {
  0%, 46% { opacity: 0; transform: translateY(7px); }
  54%, 94% { opacity: 1; transform: none; }
  100% { opacity: 0; transform: none; }
}
</style>
