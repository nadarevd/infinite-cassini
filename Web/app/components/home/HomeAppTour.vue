<script setup lang="ts">
import { ArrowRight, Flower2, MousePointerClick } from "@lucide/vue";
import DemoPhone from "~/components/demo/DemoPhone.vue";

/**
 * The app tour: four claims, four running scenes, four real screens.
 *
 * The three feature tiles this replaces said what Meadow does but never showed
 * the app itself, and the demo page shows the app but abstracted into a
 * playable toy. This is the middle: the phone in the centre cycles real
 * screenshots, and the card whose claim that screen proves lights up with it,
 * so the animation and the evidence for it are on screen at the same moment.
 *
 * Each chapter owns one card and one screenshot; there is no separate playlist
 * to keep in sync. Adding a fifth means adding one entry here.
 */
const chapters = [
  {
    key: "nearby",
    side: "left",
    title: "Find songs hidden around you",
    body: "A seed stays an anonymous dot until you walk within 80 metres of it.",
    shot: "map-seed-selected",
    alt: "The Meadow map with song markers nearby and one seed opened, showing pickups, likes, time left and distance.",
  },
  {
    key: "note",
    side: "left",
    title: "Read the note left with it",
    body: "Every seed can carry a message from whoever planted it there.",
    shot: "seed-detail-note-comments",
    alt: "A seed in Meadow showing the song, the note left with it, and comments from other people.",
  },
  {
    key: "garden",
    side: "right",
    title: "Keep every song you collect",
    body: "Your garden remembers each song and the place you found it.",
    shot: "garden-collection",
    alt: "The Meadow garden screen listing collected songs with a map of where they were found.",
  },
  {
    key: "community",
    side: "right",
    title: "See what people plant nearby",
    body: "A running feed of what is being planted and picked up around you.",
    shot: "community-feed",
    alt: "The Meadow community feed showing what nearby people have planted recently.",
  },
] as const;

/**
 * Each side keeps the chapter's index in the full list, because that index is
 * what the phone, the dots and the leaves all key off.
 */
const columns = {
  left: chapters.map((chapter, index) => ({ chapter, index })).filter((entry) => entry.chapter.side === "left"),
  right: chapters.map((chapter, index) => ({ chapter, index })).filter((entry) => entry.chapter.side === "right"),
};

/** Ties a card to its screenshot and to the leaves that run between them. */
const active = ref(0);
const CHAPTER_MS = 3000;

const { root, running, reduced } = useSceneLoop(0.25);

/**
 * The cycle never stops; picking a chapter only moves where it is.
 *
 * Bumping this is what restarts the clock, so a chapter chosen by hand gets a
 * full turn on screen before the next one — without it the visitor's pick
 * could be replaced a few hundred milliseconds later by a timer that was
 * already most of the way through.
 */
const restart = ref(0);
let timer: ReturnType<typeof setInterval> | undefined;

function advance() {
  active.value = (active.value + 1) % chapters.length;
}

function show(index: number) {
  active.value = index;
  restart.value += 1;
}

/* One interval, rebuilt whenever the loop is restarted or allowed to run. */
watchEffect((onCleanup) => {
  void restart.value;
  if (!running.value || reduced.value) return;
  timer = setInterval(advance, CHAPTER_MS);
  onCleanup(() => clearInterval(timer));
});

/** Where a screenshot sits relative to the one on screen. */
function position(index: number) {
  if (index === active.value) return "is-current";
  // The chapter before the current one leaves to the left; everything else
  // waits on the right, so the cycle always reads as moving forward.
  const previous = (active.value - 1 + chapters.length) % chapters.length;
  return index === previous ? "is-past" : "is-next";
}
</script>

