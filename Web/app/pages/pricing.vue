<script setup lang="ts">
import { ArrowUpRight, CircleCheck, Clock, Hammer, Sparkles, Sprout, Tag } from "@lucide/vue";
import PricingSheet from "~/components/pricing/PricingSheet.vue";
import PricingWalk from "~/components/pricing/PricingWalk.vue";

useMeadowSeo({
  title: "Pricing — Meadow",
  description:
    "Meadow is in free public beta. Everyone who joins before paid launch keeps Meadow+ for as long as Meadow offers it.",
});

/**
 * Beta first, paid launch second.
 *
 * Nothing on this page can be bought. Paid launch is off
 * (`BetaMode.paidLaunch = false`, server `meadow_paid_launch_date()` null), and
 * every beta account is a Founding member with Meadow+, so beta seeds last
 * 30 days. The "After paid launch" cards carry the owner's decided tiers and
 * prices (PRICING.md, 2026-10-15/16): free seeds last 5 days, 3 plants a day
 * within 10 a week; Meadow+ $4.99 a month or $35.99 a year (Save 40%) with a
 * 1-week free trial on yearly. Every line here must match docs/marketing/facts.md.
 */
const betaTruths = [
  {
    icon: Sparkles,
    title: "Nothing to buy",
    body: "The beta is free. There is no subscription in the app, no paywall and no card to enter.",
  },
  {
    icon: Hammer,
    title: "No planting limit",
    body: "Plant as many seeds as you like while the beta runs. Collecting is unlimited too.",
  },
  {
    icon: Clock,
    title: "Seeds last 30 days",
    body: "During the beta, every seed you plant stays on the map for 30 days. Songs you collect stay in your garden.",
  },
];

const foundingPerks = [
  {
    icon: Sparkles,
    title: "Meadow+ for early members.",
    body: " Everyone who joins before paid launch keeps Meadow+ for as long as Meadow offers it.",
  },
  {
    icon: Tag,
    title: "Your garden stays yours.",
    body: " Songs you collect in the beta stay in your garden after it ends.",
  },
];

const plusFeatures = [
  "Plant as often as you like",
  "Seeds last 30 days",
  "Auto-plant in the background, up to 20 a day",
  "Month, 6-month and year walking stats",
  "Export your garden to an Apple Music playlist",
  "Part of Meadow+ marker skins",
  "A + badge beside your name, which you can hide",
];

const freeFeatures = [
  "Unlimited collecting, garden, search and social",
  "Quests, notifications, Day and Week stats",
  "Plant 3 seeds a day, up to 10 a week",
  "Seeds last 5 days",
];

const questions = [
  {
    question: "What does the beta cost?",
    answer:
      "Nothing. The beta is free and there is nothing in the app to buy.",
  },
  {
    question: "What do I get for joining during the beta?",
    answer:
      "Everyone who joins before paid launch keeps Meadow+ for as long as Meadow offers it. The account you create during the beta is the one that qualifies.",
  },
  {
    question: "How long do seeds last?",
    answer:
      "During the beta, 30 days. After paid launch, seeds planted with Meadow+ last 30 days and seeds planted with a free account last 5 days. Songs you collect stay in your garden either way.",
  },
  {
    question: "Is collecting free?",
    answer:
      "Yes. There is no collecting limit and no garden cap.",
  },
  {
    question: "Do I need an Apple Music subscription?",
    answer:
      "No. Meadow plays 30-second previews from Apple’s catalogue, which needs no subscription.",
  },
  {
    question: "What will Meadow+ cost?",
    answer:
      "At paid launch, Meadow+ is $4.99 a month, or $35.99 a year with a one-week free trial. The yearly plan saves 40%. Founding members who joined during the beta keep Meadow+ without paying.",
  },
];
</script>

