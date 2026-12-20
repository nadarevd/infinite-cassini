<script setup lang="ts">
import { ArrowRight, MessageCircle, Sprout } from "@lucide/vue";
import SongRing from "~/components/SongRing.vue";
import HomeHowItWorks from "~/components/home/HomeHowItWorks.vue";
import HomeWhyMeadow from "~/components/home/HomeWhyMeadow.vue";
import { HOME_FAQ } from "~/data/homeFaq";

/**
 * Everything on the home page below the hero, in the order a visitor needs
 * it: what people have planted, how the walk works, what it is like to use,
 * then questions.
 *
 * Headings follow the app's headline rule (Meadow.emphasised in
 * DesignSystem.swift): bold, tight, with the words that matter lifted into
 * green. The FAQ lives in app/data/homeFaq.ts, because the page's FAQPage
 * JSON-LD is built from the same list and the two must not drift.
 */
</script>

<template>
  <div class="home-sections">
    <section class="song-showcase section-inner" aria-labelledby="showcase-title">
      <div class="showcase-head">
        <SectionBadge :icon="Sprout">Planted by people, not playlists</SectionBadge>
        <h2 id="showcase-title">Remember when music was<br /><span>something someone gave you?</span></h2>
        <p>A friend made you a mixtape. Your older sister handed you a CD and said, “Skip to track four.” For the next month, that song went everywhere with you.</p>
        <p>Somewhere along the way, we started letting play counts decide what to hear next. Meadow is our way back.</p>
      </div>
      <SongRing />
      <p class="record-prompt">No charts. No algorithms. Just people sharing music with people.</p>
    </section>

    <HomeHowItWorks />

    <HomeWhyMeadow />

    <section class="community-band section-inner" aria-labelledby="community-title">
      <div>
        <h2 id="community-title">What song takes you <span>back?</span></h2>
        <p>Tell us about the song, who gave it to you and where you’d plant it today.</p>
      </div>
      <a class="button-app button-app-dark community-cta" v-bind="DISCORD_LINK_ATTRS">
        <BaseDiscordIcon :size="18" /> Join the Discord
      </a>
    </section>

    <section class="faq-section section-inner" aria-labelledby="faq-title">
      <div class="faq-head">
        <SectionBadge :icon="MessageCircle">Before you head out</SectionBadge>
        <h2 id="faq-title">A few good<br /><span>questions.</span></h2>
        <p>Something else on your mind?</p>
        <a class="inline-link" href="mailto:support@plantasong.com">Say hello <ArrowRight :size="16" /></a>
      </div>
      <BaseFAQAccordion :items="HOME_FAQ" />
    </section>
  </div>
</template>

<style scoped>
.home-sections {
  position: relative;
  isolation: isolate;
  text-align: left;
}
/*
 * The dot grid: 1px dots on 24px, in the app's ink at 14%. It fades in and out
 * over 160px at the top and bottom so it never meets the hero or the footer
 * as a band. A second mask keeps it out of the 1180px content column, so it
 * only shows in the margins of wide screens.
 */
.home-sections::before {
  content: "";
  position: absolute;
  inset: 0;
  z-index: -1;
  pointer-events: none;
  background: radial-gradient(circle, rgb(14 19 15 / 0.14) 1.25px, transparent 1.75px) 0 0 / 24px 24px;
  -webkit-mask-image: linear-gradient(180deg, transparent, #000 160px, #000 calc(100% - 160px), transparent);
  mask-image: linear-gradient(180deg, transparent, #000 160px, #000 calc(100% - 160px), transparent);
}
.home-sections::before {
  -webkit-mask-image:
    linear-gradient(180deg, transparent, #000 160px, #000 calc(100% - 160px), transparent),
    linear-gradient(90deg, #000 0, #000 calc(50% - 680px), transparent calc(50% - 560px), transparent calc(50% + 560px), #000 calc(50% + 680px), #000 100%);
  -webkit-mask-composite: source-in;
  mask-image:
    linear-gradient(180deg, transparent, #000 160px, #000 calc(100% - 160px), transparent),
    linear-gradient(90deg, #000 0, #000 calc(50% - 680px), transparent calc(50% - 560px), transparent calc(50% + 560px), #000 calc(50% + 680px), #000 100%);
  mask-composite: intersect;
}
.section-inner {
  width: 100%;
  max-width: 1180px;
  padding-inline: 40px;
  margin-inline: auto;
}
.home-sections :deep(h2) {
  margin: 0;
  font-size: clamp(36px, 5.2vw, 64px);
  font-weight: 700;
  line-height: 1.02;
  letter-spacing: -0.04em;
  text-wrap: balance;
}
.home-sections :deep(h2 span) {
  color: var(--primary);
}

.song-showcase {
  padding-block: 110px 70px;
}
.showcase-head {
  display: grid;
  justify-items: center;
  gap: 22px;
  text-align: center;
}
.record-prompt {
  margin: 0;
  text-align: center;
  font-size: 18px;
  font-weight: 500;
  text-wrap: balance;
}
.showcase-head p {
  max-width: 60ch;
  text-wrap: pretty;
  margin: 0;
  font-size: 16px;
  line-height: 1.6;
  color: var(--muted-foreground);
}

/* A hairline, not a card: the band is one sentence and one action. */
.community-band {
  display: flex;
  align-items: flex-end;
  justify-content: space-between;
  gap: 40px;
  margin-block: 70px 0;
  padding-block: 44px;
  border-block: 1px solid var(--border);
}
.community-band h2 {
  font-size: clamp(28px, 3.4vw, 40px) !important;
}
.community-band p {
  max-width: 480px;
  margin: 14px 0 0;
  font-size: 16px;
  line-height: 1.6;
  color: var(--muted-foreground);
}
.community-cta {
  flex-shrink: 0;
}

.faq-section {
  display: grid;
  grid-template-columns: 1fr 1.5fr;
  gap: 80px;
  padding-block: 100px;
}
.faq-head {
  display: grid;
  align-content: start;
  justify-items: start;
  gap: 22px;
}
.faq-head p {
  margin: 4px 0 0;
  color: var(--muted-foreground);
  font-size: 15px;
}
.inline-link {
  display: inline-flex;
  align-items: center;
  gap: 10px;
  margin-top: -12px;
  color: var(--primary);
  font-size: 15px;
  font-weight: 600;
}
.inline-link:hover {
  text-decoration: underline;
  text-underline-offset: 5px;
}

@media (max-width: 1023px) {
  .faq-section {
    gap: 40px;
  }
}
@media (max-width: 767px) {
  .section-inner {
    padding-inline: 20px;
  }
  .song-showcase {
    padding-block: 72px 48px;
  }
  .song-showcase.section-inner {
    padding-inline: 12px;
  }
  .community-band {
    flex-direction: column;
    align-items: stretch;
    gap: 24px;
    margin-top: 40px;
  }
  .faq-section {
    grid-template-columns: 1fr;
    padding-block: 72px;
  }
}
</style>