<template>
  <section ref="root" class="app-tour section-inner" aria-labelledby="tour-title">
    <div class="tour-head">
      <SectionBadge :icon="Flower2" class="mb-7">Inside Meadow</SectionBadge>
      <h2 id="tour-title">What the app<br /><span>looks like.</span></h2>
      <p class="tour-sub">
        Walk to it, keep it, and leave one behind for whoever comes next.
      </p>
    </div>

    <div class="tour-stage">
      <div class="tour-column column-left">
        <div v-for="{ chapter, index } in columns.left" :key="chapter.key" class="tour-slot">
            <button class="card-inner" type="button" @click="show(index)">
              <HomeFeatureTile class="card-art" :loop="3.5" :image="`halo-${index % 2 ? 5 : 3}`">
                <HomeFeatureNearby v-if="chapter.key === 'nearby'" />
                <HomeFeatureNote v-else-if="chapter.key === 'note'" />
                <HomeFeatureGarden v-else-if="chapter.key === 'garden'" />
                <HomeFeatureCommunity v-else />
              </HomeFeatureTile>
              <h3>{{ chapter.title }}</h3>
              <p>{{ chapter.body }}</p>
            </button>

          <!--
            The leaves that tie a card to the phone.

            The dashed line stretches with the gap (hence `preserveAspectRatio
            = none` and a non-scaling stroke, or it would thicken as the column
            widens). The leaves drift along it on their own keyframes rather
            than an `offset-path`, because a path in user units cannot follow a
            box whose width is a fraction of the viewport.
          -->
          <span class="tour-link" :class="{ 'is-active': index === active }" aria-hidden="true">
            <svg class="link-line" viewBox="0 0 100 40" preserveAspectRatio="none">
              <path
                d="M0 6 C 38 6, 58 34, 100 34"
                vector-effect="non-scaling-stroke"
              />
            </svg>
            <span v-for="petal in 3" :key="petal" class="leaf" :style="{ '--petal': petal }">
              <svg viewBox="0 0 16 16">
                <path
                  d="M14.5 1.5C9 1 4.2 2.6 2.4 6.1c-1.5 2.9-.4 6.2 2.2 7.6 2.6 1.4 5.9.4 7.4-2.5 1.8-3.5 2.2-6.6 2.5-9.7Z"
                  fill="currentColor"
                />
                <path d="M13.6 2.4C10.4 5 8 8 6.2 12.2" stroke="#fff" stroke-width="0.9" fill="none" opacity="0.65" />
              </svg>
            </span>
          </span>
        </div>
      </div>

      <div class="tour-phone">
        <DemoPhone framed>
          <div class="shots">
            <picture v-for="(chapter, index) in chapters" :key="chapter.key" class="shot" :class="position(index)">
              <source type="image/webp" :srcset="`/images/screenshots/${chapter.shot}-780.webp`" />
              <img
                :src="`/images/screenshots/${chapter.shot}-780.jpg`"
                :alt="chapter.alt"
                width="780"
                height="1692"
                loading="lazy"
                decoding="async"
              />
            </picture>
          </div>
        </DemoPhone>

        <div class="dots" role="group" aria-label="App screens">
          <button
            v-for="(chapter, index) in chapters"
            :key="chapter.key"
            type="button"
            class="dot"
            :class="{ 'is-active': index === active }"
            :aria-pressed="index === active"
            :aria-label="chapter.title"
            @click="show(index)"
          />
        </div>
      </div>

      <div class="tour-column column-right">
        <div v-for="{ chapter, index } in columns.right" :key="chapter.key" class="tour-slot">
            <button class="card-inner" type="button" @click="show(index)">
              <HomeFeatureTile class="card-art" :loop="5.5" :image="`halo-${index % 2 ? 5 : 3}`">
                <HomeFeatureNearby v-if="chapter.key === 'nearby'" />
                <HomeFeatureNote v-else-if="chapter.key === 'note'" />
                <HomeFeatureGarden v-else-if="chapter.key === 'garden'" />
                <HomeFeatureCommunity v-else />
              </HomeFeatureTile>
              <h3>{{ chapter.title }}</h3>
              <p>{{ chapter.body }}</p>
            </button>

          <!--
            The leaves that tie a card to the phone.

            The dashed line stretches with the gap (hence `preserveAspectRatio
            = none` and a non-scaling stroke, or it would thicken as the column
            widens). The leaves drift along it on their own keyframes rather
            than an `offset-path`, because a path in user units cannot follow a
            box whose width is a fraction of the viewport.
          -->
          <span class="tour-link" :class="{ 'is-active': index === active }" aria-hidden="true">
            <svg class="link-line" viewBox="0 0 100 40" preserveAspectRatio="none">
              <path
                d="M100 6 C 62 6, 42 34, 0 34"
                vector-effect="non-scaling-stroke"
              />
            </svg>
            <span v-for="petal in 3" :key="petal" class="leaf" :style="{ '--petal': petal }">
              <svg viewBox="0 0 16 16">
                <path
                  d="M14.5 1.5C9 1 4.2 2.6 2.4 6.1c-1.5 2.9-.4 6.2 2.2 7.6 2.6 1.4 5.9.4 7.4-2.5 1.8-3.5 2.2-6.6 2.5-9.7Z"
                  fill="currentColor"
                />
                <path d="M13.6 2.4C10.4 5 8 8 6.2 12.2" stroke="#fff" stroke-width="0.9" fill="none" opacity="0.65" />
              </svg>
            </span>
          </span>
        </div>
      </div>
    </div>

    <!--
      Where the tour lets out.

      Four cards make a case and then stop; without this the only next move on
      the page is to keep scrolling. The site-wide CTA already points at the
      TestFlight beta, so the primary button here joins it, with the walkthrough and the
      playable demo beside it for anyone who would rather try than read.
    -->
    <div class="tour-cta">
      <p class="tour-cta-line">Meadow is in public beta. Here is the whole idea, in two minutes.</p>
      <div class="tour-cta-actions">
        <AppStoreLink class="button button-primary">
          Join the beta <ArrowRight :size="15" />
        </AppStoreLink>
        <NuxtLink to="/product" class="button button-ghost">
          See how Meadow works <ArrowRight :size="15" />
        </NuxtLink>
        <NuxtLink to="/demo" class="button button-ghost">
          Try the demo <MousePointerClick :size="15" />
        </NuxtLink>
      </div>
    </div>

  </section>
