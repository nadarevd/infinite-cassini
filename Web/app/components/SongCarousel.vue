<script setup lang="ts">
import { ArrowDown, ArrowUp, Pause, Play } from "@lucide/vue";
import { LiquidGlass } from "@wxperia/liquid-glass-vue";
import type { Map as LeafletMap, Marker } from "leaflet";
import "leaflet/dist/leaflet.css";
import SongCardBody from "~/components/SongCardBody.vue";

// Tuning for the glass. Displacement and aberration only render in Chromium;
// Safari and Firefox fall back to the blur and saturation, which still reads
// as frosted glass.
const glass = {
  displacementScale: 100,
  blurAmount: 0.1,
  saturation: 130,
  aberrationIntensity: 2,
  elasticity: 1,
  cornerRadius: 8,
};

const songs = [
  {
    title: "FAKE LOVE",
    artist: "BTS",
    album: "Love Yourself: Tear",
    art: "lovemaze",
    location: "Trinity Bellwoods",
    coordinates: [43.6476, -79.4197] as [number, number],
    person: "Maya",
    note: "One more lap around the park before heading home.",
    likes: 48,
    comments: 7,
    distance: "24 m",
    color: "#769b86",
  },
  {
    title: "Night Job",
    artist: "Bas feat. J. Cole",
    album: "Too High to Riot",
    art: "nightjob",
    location: "Kensington Market",
    coordinates: [43.6545, -79.4005] as [number, number],
    person: "Jordan",
    note: "For the city after everyone else calls it a night.",
    likes: 32,
    comments: 4,
    distance: "86 m",
    color: "#ba827b",
  },
  {
    title: "Pink + White",
    artist: "Frank Ocean",
    album: "Blonde",
    art: "pinkwhite",
    location: "Harbourfront",
    coordinates: [43.6388, -79.3817] as [number, number],
    person: "Alex",
    note: "The lake looked exactly how this song feels.",
    likes: 76,
    comments: 12,
    distance: "18 m",
    color: "#9cac73",
  },
  {
    title: "Love Maze",
    artist: "BTS",
    album: "Love Yourself: Tear",
    art: "lovemaze",
    location: "High Park",
    coordinates: [43.6465, -79.4637] as [number, number],
    person: "Sam",
    note: "No wrong turns on a walk with this in your ears.",
    likes: 21,
    comments: 3,
    distance: "142 m",
    color: "#7d97b0",
  },
  {
    title: "Haggstrom",
    artist: "C418",
    album: "Minecraft Volume Alpha",
    art: "volumealpha",
    location: "Riverdale Park East",
    coordinates: [43.6694, -79.3555] as [number, number],
    person: "Charlie",
    note: "A quiet place to watch the skyline light up.",
    likes: 39,
    comments: 6,
    distance: "65 m",
    color: "#9d9272",
  },
];
const active = ref(0);
const activeSong = computed(() => songs[active.value]!);
const paused = ref(false);
const hovered = ref(false);
const focused = ref(false);
const visible = ref(false);
const reduced = ref(false);
const root = ref<HTMLElement | null>(null);
const orbit = ref<HTMLElement | null>(null);
const mapRoot = ref<HTMLElement | null>(null);
const liked = ref<string[]>([]);
let map: LeafletMap | undefined;
let markers: Marker[] = [];
let leaflet: typeof import("leaflet") | undefined;
let timer: ReturnType<typeof setInterval> | undefined;
let observer: IntersectionObserver | undefined;
let motion: MediaQueryList | undefined;
let touchStart = 0;
function offset(index: number) {
  return ((index - active.value + songs.length + 2) % songs.length) - 2;
}
// The glass measures itself from getBoundingClientRect and then only again on
// window resize. A card that was rotated away at that moment keeps a rim sized
// to its foreshortened box, so nudge every card to re-measure once the stack
// has settled and the front card's transform is back to identity.
let remeasure: ReturnType<typeof setTimeout> | undefined;
function remeasureGlass(delay = 0) {
  clearTimeout(remeasure);
  remeasure = setTimeout(() => window.dispatchEvent(new Event("resize")), delay);
}
function move(direction: number) {
  active.value = (active.value + direction + songs.length) % songs.length;
}
function manualMove(direction: number) {
  paused.value = true;
  move(direction);
}
function select(index: number) {
  paused.value = true;
  active.value = index;
}
function updateMotion() {
  reduced.value = motion?.matches ?? false;
  if (reduced.value) paused.value = true;
}
function toggleLike(title: string) {
  liked.value = liked.value.includes(title)
    ? liked.value.filter((song) => song !== title)
    : [...liked.value, title];
}
function finishTouch(event: TouchEvent) {
  const delta = touchStart - (event.changedTouches[0]?.clientX ?? touchStart);
  if (Math.abs(delta) > 40) manualMove(delta > 0 ? 1 : -1);
}
function markerIcon(index: number) {
  if (!leaflet) return undefined;
  const song = songs[index]!;
  const selected = index === active.value;
  return leaflet.divIcon({
    className: `meadow-map-marker${selected ? " is-active" : ""}`,
    html: `<span style="--marker-color:${song.color}"><img src="/images/${song.art}.webp" alt="" width="200" height="200" /></span>`,
    iconSize: selected ? [58, 66] : [38, 46],
    iconAnchor: selected ? [29, 62] : [19, 43],
  });
}
function syncMap() {
  if (!map || !leaflet) return;
  markers.forEach((marker, index) => marker.setIcon(markerIcon(index)!));
  map.panTo(songs[active.value]!.coordinates, {
    animate: !reduced.value,
    duration: 0.65,
  });
}
onMounted(async () => {
  motion = matchMedia("(prefers-reduced-motion: reduce)");
  updateMotion();
  motion.addEventListener("change", updateMotion);
  observer = new IntersectionObserver(
    (entries) => {
      visible.value = entries[0]?.isIntersecting ?? false;
    },
    { threshold: 0.35 },
  );
  if (root.value) observer.observe(root.value);
  timer = setInterval(() => {
    if (
      visible.value &&
      !paused.value &&
      !hovered.value &&
      !focused.value &&
      !document.hidden
    )
      move(1);
  }, 4000);
  await nextTick();
  remeasureGlass();
  leaflet = await import("leaflet");
  if (mapRoot.value) {
    map = leaflet
      .map(mapRoot.value, {
        zoomControl: false,
        scrollWheelZoom: false,
        attributionControl: true,
      })
      .setView([43.6532, -79.397], 12);
    leaflet
      .tileLayer("https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png", {
        attribution: "&copy; OpenStreetMap contributors",
        maxZoom: 19,
      })
      .addTo(map);
    leaflet.control.zoom({ position: "bottomright" }).addTo(map);
    markers = songs.map((song, index) =>
      leaflet!
        .marker(song.coordinates, {
          icon: markerIcon(index),
          title: `${song.title} at ${song.location}`,
        })
        .addTo(map!)
        .on("click", () => select(index)),
    );
    syncMap();
  }
});
watch(active, () => {
  syncMap();
  remeasureGlass(1000);
});
onBeforeUnmount(() => {
  clearInterval(timer);
  clearTimeout(remeasure);
  observer?.disconnect();
  motion?.removeEventListener("change", updateMotion);
  map?.remove();
});
</script>

