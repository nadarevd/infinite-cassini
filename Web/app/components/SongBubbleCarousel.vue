<script setup lang="ts">
const songs = [
  { title: "FAKE LOVE", artist: "BTS", art: "lovemaze" },
  { title: "Night Job", artist: "Bas feat. J. Cole", art: "nightjob" },
  { title: "Pink + White", artist: "Frank Ocean", art: "pinkwhite" },
  { title: "Haggstrom", artist: "C418", art: "volumealpha" },
  { title: "Sea of Cloud", artist: "Nujabes", art: "seaofcloud" },
  { title: "Thank Me Later", artist: "Drake", art: "thankmelater" },
  { title: "Crazy Form", artist: "ATEEZ", art: "crazyform" },
  { title: "Iceman", artist: "Drake", art: "iceman" },
  { title: "SOS", artist: "SZA", art: "sos" },
];

const reducedMotion = ref(false);
const phase = ref(0);
const viewport = ref(1061);
let animationFrame = 0;
let lastTime = 0;
let motionQuery: MediaQueryList | undefined;

const covers = computed(() => {
  const unit = Math.max(viewport.value, 640) / 1061;
  const gap = 10 * unit;
  const whole = Math.floor(phase.value);
  const fraction = phase.value - whole;
  const items = Array.from({ length: 13 }, (_, index) => {
    const slot = whole + index - 6;
    const distance = slot - phase.value;
    const depth = Math.min(Math.abs(distance), 5);
    const width = (100 + 3 * depth ** 2 + 0.72 * depth ** 4) * unit;
    const height = (140 + 10 * depth ** 2 + 0.75 * depth ** 4) * unit;
    const bend = -Math.sign(distance) * Math.min(depth * 0.065, 0.24);
    return { slot, distance, width, height, bend, center: 0 };
  });

  for (let index = 1; index < items.length; index++) {
    const previous = items[index - 1]!;
    const current = items[index]!;
    current.center =
      previous.center + previous.width / 2 + gap + current.width / 2;
  }

  const origin =
    items[6]!.center * (1 - fraction) + items[7]!.center * fraction;
  return items.map(({ slot, width, height, bend, center }) => ({
    slot,
    song: songs[((slot % songs.length) + songs.length) % songs.length]!,
    style: {
      width: `${width}px`,
      height: `${height}px`,
      left: `calc(50% + ${center - origin - width / 2}px)`,
      "--bend-offset": `${(width * bend) / 2}px`,
      "--projection": `matrix3d(${1 - bend ** 2},0,0,${(2 * bend) / width},0,1,0,0,0,0,1,0,0,0,0,1)`,
    },
  }));
});
function updateViewport() {
  viewport.value = window.innerWidth;
}

function animate(time: number) {
  if (!lastTime) lastTime = time;
  const elapsed = Math.min(time - lastTime, 40);
  lastTime = time;

  if (!reducedMotion.value) {
    phase.value = (phase.value + elapsed / 4200) % songs.length;
  }

  animationFrame = requestAnimationFrame(animate);
}

function move(direction: number) {
  phase.value =
    (Math.round(phase.value) + direction + songs.length) % songs.length;
}

function updateMotionPreference() {
  reducedMotion.value = motionQuery?.matches ?? false;
}

onMounted(() => {
  updateViewport();
  window.addEventListener("resize", updateViewport);
  motionQuery = matchMedia("(prefers-reduced-motion: reduce)");
  updateMotionPreference();
  motionQuery.addEventListener("change", updateMotionPreference);
  animationFrame = requestAnimationFrame(animate);
});

onBeforeUnmount(() => {
  window.removeEventListener("resize", updateViewport);
  cancelAnimationFrame(animationFrame);
  motionQuery?.removeEventListener("change", updateMotionPreference);
});
</script>

<template>
  <section
    class="bubble-carousel"
    role="region"
    aria-roledescription="carousel"
    aria-label="Songs planted in Meadow"
    tabindex="0"
    @keydown.left.prevent="move(-1)"
    @keydown.right.prevent="move(1)"
  >
    <div class="album-orbit" aria-live="off">
      <figure
        v-for="cover in covers"
        :key="cover.slot"
        class="album-bubble"
        :style="cover.style"
      >
        <img
          :src="`/images/${cover.song.art}.webp`"
          :alt="`${cover.song.title} by ${cover.song.artist}`"
          width="360"
          height="460"
          draggable="false"
          loading="lazy"
          decoding="async"
        />
      </figure>
    </div>
  </section>
</template>

<style scoped>
.bubble-carousel {
  position: relative;
  width: 100vw;
  margin-left: calc(50% - 50vw);
  overflow: hidden;
  padding-block: 28px 54px;
  outline: none;
}

.album-orbit {
  position: relative;
  height: max(300px, 36vw);
}

.album-bubble {
  position: absolute;
  top: 50%;
  margin: 0;
  transform: translateY(-50%);
}

.album-bubble img {
  display: block;
  width: 100%;
  height: 100%;
  object-fit: cover;
  border-radius: 8px;
  transform: translateX(var(--bend-offset)) var(--projection);
  transform-origin: center;
  box-shadow: 0 5px 12px #1d2b210c;
  user-select: none;
}

@media (max-width: 767px) {
  .bubble-carousel {
    padding-block: 20px 40px;
  }
}

@media (prefers-reduced-motion: reduce) {
  .album-bubble {
    will-change: auto;
  }
}
</style>