</template>

<style scoped>
.app-tour {
  position: relative;
  padding-block: 40px 100px;
}

/* Glass needs something behind it. On the page's near-white ground the panes
   would have nothing to bend, so the section brings its own soft light. */
.app-tour::before {
  content: "";
  position: absolute;
  inset: -40px -10vw;
  z-index: -1;
  background:
    radial-gradient(52% 44% at 14% 26%, #389e4b38, transparent 72%),
    radial-gradient(48% 40% at 86% 30%, #6aace233, transparent 72%),
    radial-gradient(46% 38% at 76% 88%, #f0c86b26, transparent 72%),
    radial-gradient(80% 70% at 50% 60%, #eef6e6, transparent 78%);
}

.tour-head {
  display: flex;
  flex-direction: column;
  align-items: center;
  text-align: center;
  margin-bottom: 56px;
}

.tour-head h2 {
  font-size: clamp(36px, 6.2vw, 64px);
  font-weight: 500;
  line-height: 1.03;
  letter-spacing: -0.035em;
  text-wrap: balance;
}

.tour-head h2 span {
  color: var(--primary);
}

.tour-sub {
  max-width: 460px;
  margin: 24px 0 0;
  font-size: 15px;
  line-height: 1.7;
  color: var(--muted-foreground);
}

.tour-stage {
  --tour-gap: clamp(28px, 5.5vw, 104px);
  display: grid;
  grid-template-columns: 1fr minmax(250px, 320px) 1fr;
  align-items: center;
  gap: 0 var(--tour-gap);
}

.tour-column {
  display: grid;
  gap: 40px;
  min-width: 0;
}

.tour-slot {
  position: relative;
  min-width: 0;
}

.tour-card {
  position: relative;
  /* Above its own connector: a leaf crossing the corner of the card it came
     from reads as a glitch rather than as depth. */
  z-index: 1;
  border-radius: 0px;
  opacity: 0.35;
  transition: opacity 320ms ease-in-out, transform 320ms ease-in-out;
}

.tour-card.is-active {
  opacity: 1;
}

.tour-card :deep(.glass),
.tour-card :deep(.glass__warp) {
  border-radius: 0px !important;
}

.card-inner {
  display: block;
  width: 100%;
  background: transparent;
  padding: 0;
  border: 0;
  text-align: left;
  font: inherit;
  color: inherit;
  cursor: pointer;
}

.card-art {
  margin-bottom: 16px;
}

.card-inner h3 {
  margin: 0;
  font-size: 19px;
  font-weight: 500;
  letter-spacing: -0.01em;
  color: var(--foreground);
}

.card-inner p {
  margin: 8px 0 0;
  font-size: 13.5px;
  line-height: 1.65;
  color: var(--muted-foreground);
}

/* The active card is lifted rather than recoloured: at four cards on one
   ground, a colour change reads as a different kind of card. */
.tour-card.is-active {
  transform: translateY(-6px);
}


.tour-link {
  position: absolute;
  top: 50%;
  width: var(--tour-gap);
  height: 52px;
  margin-top: -26px;
  z-index: 0;
  color: #389e4b;
  transition: opacity 320ms ease-in-out;
  pointer-events: none;
}

.column-left .tour-link { left: 100%; }
.column-right .tour-link { right: 100%; }



.link-line {
  position: absolute;
  inset: 0;
  width: 100%;
  height: 100%;
}

.link-line path {
  fill: none;
  stroke: #1d2c23;
  stroke-width: 1.25;
  stroke-dasharray: 2 8;
  stroke-linecap: round;
  opacity: 0.16;
  transition: stroke 320ms ease-in-out, opacity 320ms ease-in-out, stroke-width 320ms ease-in-out;
}

.tour-link.is-active .link-line path {
  stroke: #389e4b;
  stroke-width: 2;
  stroke-dasharray: 4 7;
  opacity: 0.85;
  animation: crawl 1.1s linear infinite;
}

.column-right .tour-link.is-active .link-line path {
  animation-name: crawl-back;
}

@keyframes crawl { to { stroke-dashoffset: -11; } }
@keyframes crawl-back { to { stroke-dashoffset: 11; } }

.leaf {
  position: absolute;
  top: 6px;
  left: 0;
  width: 15px;
  height: 15px;
  opacity: 0;
}

.tour-link.is-active .leaf {
  animation: drift 2.8s ease-in-out infinite;
  animation-delay: calc((var(--petal) - 1) * 0.55s);
}

.column-right .tour-link .leaf {
  left: auto;
  right: 0;
  animation-name: drift-back;
}

/* Along the curve, roughly: across the gap while sinking to the far end. */
@keyframes drift {
  0% { opacity: 0; transform: translate(0, 0) rotate(-12deg) scale(0.7); }
  18% { opacity: 1; }
  78% { opacity: 1; }
  100% { opacity: 0; transform: translate(calc(100% + 100px), 26px) rotate(26deg) scale(1); }
}

@keyframes drift-back {
  0% { opacity: 0; transform: translate(0, 0) rotate(12deg) scale(0.7); }
  18% { opacity: 1; }
  78% { opacity: 1; }
  100% { opacity: 0; transform: translate(calc(-100% - 100px), 26px) rotate(-26deg) scale(1); }
}

/* An explicit width, because the phone sizes itself from its parent: as a
   centred grid item it would otherwise shrink to fit and squash the bezel.
   The stacking context is what keeps every leaf behind the bezel: the right
   column comes after the phone in the DOM, so without it those leaves painted
   over the frame while the left column's passed under it. */
.tour-phone {
  position: relative;
  z-index: 2;
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 22px;
  width: min(320px, 100%);
  min-width: 0;
}

.shots {
  position: absolute;
  inset: 0;
  overflow: hidden;
  background: #000;
}

/*
 * Every screen is mounted and moved, not swapped in and out.
 *
 * Mounting on demand costs a decode on the first view of each chapter, which
 * lands as a black frame mid-transition. They are ~40KB each.
 */
.shot {
  position: absolute;
  inset: 0;
  transition: transform 620ms cubic-bezier(0.23, 1, 0.32, 1), opacity 480ms ease-out;
}

.shot img {
  display: block;
  width: 100%;
  height: 100%;
  object-fit: cover;
  object-position: top center;
}

.shot.is-current { transform: none; opacity: 1; }
.shot.is-past { transform: translateX(-14%) scale(0.97); opacity: 0; }
.shot.is-next { transform: translateX(14%) scale(0.97); opacity: 0; }

.dots {
  display: flex;
  gap: 9px;
}

.dot {
  width: 8px;
  height: 8px;
  padding: 0;
  border: 0;
  border-radius: 50%;
  background: #1d2c2326;
  transition: background 200ms, width 200ms;
}

.dot.is-active {
  width: 24px;
  border-radius: 999px;
  background: var(--primary);
}

@media (prefers-reduced-motion: reduce) {
  .shot { transition: opacity 120ms ease; }
  .tour-link.is-active .link-line path { animation: none; }
  .tour-link.is-active .leaf { animation: none; opacity: 0.8; }
}

/*
 * The tour's exit.
 *
 * Centred under the three-column stage rather than tucked into a card, so it
 * reads as the end of the section's argument instead of a fifth claim.
 */
.tour-cta {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 20px;
  margin-top: 64px;
  text-align: center;
}

.tour-cta-line {
  max-width: 420px;
  margin: 0;
  font-size: 14.5px;
  line-height: 1.7;
  color: var(--muted-foreground);
  text-wrap: balance;
}

.tour-cta-actions {
  display: flex;
  flex-wrap: wrap;
  justify-content: center;
  gap: 12px;
}

@media (max-width: 599px) {
  .tour-cta {
    margin-top: 44px;
  }
  /* Full-width stacked buttons: side by side at this width they wrap into two
     half-empty pills that no longer read as a primary and a secondary. */
  .tour-cta-actions {
    flex-direction: column;
    align-self: stretch;
  }
}

/* One column: the leaves have nothing to span, so they go rather than bend. */
@media (max-width: 1023px) {
  .tour-stage {
    grid-template-columns: 1fr;
    gap: 40px;
    justify-items: center;
  }

  .tour-column {
    display: grid;
    grid-template-columns: repeat(2, minmax(0, 1fr));
    gap: 24px;
    width: 100%;
  }

  .column-left { order: 2; }
  .tour-phone { order: 1; }
  .column-right { order: 3; }
  .tour-link { display: none; }
}

@media (max-width: 599px) {
  .app-tour { padding-block: 24px 72px; }
  .tour-head { margin-bottom: 40px; }
  .tour-column { grid-template-columns: 1fr; }
}
</style>
