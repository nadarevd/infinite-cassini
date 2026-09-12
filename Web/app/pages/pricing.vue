<script setup lang="ts">
import { ArrowUpRight, CircleCheck, Plus, Tag } from "@lucide/vue";

useSeoMeta({
  title: "Pricing — Meadow",
  description:
    "Collecting is free forever. Meadow+ is $3.99 per month or $24.99 per year, for the people who leave the songs.",
});

const annually = ref(false);

const plusFeatures = [
  "Unlimited planting",
  "Seeds live for 30 days",
  "Apple Music playlist export",
  "Month, 6-month, and year stats",
  "Gold, Neon, and Vinyl markers",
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
    title: "Is collecting really free?",
    answer:
      "Yes. There is no daily collecting limit and no garden cap. Free accounts also get five plants each week, and those seeds stay in the world for seven days.",
  },
  {
    title: "Do I need an Apple Music subscription?",
    answer:
      "No. Meadow’s Preview Catalog works without one. An Apple Music subscription is required only to use the Apple Music catalogue provider and to export playlists with Meadow+.",
  },
  {
    title: "Can I cancel whenever I want?",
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
          Collecting is free.<br />Forever.
        </h1>
        <p class="mt-7 max-w-[430px] text-[17px] leading-[1.6]">
          <span class="text-[var(--muted-foreground)]"
            >Meadow+ is for the people who leave the songs.</span
          >
          A little more room to plant, grow, and make a place your own.
        </p>

        <div class="mt-11 flex flex-col gap-2.5">
          <details
            v-for="question in questions"
            :key="question.title"
            class="group rounded-2xl bg-[#f4f5f1] px-5 py-4"
          >
            <summary
              class="flex cursor-pointer list-none items-start gap-3 text-[15px] [&::-webkit-details-marker]:hidden"
            >
              <Plus
                :size="17"
                class="mt-0.5 shrink-0 text-[var(--muted-foreground)] transition-transform duration-200 group-open:rotate-45"
              />
              {{ question.title }}
            </summary>
            <p
              class="mt-3 pl-8 text-[13px] leading-[1.8] text-[var(--muted-foreground)]"
            >
              {{ question.answer }}
            </p>
          </details>
        </div>
      </div>

      <div>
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
              >Billed annually — save 48%</span
            >
          </div>

          <article
            class="rounded-[20px] bg-white p-7 shadow-[0_4px_20px_#1d2c230d] sm:p-8"
          >
            <div
              class="grid gap-9 sm:grid-cols-[minmax(0,0.82fr)_minmax(0,1fr)] sm:gap-9"
            >
              <div class="min-w-0">
                <h2 class="!text-[21px] !font-medium">Meadow+</h2>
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
                <AppStoreLink
                  class="button button-primary mt-8 whitespace-nowrap"
                  >Get Meadow+ <ArrowUpRight :size="16"
                /></AppStoreLink>
              </div>
              <ul
                class="flex list-none flex-col gap-4 p-0 sm:border-l sm:border-[var(--border)] sm:pl-9"
              >
                <li
                  v-for="feature in plusFeatures"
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

        <article
          class="mt-4 rounded-[26px] border border-[var(--border)] p-9 sm:p-10"
        >
          <div
            class="grid gap-9 sm:grid-cols-[minmax(0,0.82fr)_minmax(0,1fr)] sm:gap-9"
          >
            <div>
              <h2 class="!text-[21px] !font-medium">Meadow</h2>
              <p
                class="mt-2.5 text-[14px] leading-[1.6] text-[var(--muted-foreground)]"
              >
                All the joy of finding something unexpected. Free, forever.
              </p>
              <AppStoreLink class="button button-ghost mt-8 whitespace-nowrap"
                >Get Meadow <ArrowUpRight :size="16"
              /></AppStoreLink>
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
      Introductory offer is for eligible new subscribers on the monthly plan;
      one offer per subscription group per Apple Account. Playlist export
      requires an Apple Music subscription. Subscriptions are managed in the iOS
      app through Apple.
    </p>
  </main>
</template>