<template>
  <section
    ref="root"
    class="song-carousel"
    role="region"
    aria-roledescription="carousel"
    aria-label="Songs around Toronto"
    @mouseenter="hovered = true"
    @mouseleave="hovered = false"
    @focusin="focused = true"
    @focusout="focused = root?.contains($event.relatedTarget as Node) ?? false"
    @keydown.down.prevent="manualMove(1)"
    @keydown.up.prevent="manualMove(-1)"
    @keydown.right.prevent="manualMove(1)"
    @keydown.left.prevent="manualMove(-1)"
  >
    <div class="carousel-column">
      <div
        ref="orbit"
        class="song-orbit"
        @touchstart.passive="touchStart = $event.touches[0]?.clientX ?? 0"
        @touchend.passive="finishTouch"
      >
        <!-- The glass needs something worth refracting. This is the active
             album art, blurred behind the stack, so the cards bend real
             colour rather than the near-white page. -->
        <div
          class="orbit-backdrop"
          aria-hidden="true"
          :style="{
            '--orbit-art': `url('/images/${activeSong.art}.webp')`,
            '--orbit-accent': activeSong.color,
          }"
        />
        <div
          v-for="(song, index) in songs"
          :key="song.title"
          class="song-card"
          :class="{ 'is-active': offset(index) === 0 }"
          :style="{
            '--offset': offset(index),
            '--depth': Math.abs(offset(index)),
            '--song-accent': song.color,
            zIndex: 5 - Math.abs(offset(index)),
          }"
          :inert="offset(index) !== 0"
          :aria-hidden="offset(index) !== 0"
        >
          <!-- LiquidGlass reads window/navigator during setup and measures
               itself from the DOM, so it is client-only. The fallback renders
               the same card so the section is not blank before hydration. -->
          <ClientOnly>
            <LiquidGlass
              v-bind="glass"
              padding="0"
              :mouse-container="orbit ?? undefined"
              :style="{ position: 'absolute', top: '50%', left: '50%' }"
            >
              <SongCardBody
                :song="song"
                :index="index"
                :total="songs.length"
                :liked="liked.includes(song.title)"
                @toggle-like="toggleLike(song.title)"
              />
            </LiquidGlass>
            <template #fallback>
              <div class="song-glass-fallback">
                <SongCardBody
                  :song="song"
                  :index="index"
                  :total="songs.length"
                  :liked="liked.includes(song.title)"
                  @toggle-like="toggleLike(song.title)"
                />
              </div>
            </template>
          </ClientOnly>
        </div>
      </div>
      <div class="carousel-bottom">
        <span class="carousel-caption"
          >Toronto, one song at a time.<small
            >Example seeds & community activity</small
          ></span
        >
        <div class="carousel-controls">
          <button
            aria-label="Previous song"
            title="Previous song"
            @click="manualMove(-1)"
          >
            <ArrowUp :size="18" /></button
          ><span class="song-counter" aria-live="polite" :aria-atomic="true"
            >{{ String(active + 1).padStart(2, "0") }} / 05</span
          ><button
            aria-label="Next song"
            title="Next song"
            @click="manualMove(1)"
          >
            <ArrowDown :size="18" /></button
          ><button
            :aria-label="paused ? 'Play song carousel' : 'Pause song carousel'"
            :title="paused ? 'Play song carousel' : 'Pause song carousel'"
            @click="paused = !paused"
          >
            <Play v-if="paused" :size="16" /><Pause v-else :size="16" />
          </button>
        </div>
      </div>
    </div>
    <div class="seed-map-shell">
      <div class="map-heading">
        <span>Now growing in</span><strong>{{ activeSong.location }}</strong
        ><small>{{ activeSong.title }} · {{ activeSong.artist }}</small>
      </div>
      <div
        ref="mapRoot"
        class="seed-map"
        role="region"
        :aria-label="`Map showing ${activeSong.title} at ${activeSong.location}, Toronto`"
      />
    </div>
  </section>