<template>
  <main id="main" class="pricing-page">
    <!--
      The redesign's top: a quiet map with one walker on it, and the Meadow+
      sheet as the single bold element. Pulled up under the sticky header so
      the map runs behind it instead of starting below a blank strip.
    -->
    <section class="pricing-hero" aria-label="Meadow+">
      <PricingWalk />
      <div class="pricing-hero-inner">
        <PricingSheet />
        <p class="pricing-free">
          Meadow stays free to use: collecting is unlimited and free seeds last 5 days.
        </p>
      </div>
    </section>

    <div class="content-page">
    <div
      class="grid gap-14 lg:grid-cols-[minmax(0,0.9fr)_minmax(0,1.1fr)] lg:gap-20"
    >
      <div>
        <!--
          What the beta actually is.

          Above the fold on the copy side rather than tucked under the plans:
          someone landing on a pricing page assumes there is something to buy,
          and the first correction to that should not require a scroll.
        -->
        <ul class="mt-10 grid list-none gap-5 p-0 sm:grid-cols-2">
          <li v-for="truth in betaTruths" :key="truth.title" class="min-w-0">
            <span
              class="flex items-center gap-2 text-[13.5px] font-medium text-[var(--foreground)]"
            >
              <component
                :is="truth.icon"
                :size="15"
                class="shrink-0 text-[var(--primary)]"
              />{{ truth.title }}
            </span>
            <p
              class="mt-1.5 text-[13px] leading-[1.65] text-[var(--muted-foreground)]"
            >
              {{ truth.body }}
            </p>
          </li>
        </ul>

        <BaseFAQAccordion :items="questions" class="mt-11" />
      </div>

      <div>
        <!--
          The early-adopter offer.

          The only thing on this side of the page a visitor can act on today,
          so it goes first and the plans that follow are framed as the future.

          Drawn as a white card with one soft green light in the corner, not as
          a filled green panel. A solid tinted block at this size reads as a
          notice bar bolted onto the page; the rest of the site makes its cards
          out of a white surface, a hairline and a shadow, and this is a card
          like the others with a warmer light on it.

          Sizes carry `!` because the site's global `h2` rule is unlayered and
          so outranks every Tailwind utility, including an arbitrary one.
        -->
        <article
          class="relative overflow-hidden bg-white "
        >
          <span
            aria-hidden="true"
            class="pointer-events-none absolute -right-20 -top-24 h-64 w-64 rounded-full opacity-[0.09] blur-3xl"
          />

          <div class="relative">
            <span
              class="inline-flex items-center gap-2 rounded-full border border-[#d4e6d1] bg-[#f3f9f1] px-3 py-1 text-[12px] font-medium text-[#2f7a3c]"
            >
              <Sprout :size="14" /> Beta offer
            </span>

            <h2
              class="!mt-5 !text-[clamp(22px,2.2vw,27px)] !font-medium !leading-[1.15] tracking-[-0.025em]"
            >
              Join before paid launch,<br />keep Meadow+.
            </h2>
            <p
              class="mt-3.5 max-w-[430px] text-[14px] leading-[1.7] text-[var(--muted-foreground)]"
            >
              Paid launch has no date yet. We will announce it ahead of time.
            </p>

            <!-- An inset grouped list, hairline-separated: the same shape the
                 app uses for a settings group, so the perks read as terms
                 rather than as marketing bullets. -->
            <ul
              class="mt-7 grid list-none gap-px overflow-hidden rounded-[18px] border border-[var(--border)] bg-[var(--border)] p-0"
            >
              <li
                v-for="perk in foundingPerks"
                :key="perk.title"
                class="flex items-start gap-3 bg-white px-4 py-3.5 text-[13.5px] leading-[1.55]"
              >
                <component
                  :is="perk.icon"
                  :size="16"
                  class="mt-[3px] shrink-0 text-[var(--primary)]"
                />
                <span
                  ><span class="font-medium">{{ perk.title }}</span>
                  <span class="text-[var(--muted-foreground)]">{{
                    perk.body
                  }}</span></span
                >
              </li>
            </ul>

            <div class="mt-7 flex flex-wrap items-center gap-3">
              <AppStoreLink class="button button-primary"
                >Join the beta <ArrowUpRight :size="16"
              /></AppStoreLink>
              <a class="button button-ghost" v-bind="DISCORD_LINK_ATTRS">
                <BaseDiscordIcon :size="16" /> Join the Community
              </a>
              <NuxtLink class="button button-ghost" to="/demo"
                >Try the demo <ArrowUpRight :size="16"
              /></NuxtLink>
            </div>
          </div>
        </article>

        <div class="mb-5 mt-12 flex items-center gap-4">
          <h2
            class="!text-[12px] !font-medium uppercase tracking-[0.12em] text-[var(--muted-foreground)]"
          >
            After paid launch
          </h2>
          <span class="h-px flex-1 bg-[var(--border)]" />
        </div>

        <div class="grid gap-4 sm:grid-cols-2">
          <article
            class="rounded-[26px] bg-white p-7 shadow-[0_4px_20px_#1d2c230d] ring-1 ring-[var(--border)]"
          >
            <h2>
              <img
                src="/meadow-plus-logo-solid.svg"
                alt="Meadow+"
                width="129"
                height="26"
                class="block h-[26px] w-auto"
              />
            </h2>
            <p class="mt-2.5 text-[13px] leading-[1.6] text-[var(--muted-foreground)]">
              At paid launch. Founding members keep Meadow+ without paying.
            </p>
            <ul class="mt-6 flex list-none flex-col gap-3.5 p-0">
              <li
                v-for="feature in plusFeatures"
                :key="feature"
                class="flex items-start gap-2.5 text-[14px] leading-[1.45]"
              >
                <CircleCheck :size="18" class="mt-px shrink-0 text-[var(--primary)]" />{{ feature }}
              </li>
            </ul>
          </article>

          <article class="rounded-[26px] border border-[var(--border)] p-7">
            <h2>
              <img
                src="/meadow-logo.svg"
                alt="Meadow"
                width="113"
                height="26"
                class="block h-[26px] w-auto opacity-[0.86] [filter:brightness(0)]"
              />
            </h2>
            <p class="mt-2.5 text-[14px] leading-[1.6] text-[var(--muted-foreground)]">
              A free account. No card needed.
            </p>
            <ul class="mt-6 flex list-none flex-col gap-3.5 p-0">
              <li
                v-for="feature in freeFeatures"
                :key="feature"
                class="flex items-start gap-2.5 text-[14px] leading-[1.45]"
              >
                <CircleCheck :size="18" class="mt-px shrink-0 text-[var(--primary)]" />{{ feature }}
              </li>
            </ul>
          </article>
        </div>
      </div>
    </div>

    <p
      class="mt-12 max-w-[460px] text-[11px] leading-[1.9] text-[var(--muted-foreground)]"
    >
      Meadow is in public beta on TestFlight and is not on the App Store.
      Nothing on this page can be bought today. Prices are in US dollars and
      may change before paid launch; the Meadow+ promise for early members
      will not.
    </p>
    </div>
  </main>
</template>

<style scoped>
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
