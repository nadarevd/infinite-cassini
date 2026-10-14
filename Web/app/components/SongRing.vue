<script setup lang="ts">
/**
 * Songs planted in Meadow, on a ring seen from the inside (after Lightswind's
 * 3D Image Ring), turning on its own.
 *
 * Eighteen square covers sit on a cylinder, each rotateY'd to its slot and pushed out to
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
  { title: 'FAKE LOVE', artist: 'BTS', art: 'fake-love' },
  { title: 'Mr. Brightside', artist: 'The Killers', art: 'mr-brightside' },
  { title: 'Night Job', artist: 'Bas feat. J. Cole', art: 'night-job' },
  { title: 'Dreams', artist: 'Fleetwood Mac', art: 'dreams' },
  { title: 'Pink + White', artist: 'Frank Ocean', art: 'pink-white' },
  { title: 'Super Shy', artist: 'NewJeans', art: 'super-shy' },
  { title: 'Haggstrom', artist: 'C418', art: 'haggstrom' },
  { title: 'Essence', artist: 'Wizkid feat. Tems', art: 'essence' },
  { title: 'Sea of Cloud', artist: 'Nujabes', art: 'sea-of-cloud' },
  { title: 'Midnight City', artist: 'M83', art: 'midnight-city' },
  { title: 'Thank Me Later', artist: 'Drake', art: 'thank-me-later' },
  { title: 'Redbone', artist: 'Childish Gambino', art: 'redbone' },
  { title: 'Crazy Form', artist: 'ATEEZ', art: 'crazy-form' },
  { title: 'Harvest Moon', artist: 'Neil Young', art: 'harvest-moon' },
  { title: 'Iceman', artist: 'Drake', art: 'iceman' },
  { title: 'Passionfruit', artist: 'Drake', art: 'passionfruit' },
  { title: 'SOS', artist: 'SZA', art: 'sos' },
  { title: 'Death of Peace of Mind', artist: 'Bad Omens', art: 'death-of-peace-of-mind' },
]
const step = 360 / songs.length
const { root, running, reduced } = useSceneLoop(0.2)
</script>

<template>
  <div ref="root" class="song-ring" :class="{ running, reduced }" role="region" aria-label="Songs planted in Meadow" tabindex="0">
    <div class="ring-stage">
      <ul class="ring">
        <li v-for="(song, index) in songs" :key="song.art" class="cover" :style="{ '--a': `${index * step}deg` }">
          <img :src="`/images/albums/${song.art}.webp`" :alt="`${song.title} by ${song.artist}`" width="600" height="600"
            draggable="false" loading="lazy" decoding="async" />
        </li>
      </ul>
    </div>
  </div>
</template>

<style scoped>
.song-ring {
  position: relative;
  /* Lives inside .section-inner like How it works; the ring is sized from
     this box (container query units) instead of breaking out to 100vw. */
  container-type: inline-size;
  margin-top: 40px;
  overflow: hidden;
  outline: none;
  /* Soft fade where the ring meets the container edges. */
  -webkit-mask-image: linear-gradient(90deg, transparent, #000 14%, #000 86%, transparent);
  mask-image: linear-gradient(90deg, transparent, #000 14%, #000 86%, transparent);
}
.ring-stage {
  /* Everything scales from the card width so the geometry keeps its shape. */
  --w: clamp(110px, 16cqi, 210px);
  --h: var(--w);
  /* Radius: eighteen square cards, 20deg apart, with a small gap between
     neighbours (chord 2r*sin(10deg) = 1.1w). */
  --r: calc(var(--w) * 3.17);
  --shift: calc(var(--w) * 2.5);
  --spin: 80s;
  position: relative;
  height: calc(var(--h) + 160px);
  perspective: calc(var(--w) * 7.5);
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
  border-radius: 0;
  overflow: hidden;
  box-shadow: 0 18px 40px #0e130f26;
}
.cover img { display: block; width: 100%; height: 100%; object-fit: cover; user-select: none; }
.reduced .ring { animation: none; }
.song-ring:focus-visible { outline: 2px solid var(--primary); outline-offset: -6px; }
</style>