</template>

<style scoped>
.song-carousel {
  --card-surface: var(--background);
  --card-ink: var(--foreground);
  --card-muted: var(--muted-foreground);
  color: var(--card-ink);
  width: 100%;
  margin-top: 28px;
  display: grid;
  grid-template-columns: minmax(0, 1.02fr) minmax(360px, 0.98fr);
  align-items: center;
  gap: 44px;
}
.carousel-column {
  min-width: 0;
}
.song-orbit {
  height: 660px;
  position: relative;
  perspective: 1100px;
  overflow: hidden;
  touch-action: pan-y;
  border-radius: 14px;
  mask-image: linear-gradient(transparent, black 10%, black 90%, transparent);
}
.orbit-backdrop {
  position: absolute;
  inset: -10%;
  z-index: 0;
  pointer-events: none;
  background-image:
    linear-gradient(
      152deg,
      color-mix(in srgb, var(--orbit-accent) 50%, transparent),
      #0b110ed6 66%
    ),
    var(--orbit-art);
  background-size: cover;
  background-position: center;
  filter: blur(44px) saturate(1.3);
  transition: background-image 800ms ease;
}
.song-card {
  position: absolute;
  left: 50%;
  top: 50%;
  --card-width: 440px;
  --card-height: 304px;
  width: var(--card-width);
  height: var(--card-height);
  margin: calc(var(--card-height) / -2) 0 0 calc(var(--card-width) / -2);
  transform: translateY(calc(var(--offset) * 205px))
    translateZ(calc(var(--depth) * -160px))
    rotateX(calc(var(--offset) * -27deg)) rotateZ(calc(var(--offset) * -3deg));
  opacity: calc(1 - var(--depth) * 0.22);
  transition:
    transform 950ms cubic-bezier(0.16, 1, 0.3, 1),
    opacity 700ms;
  backface-visibility: hidden;
}
/* The glass body itself is transparent — its look comes from the library's
   backdrop filter. These rules only add the per-song tint and rim. */
