<script setup lang="ts">
import { ArrowRight, Headphones, MapPin, Sprout } from "@lucide/vue";
import "~/assets/css/demo.css";

/**
 * The product page: three claims, each with the app doing the thing.
 *
 * It used to be three paragraphs in a row. The demo proved that showing the
 * loop lands harder than describing it, so each claim now sits beside a phone
 * running that one action on a loop — no controls, nothing to learn, the
 * screen just does it. The demo is still the place to drive it yourself, and
 * every section points there.
 */
useMeadowSeo({
  title: "The product — Meadow",
  description:
    "Plant a track in a real place. Walk nearby to discover what someone left for you. Collect it and keep it for good.",
});

const steps = [
  {
    icon: Sprout,
    eyebrow: "Plant",
    title: "Leave a song",
    body: "Choose a track, drop it where you are standing, and add a note for whoever finds it. A favourite corner becomes a small discovery waiting for somebody else.",
    note: "Five plants a week on the free plan. Seeds live for seven days.",
    scene: "plant",
  },
  {
    icon: MapPin,
    eyebrow: "Discover",
    title: "Walk a little closer",
    body: "A seed shows up as an anonymous dot within 150 metres, and stays one until you are within 80 metres of it. Get that close and it opens into the song, the note, and the person who left it.",
    note: "No browsing distant streets from the sofa. The place is the point.",
    scene: "walk",
  },
  {
    icon: Headphones,
    eyebrow: "Collect",
    title: "Take the feeling with you",
    body: "Stand within 50 metres, hear the preview, and take it. It joins a garden that remembers where every song came from, long after the seed itself has expired.",
    note: "Unlimited collecting, no garden cap, free forever.",
    scene: "garden",
  },
];
</script>

<template>
  <main id="main" class="product-page">
    <header class="intro">
      <SectionBadge :icon="Sprout" class="mb-7">Meet Meadow</SectionBadge>
      <h1
        class="!text-[clamp(34px,4.2vw,54px)] !font-medium !leading-[1.04] tracking-[-0.035em]"
      >
        A song. A place.<br />A connection.
      </h1>
      <p class="intro-copy">
        <span class="muted"
          >Music means more when it arrives with a story attached.</span
        >
        Meadow is a native iOS app for leaving songs in real places, and finding
        the ones other people left behind.
      </p>
    </header>

    <section
      v-for="(step, index) in steps"
      :key="step.scene"
      class="step"
      :class="{ reversed: index % 2 === 1 }"
      :aria-labelledby="`step-${step.scene}`"
    >
      <div class="step-copy">
        <p class="step-eyebrow">
          <component :is="step.icon" :size="15" />
          {{ step.eyebrow }}
        </p>
        <h2 :id="`step-${step.scene}`" class="step-title">{{ step.title }}</h2>
        <p class="step-body">{{ step.body }}</p>
        <p class="step-note">{{ step.note }}</p>
      </div>

      <div class="step-stage">
        <ProductScene :loop="step.scene === 'garden' ? 6.5 : 5.5">
          <ProductScenePlant v-if="step.scene === 'plant'" />
          <ProductSceneWalk v-else-if="step.scene === 'walk'" />
          <ProductSceneGarden v-else />
        </ProductScene>
      </div>
    </section>

    <section class="closing">
      <h2 class="closing-title">Drive it yourself.</h2>
      <p class="closing-body">
        Try it out here. Walk on a map, find what people left, and plant one of
        your own seeds.
      </p>
      <NuxtLink to="/demo" class="button button-primary">
        Try the demo <ArrowRight :size="16" />
      </NuxtLink>
    </section>

    <MeadowFilm />
  </main>
</template>

<style scoped>
.product-page {
  width: 100%;
  max-width: 1104px;
  margin-inline: auto;
  padding: 80px 40px 48px;
}

.intro {
  max-width: 640px;
}

.intro-copy {
  margin: 24px 0 0;
  font-size: 17px;
  line-height: 1.65;
}

.muted {
  color: var(--muted-foreground);
}

.step {
  display: grid;
  grid-template-columns: minmax(0, 1fr) minmax(0, 0.85fr);
  align-items: center;
  gap: 72px;
  padding-block: 88px;
  border-top: 1px solid var(--border);
  margin-top: 72px;
}

.step + .step {
  margin-top: 0;
}

.step.reversed .step-copy {
  order: 2;
}

.step-eyebrow {
  display: inline-flex;
  align-items: center;
  gap: 7px;
  margin: 0;
  color: var(--primary);
  font-size: 12px;
  font-weight: 700;
  letter-spacing: 0.04em;
  text-transform: uppercase;
}

.step-title {
  margin: 16px 0 0;
  font-size: clamp(28px, 3.2vw, 38px);
  font-weight: 500;
  letter-spacing: -0.03em;
  line-height: 1.1;
}

.step-body {
  margin: 16px 0 0;
  max-width: 460px;
  font-size: 15px;
  line-height: 1.8;
  color: var(--muted-foreground);
}

.step-note {
  margin: 18px 0 0;
  padding-top: 14px;
  border-top: 1px solid var(--border);
  max-width: 460px;
  font-size: 12.5px;
  line-height: 1.7;
  color: #5f7458;
}

.step-stage {
  display: flex;
  justify-content: center;
}

.closing {
  padding-block: 72px 24px;
  border-top: 1px solid var(--border);
  text-align: center;
}

.closing-title {
  margin: 0;
  font-size: clamp(26px, 3vw, 34px);
  font-weight: 500;
  letter-spacing: -0.03em;
}

.closing-body {
  max-width: 440px;
  margin: 14px auto 26px;
  font-size: 14px;
  line-height: 1.8;
  color: var(--muted-foreground);
}

@media (max-width: 900px) {
  .product-page {
    padding: 56px 24px 40px;
  }
  .step {
    grid-template-columns: 1fr;
    gap: 36px;
    padding-block: 56px;
    margin-top: 48px;
  }
  .step.reversed .step-copy {
    order: 0;
  }
  .step-body,
  .step-note {
    max-width: none;
  }
}
</style>
