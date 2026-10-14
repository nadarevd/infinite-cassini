<script setup lang="ts">
/**
 * Songs planted in Meadow, on a ring seen from the inside (after Lightswind's
 * 3D Image Ring), turning on its own.
 *
 * Ten covers sit on a cylinder, each rotateY'd to its slot and pushed out to
 * the radius, facing in. The camera stands inside the ring, so the cover
 * straight ahead is the furthest away and the ones at the sides curve toward
 * you; covers behind the camera face away and are hidden by
 * backface-visibility. The whole ring is moved toward the camera by --shift
 * so the nearest covers stay inside the perspective distance.
 *
 * The spin is CSS only. It runs while the ring is on screen (useSceneLoop),
 * pauses on hover or keyboard focus, and stands still for reduced motion.
 */
const songs = [
  { title: 'FAKE LOVE', artist: 'BTS', art: 'lovemaze' },
  { title: 'Night Job', artist: 'Bas feat. J. Cole', art: 'nightjob' },
  { title: 'Pink + White', artist: 'Frank Ocean', art: 'pinkwhite' },
  { title: 'Haggstrom', artist: 'C418', art: 'volumealpha' },
  { title: 'Sea of Cloud', artist: 'Nujabes', art: 'seaofcloud' },
  { title: 'Thank Me Later', artist: 'Drake', art: 'thankmelater' },
  { title: 'Crazy Form', artist: 'ATEEZ', art: 'crazyform' },
  { title: 'Iceman', artist: 'Drake', art: 'iceman' },
  { title: 'SOS', artist: 'SZA', art: 'sos' },
  { title: 'Death of Peace of Mind', artist: 'Bad Omens', art: 'deathofpeaceofmind' },
]
const step = 360 / songs.length
const { root, running, reduced } = useSceneLoop(0.2)
</script>

<template>
  <div ref="root" class="song-ring" :class="{ running, reduced }" role="region" aria-label="Songs planted in Meadow" tabindex="0">
    <div class="ring-stage">
      <ul class="ring">
        <li v-for="(song, index) in songs" :key="song.art" class="cover" :style="{ '--a': `${index * step}deg` }">
          <img :src="`/images/${song.art}.webp`" :alt="`${song.title} by ${song.artist}`" width="360" height="460"
            draggable="false" loading="lazy" decoding="async" />
        </li>
      </ul>
    </div>
  </div>
</template>

<style scoped>
.song-ring {
  --w: 300px;
  --h: 380px;
  /* Radius from the card width: ten cards and a small gap around the circle. */
  --r: 545px;
  --shift: 430px;
  --spin: 48s;
  position: relative;
  height: calc(var(--h) + 120px);
  margin-top: 40px;
  /* Full bleed, like the carousel it replaces. */
  width: 100vw;
  left: 50%;
  translate: -50% 0;
  overflow: hidden;
  outline: none;
}
.ring-stage {
  position: absolute;
  inset: 0;
  perspective: 1300px;
  perspective-origin: 50% 50%;
}
.ring {
  position: absolute;
  left: 50%;
  top: 50%;
  /* A point, not a box: a sized ring's own edges draw as hairlines once it
     is pushed toward the camera in 3D. The covers hang off its centre. */
  width: 0;
  height: 0;
  margin: 0;
  padding: 0;
  list-style: none;
  transform-style: preserve-3d;
  transform: translateZ(var(--shift)) rotateY(0deg);
  animation: spin var(--spin) linear infinite;
  animation-play-state: paused;
}
.running .ring { animation-play-state: running; }
.song-ring:hover .ring,
.song-ring:focus-within .ring { animation-play-state: paused; }
@keyframes spin {
  from { transform: translateZ(var(--shift)) rotateY(0deg); }
  to { transform: translateZ(var(--shift)) rotateY(-360deg); }
}
.cover {
  position: absolute;
  left: calc(var(--w) / -2);
  top: calc(var(--h) / -2);
  width: var(--w);
  height: var(--h);
  transform: rotateY(var(--a)) translateZ(calc(var(--r) * -1));
  backface-visibility: hidden;
  border-radius: 18px;
  overflow: hidden;
  box-shadow: 0 18px 40px #0e130f26;
}
.cover img { display: block; width: 100%; height: 100%; object-fit: cover; user-select: none; }
.reduced .ring { animation: none; }
.song-ring:focus-visible { outline: 2px solid var(--primary); outline-offset: -6px; }

@media (max-width: 767px) {
  .song-ring { --w: 180px; --h: 228px; --r: 330px; --shift: 250px; }
  .ring-stage { perspective: 800px; }
}
</style>
