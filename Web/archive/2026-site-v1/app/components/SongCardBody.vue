<script setup lang="ts">
import { Heart, MapPin, MessageCircle, Sprout } from "@lucide/vue";

defineProps<{
  song: {
    title: string;
    artist: string;
    album: string;
    art: string;
    location: string;
    person: string;
    note: string;
    likes: number;
    comments: number;
    distance: string;
  };
  index: number;
  total: number;
  liked: boolean;
}>();
defineEmits<{ toggleLike: [] }>();
</script>

<template>
  <div
    class="song-body"
    role="group"
    aria-roledescription="slide"
    :aria-label="`${index + 1} of ${total}: ${song.title} by ${song.artist}`"
  >
    <div class="song-place">
      <span><Sprout :size="15" /> Planted by {{ song.person }}</span
      ><span>{{ song.distance }} away</span>
    </div>
    <div class="song-record">
      <img
        :src="`/images/${song.art}.webp`"
        :alt="`${song.album} album artwork`"
        width="112"
        height="112"
        draggable="false"
      />
      <div>
        <span class="song-category">A little discovery</span>
        <h3>{{ song.title }}</h3>
        <p>{{ song.artist }}</p>
        <span class="song-album">{{ song.album }}</span>
      </div>
    </div>
    <p class="song-note">{{ song.note }}</p>
    <div class="song-location">
      <MapPin :size="14" /><span>{{ song.location }}, Toronto</span>
    </div>
    <div class="song-social">
      <button
        :aria-label="`Like ${song.title} example`"
        :aria-pressed="liked"
        @click="$emit('toggleLike')"
      >
        <Heart :size="17" :fill="liked ? 'currentColor' : 'none'" />{{
          song.likes + (liked ? 1 : 0)
        }}</button
      ><span :aria-label="`${song.comments} example comments`"
        ><MessageCircle :size="17" />{{ song.comments }}</span
      >
    </div>
  </div>
</template>

<style scoped>
/* The glass container sets `font: 500 20px/1 system-ui` on its content
   wrapper, so the card has to restate its own typography rather than
   inherit it. */
.song-body {
  box-sizing: border-box;
  width: var(--card-width);
  height: var(--card-height);
  padding: 22px 24px 0;
  font: 400 13px/1.5 "Inter", sans-serif;
  color: #f6faf7;
  text-align: left;
}
.song-place,
.song-place span,
.song-location,
.song-social,
.song-social > span,
.song-social button {
  display: flex;
  align-items: center;
  gap: 7px;
}
.song-place {
  justify-content: space-between;
  font-size: 10px;
  color: #d2ded6;
  margin-bottom: 18px;
}
.song-place svg,
.song-location svg {
  color: #9fe0ab;
}
.song-record {
  display: grid;
  grid-template-columns: 100px minmax(0, 1fr);
  gap: 18px;
  align-items: center;
}
.song-record img {
  width: 100px;
  height: 100px;
  border-radius: 5px;
  object-fit: cover;
  box-shadow: 0 5px 15px #00000040;
}
.song-category {
  font-size: 9px;
  color: #9fe0ab;
}
.song-record h3 {
  margin: 8px 0 5px;
  font-size: 24px;
  line-height: 1.15;
  font-weight: 500;
}
.song-record p {
  font-size: 13px;
  margin: 0 0 6px;
}
.song-album {
  color: #c4d0c8;
  font-size: 10px;
}
.song-note {
  font-size: 12px;
  line-height: 1.6;
  margin: 18px 0 10px;
  height: 38px;
}
.song-location {
  color: #c8d4cb;
  font-size: 10px;
}
.song-social {
  border-top: 1px solid #ffffff2e;
  margin-top: 15px;
  height: 43px;
  gap: 20px;
  font-size: 11px;
  color: #c8d4cb;
}
.song-social button {
  background: none;
  border: 0;
  padding: 8px 0;
  min-width: 44px;
  color: inherit;
  font: inherit;
  font-size: 11px;
  cursor: pointer;
}
.song-social button[aria-pressed="true"] {
  color: #ff97a6;
}
@media (max-width: 600px) {
  .song-body {
    padding: 20px 18px 0;
  }
  .song-record {
    grid-template-columns: 80px minmax(0, 1fr);
    gap: 14px;
  }
  .song-record img {
    width: 80px;
    height: 80px;
  }
  .song-record h3 {
    font-size: 21px;
  }
  .song-note {
    margin-top: 20px;
    height: 40px;
  }
  .song-social {
    gap: 12px;
  }
  .song-place {
    font-size: 9px;
  }
}
</style>