.song-card :deep(.glass),
.song-glass-fallback {
  background: linear-gradient(
    135deg,
    color-mix(in srgb, var(--song-accent) 34%, transparent),
    #0a100d99 52%,
    #1017138f
  );
  box-shadow:
    inset 0 0 0 1px color-mix(in srgb, var(--song-accent) 32%, #ffffff40),
    inset 0 1px 0 #ffffff3d,
    0 22px 46px #0a140d3d;
}
/* The two specular rim spans are direct children of the card, sized from a
   measurement taken while the card was rotated away from the viewer. Only the
   card facing front measures true, so only it wears a rim. The spans carry an
   inline opacity, hence the important. */
.song-card:not(.is-active) > :deep(span) {
  opacity: 0 !important;
}
/* The library ships Tailwind class names but no Tailwind; these two are the
   only ones whose absence is load-bearing. */
.song-card :deep(.pointer-events-none) {
  pointer-events: none;
}
.song-card :deep(.relative) {
  position: relative;
}
.song-glass-fallback {
  position: absolute;
  top: 50%;
  left: 50%;
  transform: translate(-50%, -50%);
  border-radius: 8px;
  overflow: hidden;
  backdrop-filter: blur(7.2px) saturate(130%);
}
.carousel-bottom {
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 64px;
  margin-top: 15px;
}
.carousel-caption {
  font-size: 13px;
}
.carousel-caption small {
  display: block;
  margin-top: 7px;
  color: var(--card-muted);
  font-size: 10px;
}
.carousel-controls {
  display: flex;
  align-items: center;
  gap: 8px;
}
.carousel-controls button {
  display: grid;
  place-items: center;
  width: 44px;
  height: 44px;
  border: 1px solid var(--border);
  border-radius: 50%;
  background: var(--card-surface);
  color: var(--card-ink);
}
.carousel-controls button:hover {
  border-color: var(--primary);
  color: var(--primary);
}
.song-counter {
  font-size: 10px;
  min-width: 46px;
  text-align: center;
  color: var(--card-muted);
}
.seed-map-shell {
  position: relative;
  height: 590px;
  min-width: 0;
  overflow: hidden;
  border: 1px solid var(--border);
  border-radius: 8px;
  background: color-mix(in srgb, var(--primary) 6%, var(--background));
  box-shadow: 0 22px 50px #18382012;
}
.seed-map {
  width: 100%;
  height: 100%;
  z-index: 0;
  filter: saturate(1.28) contrast(1.04) brightness(1.03);
}
.map-heading {
  position: absolute;
  top: 18px;
  left: 18px;
  z-index: 500;
  min-width: 210px;
  padding: 15px 17px;
  border: 1px solid color-mix(in srgb, var(--border) 65%, transparent);
  border-radius: 6px;
  background: color-mix(in srgb, var(--background) 90%, transparent);
  backdrop-filter: blur(14px);
  box-shadow: 0 8px 30px #12261816;
  display: flex;
  flex-direction: column;
}
.map-heading span {
  color: var(--primary);
  font-size: 9px;
  text-transform: uppercase;
}
.map-heading strong {
  margin: 5px 0;
  font-size: 16px;
  font-weight: 500;
}
.map-heading small {
  color: var(--card-muted);
  font-size: 9px;
}
.seed-map-shell :deep(.meadow-map-marker) {
  background: transparent;
  border: 0;
  transition:
    width 500ms,
    height 500ms,
    margin 500ms;
}
.seed-map-shell :deep(.meadow-map-marker > span) {
  position: relative;
  display: grid;
  place-items: center;
  width: 100%;
  height: calc(100% - 8px);
  border: 3px solid var(--background);
  border-radius: 50% 50% 50% 7px;
  transform: rotate(-45deg);
  background: var(--marker-color);
  box-shadow: 0 7px 18px #17301c38;
}
.seed-map-shell :deep(.meadow-map-marker img) {
  width: calc(100% - 7px);
  height: calc(100% - 7px);
  object-fit: cover;
  border-radius: 50%;
  transform: rotate(45deg);
}
.seed-map-shell :deep(.meadow-map-marker.is-active > span) {
  box-shadow:
    0 0 0 5px color-mix(in srgb, var(--marker-color) 35%, transparent),
    0 10px 24px #17301c45;
}
.seed-map-shell :deep(.leaflet-control-attribution) {
  font-size: 8px;
  background: color-mix(in srgb, var(--background) 82%, transparent);
  color: var(--card-muted);
}
.seed-map-shell :deep(.leaflet-control-attribution a) {
  color: var(--primary);
}
@media (max-width: 920px) {
  .song-carousel {
    grid-template-columns: 1fr;
    gap: 38px;
  }
  .seed-map-shell {
    height: 440px;
  }
  .carousel-bottom {
    margin-top: 4px;
  }
}
@media (max-width: 600px) {
  .song-orbit {
    height: 570px;
    perspective: 950px;
  }
  .song-card {
    --card-width: min(350px, calc(100vw - 40px));
    transform: translateY(calc(var(--offset) * 190px))
      translateZ(calc(var(--depth) * -150px))
      rotateX(calc(var(--offset) * -30deg));
  }
  .carousel-bottom {
    flex-direction: column;
    gap: 20px;
    text-align: center;
  }
  .seed-map-shell {
    height: 400px;
  }
  .map-heading {
    top: 12px;
    left: 12px;
  }
}
@media (prefers-reduced-motion: reduce) {
  .song-card {
    transition: none;
  }
}
</style>
