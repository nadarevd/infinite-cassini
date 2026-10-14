<script setup lang="ts">
import { ArrowRight, Footprints, MapPin, Music2, Sprout } from "@lucide/vue";
import "~/assets/css/demo.css";

/**
 * The demo page: marketing frame on the left, the app on the right.
 *
 * The page is deliberately quiet. Everything interesting happens inside the
 * phone, and a busy page competes with it.
 */
useMeadowSeo({
  title: "Try Meadow — Demo",
  description:
    "Walk a map, find songs people left behind, and plant one of your own. The whole Meadow loop, running in your browser.",
});

const steps = [
  { icon: Footprints, title: "Walk", body: "Tap the map to move. Your position drags the radius with it." },
  { icon: MapPin, title: "Find", body: "Within 500 m a seed is a mystery. Further out, only the grass rustles." },
  { icon: Music2, title: "Collect", body: "Get within 50 m to reveal the song and keep it. The compass points the way." },
  { icon: Sprout, title: "Plant", body: "Leave one of your own, with a note, where you're standing." },
];
</script>

<template>
  <main id="main" class="demo-page">
    <div class="demo-grid">
      <div class="intro">
        <SectionBadge :icon="Sprout" class="mb-7">Interactive demo</SectionBadge>
        <h1
          class="!text-[clamp(32px,3.6vw,46px)] !font-medium !leading-[1.04] tracking-[-0.035em]"
        >
          The whole idea,<br />in ninety seconds.
        </h1>
        <p class="mt-6 max-w-[420px] text-[16px] leading-[1.6]">
          <span class="text-[var(--muted-foreground)]"
            >Meadow is an iOS app about walking to music other people left
            behind.</span
          >
          This is that loop, running in your browser.
        </p>

        <ol class="steps">
          <li v-for="(step, index) in steps" :key="step.title" class="step">
            <span class="step-index">{{ index + 1 }}</span>
            <component :is="step.icon" :size="17" class="step-icon" />
            <div>
              <p class="step-title">{{ step.title }}</p>
              <p class="step-body">{{ step.body }}</p>
            </div>
          </li>
        </ol>

        <AppStoreLink class="button button-primary cta"
          >Join the iOS beta <ArrowRight :size="16"
        /></AppStoreLink>

      </div>

      <div class="stage">
        <DemoPhone>
          <DemoApp />
        </DemoPhone>
      </div>
    </div>
  </main>
</template>

<style scoped>
.demo-page {
  width: 100%;
  max-width: 1180px;
  margin-inline: auto;
  padding: 64px 40px 80px;
}

.demo-grid {
  display: grid;
  grid-template-columns: minmax(0, 0.85fr) minmax(0, 1fr);
  align-items: center;
  gap: 72px;
}

.steps {
  list-style: none;
  margin: 38px 0 0;
  padding: 0;
  display: flex;
  flex-direction: column;
  gap: 3px;
  max-width: 430px;
}

.step {
  display: grid;
  grid-template-columns: auto auto 1fr;
  align-items: start;
  gap: 13px;
  padding: 13px 4px;
}

.step + .step {
  border-top: 1px solid var(--border);
}

.step-index {
  display: grid;
  place-items: center;
  width: 21px;
  height: 21px;
  margin-top: 1px;
  border-radius: 50%;
  background: #eef2ec;
  color: #3d783b;
  font-size: 11px;
  font-weight: 700;
}

.step-icon {
  margin-top: 2px;
  color: var(--primary);
}

.step-title {
  margin: 0;
  font-size: 14.5px;
  font-weight: 600;
}

.step-body {
  margin: 3px 0 0;
  font-size: 13px;
  line-height: 1.6;
  color: var(--muted-foreground);
}

.cta {
  margin-top: 26px;
}

.stage {
  display: flex;
  justify-content: center;
  /* The phone is tall; cap it so the page never needs scrolling to see it. */
  --screen-cap: min(760px, calc(100vh - 190px));
}

.stage :deep(.phone-frame) {
  width: min(390px, calc(var(--screen-cap) * 390 / 844));
}

@media (max-width: 1000px) {
  .demo-page {
    padding: 40px 24px 64px;
  }
  .demo-grid {
    grid-template-columns: 1fr;
    gap: 40px;
  }
  .stage {
    order: -1;
    --screen-cap: min(720px, calc(100vh - 150px));
  }
  .steps {
    max-width: none;
  }
}

/*
 * Bare mode. The app loses its bezel and takes the full width of the viewport,
 * so the stage has to break out of the page's own gutters — the map being cut
 * off by 24px of white on each side is exactly the "it's a web page" tell the
 * bezel was there to prevent.
 */
@media (max-width: 760px) {
  .demo-page {
    padding: 0 0 56px;
  }
  .demo-grid {
    gap: 0;
  }
  .stage {
    --screen-cap: none;
    width: 100%;
  }
  .intro {
    padding: 34px 22px 0;
  }
  .stage :deep(.phone-frame) {
    width: 100%;
  }
}

@media (max-width: 420px) {
  .intro {
    padding: 28px 16px 0;
  }
}
</style>
