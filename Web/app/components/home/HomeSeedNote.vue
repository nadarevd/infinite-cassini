<script setup lang="ts">
import { MapPin, Pin } from '@lucide/vue'

/**
 * A seed's note and its replies, drawn as the seed sheet draws them rather
 * than cropped from a screenshot. The content is the app's demo world
 * (MockFixtures.swift): Meadow's curated Harvest Moon seed, its note, and
 * comment templates from Marcus, Dee and Jules.
 *
 * The replies arrive one by one on the parent's --loop clock; the parent
 * section decides whether it runs (useSceneLoop) and freezes it for reduced
 * motion, when every reply shows.
 */
const replies = [
  { name: 'Marcus', handle: 'northyorkbeats', age: '5h', text: 'Picked this up on my lunch walk — instant add.' },
  { name: 'Dee', handle: 'scarboroughsounds', age: '3h', text: 'Been sleeping on this artist, thanks for the wake-up.' },
  { name: 'Jules', handle: 'patiowave', age: '1h', text: 'This block just got 10x better.' },
]
</script>

<template>
  <figure class="seed-note" aria-label="Example seed in Meadow: Harvest Moon by Neil Young, planted by Meadow with the note “Our pick for this corner. Welcome to Meadow.” and replies from three people who found it.">
    <header class="song">
      <img src="/images/app/scene/harvest-moon.webp" alt="" width="240" height="240" loading="lazy" />
      <div>
        <strong>Harvest Moon</strong>
        <span>Neil Young</span>
        <small><MapPin :size="12" /> 126 m · 22 pickups</small>
      </div>
    </header>

    <div class="pinned">
      <span class="avatar">♪</span>
      <div>
        <p class="meta"><Pin :size="11" /> Pinned · Meadow</p>
        <p>Our pick for this corner. Welcome to Meadow.</p>
      </div>
    </div>

    <ol class="replies">
      <li v-for="(reply, index) in replies" :key="reply.handle" :style="{ '--i': index }">
        <span class="avatar">{{ reply.name[0] }}</span>
        <div>
          <p class="meta"><b>{{ reply.name }}</b> @{{ reply.handle }} <i>{{ reply.age }}</i></p>
          <p>{{ reply.text }}</p>
        </div>
      </li>
    </ol>
  </figure>
</template>

<style scoped>
.seed-note {
  margin: 0;
  width: 100%;
  max-width: 360px;
  padding: 18px;
  border-radius: 26px;
  color: #fff;
  /* The sheet tints itself from the artwork; Harvest Moon is near black. */
  background: linear-gradient(160deg, #2b3a2f 0%, #18221b 60%, #121814 100%);
  box-shadow: 0 0 0 1px #ffffff14 inset, 0 24px 48px #00000059;
  display: grid;
  gap: 14px;
  font-family: -apple-system, BlinkMacSystemFont, 'Inter', sans-serif;
}
.song { display: flex; gap: 12px; align-items: center; }
.song img { width: 64px; height: 64px; border-radius: 10px; object-fit: cover; }
.song div { display: grid; gap: 1px; min-width: 0; }
.song strong { font-size: 17px; font-weight: 600; }
.song span { font-size: 15px; color: #ebebf599; }
.song small { display: inline-flex; align-items: center; gap: 4px; margin-top: 3px; font-size: 12px; color: #ebebf599; }

.pinned, .replies li { display: grid; grid-template-columns: 28px 1fr; gap: 10px; align-items: start; }
.pinned { padding: 12px; border-radius: 16px; background: #ffffff12; }
.avatar { width: 28px; height: 28px; border-radius: 50%; display: grid; place-items: center; background: #3a3a3c; font-size: 13px; font-weight: 600; color: #ffffffcc; }
.pinned .avatar { background: #34c759; color: #06210f; }
p { margin: 0; font-size: 14px; line-height: 1.4; }
.meta { display: flex; align-items: center; gap: 5px; font-size: 12px; color: #ebebf599; margin-bottom: 2px; }
.meta b { color: #fff; font-weight: 600; font-size: 13px; }
.meta i { margin-left: auto; font-style: normal; }

.replies { list-style: none; margin: 0; padding: 0 12px; display: grid; gap: 12px; }
/* Replies arrive at 12%, 28% and 44% of the loop and clear together at 88%. */
.replies li { animation: var(--loop, 9s) cubic-bezier(0.23, 1, 0.32, 1) infinite both; animation-play-state: var(--play, paused); }
.replies li:nth-child(1) { animation-name: arrive-1; }
.replies li:nth-child(2) { animation-name: arrive-2; }
.replies li:nth-child(3) { animation-name: arrive-3; }
@keyframes arrive-1 { 0%, 12% { opacity: 0; transform: translateY(10px); } 16%, 86% { opacity: 1; transform: none; } 92%, 100% { opacity: 0; } }
@keyframes arrive-2 { 0%, 28% { opacity: 0; transform: translateY(10px); } 32%, 86% { opacity: 1; transform: none; } 92%, 100% { opacity: 0; } }
@keyframes arrive-3 { 0%, 44% { opacity: 0; transform: translateY(10px); } 48%, 86% { opacity: 1; transform: none; } 92%, 100% { opacity: 0; } }
</style>
