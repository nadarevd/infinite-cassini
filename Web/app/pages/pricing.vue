<script setup lang="ts">
import { ArrowUpRight, BadgeCheck, CircleCheck, Clock, Hammer, MapPin, Sparkles, Sprout, Tag } from "@lucide/vue";

useMeadowSeo({
  title: "Pricing — Meadow",
  description:
    "Meadow is in beta in Toronto and charges nothing yet. Collecting stays free; Meadow+ is planned at $3.99 a month or $24.99 a year.",
});

const annually = ref(false);

/**
 * Beta first, pricing second.
 *
 * Nothing on this page can be bought yet: Meadow launches as a beta in Toronto
 * and there is no App Store listing. So the page leads with what is true today
 * (free, unfinished, one city) and presents the plans below it as the shape
 * of things once the beta ends, clearly labelled. The alternative is a pricing
 * table that quietly implies a product you can pay for, which is the fastest
 * way to lose the people who would have stuck around for the beta.
 *
 * These three lists are the honest version of "limitations". Keep them
 * accurate; a beta page that oversells is worse than no beta page.
 */
const betaTruths = [
  {
    icon: Sparkles,
    title: "Nothing to buy, nothing to cancel",
    body: "The beta is the free version of Meadow, and that is the whole app for now. There is no subscription in it: no paywall, no trial clock, no card to enter.",
  },
  {
    icon: Hammer,
    title: "No planting limit in the beta",
    body: "Plant as many seeds as you like while the beta runs, and collecting stays unlimited. Nothing is for sale, and there is no paywall anywhere in the app.",
  },
  {
    icon: Clock,
    title: "Your garden is kept",
    body: "Anything you collect in the beta stays yours when the beta ends. Pricing starts on a later build, not retroactively.",
  },
];

/*
 * `soon` marks a feature that is not in the beta build yet.
 *
 * Listed anyway, and labelled, rather than hidden until it ships: the plan is
 * what the plan is, and a feature that quietly appears later looks less like
 * progress than one that was promised and then delivered.
 */
/** The three things a beta planter keeps. Terms, so they are worded as terms. */
/*
 * What a beta planter gets.
 *
 * Every line here has to be something the shipped build can actually honour.
 * An earlier version of this page promised "Meadow+ free for the whole beta
 * and three months after", written when the plan was to unlock the paid tier
 * for beta users. The plan changed: the beta ships as the free tier only, with
 * no subscription in the binary at all. A promise the app cannot keep is worse
 * than a smaller promise it can, so these three are deferred benefits and a
 * badge, all of which are settled after the beta rather than during it.
 */
const foundingPerks = [
  {
    icon: BadgeCheck,
    title: "A founding planter badge,",
    body: " kept on your profile for good.",
  },
  {
    icon: Sparkles,
    title: "Three months of Meadow+ free",
    body: " when the paid tier eventually launches. No card, no reminder to cancel.",
  },
  {
    icon: Tag,
    title: "Your seeds stay yours.",
    body: " Everything you collect in the beta is still in your garden afterwards.",
  },
];

const plusFeatures = [
  { label: "Unlimited planting" },
  { label: "Seeds live for 30 days" },
  { label: "Apple Music playlist export", soon: true },
  { label: "Month, 6-month, and year stats", soon: true },
  { label: "Gold, Neon, and Vinyl markers", soon: true },
];

const freeFeatures = [
  "Unlimited collecting",
  "Nearby discovery and 30-second previews",
  "A weekly planting allowance",
  "Seeds live for 7 days",
  "Your garden and community feed",
];

const questions = [
  {
    question: "Meadow is in beta. What does that actually cost me?",
    answer:
      "Nothing, and there is nothing in the app to buy. The beta is the free version of Meadow: ten seeds a week, unlimited collecting, and the whole social side. The plans on this page are what pricing will look like once the beta ends, published early so none of it is a surprise later.",
  },
  {
    question: "What do I get for joining during the beta?",
    answer:
      "Founding planters keep a permanent badge on their profile, and get three months of Meadow+ free whenever the paid tier launches. Nothing to claim and no card to enter: planting a seed during the beta is the whole qualification.",
  },
  {
    question: "Is collecting really free?",
    answer:
      "Yes. There is no daily collecting limit and no garden cap. Free accounts also get ten plants each week, and those seeds stay in the world for seven days.",
  },
  {
    question: "Do I need an Apple Music subscription?",
    answer:
      "No. Meadow plays 30-second previews from Apple’s free catalogue, which needs no subscription. Exporting your garden to an Apple Music playlist, planned for Meadow+, will need one.",
  },
  {
    question: "Can I cancel whenever I want?",
    answer:
      "Yes. Meadow+ is managed in the iOS app through Apple, so you can cancel from your Apple Account at any time. Anything you have already collected stays in your garden.",
  },
];
</script>

