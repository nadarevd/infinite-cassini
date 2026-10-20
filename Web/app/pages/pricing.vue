<script setup lang="ts">
import { ArrowRight } from "@lucide/vue";
import PricingSheet from "~/components/pricing/PricingSheet.vue";
import PricingWalk from "~/components/pricing/PricingWalk.vue";

useMeadowSeo({
  title: "Pricing — Meadow",
  description:
    "Meadow is free to use. Meadow+ is $4.99 a month, or $35.99 a year with a one-week free trial. Everyone who joins before paid launch keeps Meadow+ for as long as Meadow offers it.",
});

/**
 * One pitch, then answers.
 *
 * The sheet above is the whole offer: what Meadow+ adds, both prices and the
 * beta promise. Everything below only answers questions, in one column, so
 * the page has a single next step and no second set of numbers that could
 * drift from the sheet's. Meadow+ goes on sale through the App Store at
 * paid launch on 4 November 2026; the TestFlight beta sells nothing.
 * Every line must match docs/marketing/facts.md and Meadow/docs/PRICING.md.
 */
const questions = [
  {
    question: "What does Meadow cost?",
    answer:
      "Meadow is free to download and use. Meadow+ is an optional auto-renewing subscription, sold by Apple on the App Store from 4 November 2026. The TestFlight beta is free.",
  },
  {
    question: "What do I get for joining during the beta?",
    answer:
      "Everyone who joins before paid launch keeps Meadow+ for as long as Meadow offers it. The account you create before paid launch on 4 November 2026 is the one that qualifies.",
  },
  {
    question: "What else comes with Meadow+?",
    answer:
      "Besides the four things on the card: export your garden to an Apple Music playlist, Meadow+ marker skins, and a + badge beside your name, which you can hide.",
  },
  {
    question: "How long do seeds last?",
    answer:
      "During the beta, 30 days. After paid launch, seeds planted with Meadow+ last 30 days and seeds planted with a free account last 5 days. Songs you collect stay in your garden either way, including everything you collect in the beta.",
  },
  {
    question: "Is collecting free?",
    answer:
      "Yes. Collecting, your garden, search, quests and the feed are free, with no limit and no garden cap.",
  },
  {
    question: "Do I need an Apple Music subscription?",
    answer:
      "No. Meadow plays 30-second previews from Apple’s catalogue, which needs no subscription.",
  },
  {
    question: "What will Meadow+ cost?",
    answer:
      "Meadow+ is $4.99 a month, or $35.99 a year with a one-week free trial. The yearly plan saves 40%. It is sold by Apple, renews automatically until you cancel, and goes on sale on 4 November 2026. Everyone who joins before paid launch keeps Meadow+ for as long as Meadow offers it.",
  },
];
</script>

<template>
  <main id="main" class="pricing-page">
    <!--
      The top: a quiet map with one walker on it, and the Meadow+ sheet as the
      single bold element. Pulled up under the sticky header so the map runs
      behind it instead of starting below a blank strip.
    -->
    <section class="pricing-hero" aria-label="Meadow+">
      <PricingWalk />
      <div class="pricing-hero-inner">
        <PricingSheet />
        <p class="pricing-free">
          Meadow stays free to use: collecting is unlimited, and after paid launch free seeds last 5 days.
        </p>
      </div>
    </section>

    <!-- Below the sheet: answers only, one narrow column, one way out. -->
    <section class="pricing-answers" aria-labelledby="questions-title">
      <h2 id="questions-title" class="answers-title">Questions</h2>
      <BaseFAQAccordion :items="questions" class="answers-list" />
      <div class="answers-end">
        <p>Still curious? Try Meadow in your browser.</p>
        <NuxtLink class="button button-ghost" to="/demo">Try the demo <ArrowRight :size="16" /></NuxtLink>
      </div>
      <p class="answers-fine">
        On the App Store from 4 November 2026; join the TestFlight beta today. Prices are in US dollars.
        Meadow+ renews automatically until you cancel in your Apple Account settings.
      </p>
    </section>
  </main>
</template>

<style scoped>
/* One column of answers under the sheet. */
.pricing-answers { max-width: 640px; margin: 0 auto; padding: 72px 24px 96px; }
.answers-title { margin: 0; text-align: center; font-size: clamp(28px, 3vw, 36px) !important; font-weight: 700 !important; letter-spacing: -0.025em; }
.answers-list { margin-top: 28px; }
.answers-end { margin-top: 48px; display: grid; justify-items: center; gap: 14px; text-align: center; }
.answers-end p { margin: 0; font-size: 17px; color: var(--foreground); }
.answers-fine { margin: 40px auto 0; max-width: 460px; text-align: center; font-size: 12px; line-height: 1.7; color: var(--muted-foreground); }

.pricing-page {
  flex: 1;
}

.pricing-hero {
  position: relative;
  overflow: hidden;
  margin-top: -88px;
  padding: 120px 24px 72px;
  background: #f2efe9;
}

.pricing-hero::after {
  /* Lets the map end softly into the page below instead of at a hard edge. */
  content: "";
  position: absolute;
  inset: auto 0 0;
  height: 160px;
  background: linear-gradient(to bottom, rgb(255 255 255 / 0), var(--background, #fff));
  pointer-events: none;
}

.pricing-hero-inner {
  position: relative;
  z-index: 1;
}

.pricing-free {
  margin: 28px auto 0;
  max-width: 560px;
  text-align: center;
  font-size: 15px;
  color: #5f5a52;
}

@media (max-width: 760px) {
  .pricing-hero {
    padding: 300px 16px 48px;
  }
}
</style>