<template>
  <main id="main" class="content-page">
    <div
      class="grid gap-14 lg:grid-cols-[minmax(0,0.9fr)_minmax(0,1.1fr)] lg:gap-20"
    >
      <div>
        <SectionBadge :icon="Tag" class="mb-7"
          >Plans &amp; pricing</SectionBadge
        >
        <h1
          class="!text-[clamp(34px,3.9vw,50px)] !font-medium !leading-[1.04] tracking-[-0.035em]"
        >
          Free while<br />we are in beta.
        </h1>
        <p class="mt-7 max-w-[440px] text-[17px] leading-[1.6]">
          
          This app is still in <span class="text-[var(--primary)]">beta</span> but, don't worry, collecting stays free forever.
        </p>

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
              One song a day =<br />A better future for the app.
            </h2>
            <p
              class="mt-3.5 max-w-[430px] text-[14px] leading-[1.7] text-[var(--muted-foreground)]"
            >
              Establish yourself in the community and contribute to its growth. The team really believes in this app, and we hope you can too.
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

        <!-- A quiet rule with a label on it, rather than a heading: what
             follows is not a new section of the page, it is the same offer
             seen at a later date. -->
        <div class="mb-5 mt-12 flex items-center gap-4">
          <h2
            class="!text-[12px] !font-medium uppercase tracking-[0.12em] text-[var(--muted-foreground)]"
          >
            After the beta
          </h2>
          <span class="h-px flex-1 bg-[var(--border)]" />
        </div>

        <div class="rounded-[26px] bg-[#f4f5f1] p-2">
          <div class="flex flex-wrap items-center gap-x-4 gap-y-3 px-5 py-4">
            <button
              role="switch"
              :aria-checked="annually"
              aria-label="Bill annually"
              class="relative h-6 w-11 shrink-0 rounded-full border border-transparent transition-colors"
              :class="annually ? 'bg-[var(--primary)]' : 'bg-[#dde1d8]'"
              @click="annually = !annually"
            >
              <span
                class="absolute top-1/2 h-[18px] w-[18px] -translate-y-1/2 rounded-full bg-white shadow-[0_1px_3px_#1d2c2333] transition-all duration-200"
                :class="annually ? 'left-[23px]' : 'left-[3px]'"
              />
            </button>
            <span class="text-[15px]">Annually</span>
            <span
              class="rounded-lg bg-[#e4f1e2] px-2.5 py-1 text-[12px] font-medium text-[#2f7a3c]"
              >Billed annually, save 48%</span
            >
          </div>

          <article
            class="rounded-[20px] bg-white p-7 shadow-[0_4px_20px_#1d2c230d] sm:p-8"
          >
            <div
              class="grid gap-9 sm:grid-cols-[minmax(0,0.82fr)_minmax(0,1fr)] sm:gap-9"
            >
              <div class="min-w-0">
                <h2>
                  <img
                    src="/meadow-plus-logo-solid.svg"
                    alt="Meadow+"
                    width="129"
                    height="26"
                    class="block h-[26px] w-auto"
                  />
                </h2>
                <p
                  class="mt-2.5 text-[14px] leading-[1.6] text-[var(--muted-foreground)]"
                >
                  For the people who leave the songs, and want them to last.
                </p>
                <div class="mt-8">
                  <div class="flex items-end gap-2.5">
                    <span
                      class="text-[42px] font-medium leading-[0.95] tracking-[-0.03em]"
                      aria-live="polite"
                      >{{ annually ? "$2.08" : "$3.99" }}</span
                    >
                    <span class="pb-[3px] text-[13px] leading-none"
                      >monthly</span
                    >
                  </div>
                  <p
                    class="mt-2 text-[13px] leading-[1.5] text-[var(--muted-foreground)]"
                  >
                    {{
                      annually ? "$24.99, billed yearly" : "$0.99 first month"
                    }}
                  </p>
                </div>

              </div>
              <ul
                class="flex list-none flex-col gap-4 p-0 sm:border-l sm:border-[var(--border)] sm:pl-9"
              >
                <li
                  v-for="feature in plusFeatures"
                  :key="feature.label"
                  class="flex items-start gap-2.5 text-[14px] leading-[1.45]"
                >
                  <CircleCheck
                    :size="18"
                    class="mt-px shrink-0"
                    :class="
                      feature.soon
                        ? 'text-[#b6bfb3]'
                        : 'text-[var(--primary)]'
                    "
                  /><span>{{ feature.label }}</span>
                </li>
              </ul>
            </div>
          </article>
        </div>

        <article
          class="mt-4 rounded-[26px] border border-[var(--border)] p-9 sm:p-10"
        >
          <div
            class="grid gap-9 sm:grid-cols-[minmax(0,0.82fr)_minmax(0,1fr)] sm:gap-9"
          >
            <div>
              <h2>
                <img
                  src="/meadow-logo.svg"
                  alt="Meadow"
                  width="113"
                  height="26"
                  class="block h-[26px] w-auto opacity-[0.86] [filter:brightness(0)]"
                />
              </h2>
              <p
                class="mt-2.5 text-[14px] leading-[1.6] text-[var(--muted-foreground)]"
              >
                All the joy of finding something unexpected. Free, forever.
              </p>
              <p
                class="mt-8 text-[12.5px] leading-[1.6] text-[var(--muted-foreground)]"
              >
                This is what the beta is. Free now, and free after it.
              </p>
            </div>
            <ul
              class="flex list-none flex-col gap-4 p-0 sm:border-l sm:border-[var(--border)] sm:pl-9"
            >
              <li
                v-for="feature in freeFeatures"
                :key="feature"
                class="flex items-start gap-2.5 text-[14px] leading-[1.45]"
              >
                <CircleCheck
                  :size="18"
                  class="mt-px shrink-0 text-[var(--primary)]"
                />{{ feature }}
              </li>
            </ul>
          </div>
        </article>
      </div>
    </div>

    <p
      class="mt-12 max-w-[460px] text-[11px] leading-[1.9] text-[var(--muted-foreground)]"
    >
      Meadow is in public beta on TestFlight and is not yet on the App Store. The beta contains no
      subscription at all, so nothing on this page can be bought today. Prices shown are the planned pricing once the beta ends and
      may change before then. The founding-planter terms above will not.
      Introductory offer is for eligible new subscribers on the monthly plan;
      one offer per subscription group per Apple Account. Playlist export
      requires an Apple Music subscription. Subscriptions are managed in the iOS
      app through Apple.
    </p>
  </main>
</template>
