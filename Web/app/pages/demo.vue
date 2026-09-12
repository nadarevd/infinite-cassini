<script setup lang="ts">
import { MapPin, Music2, Search, Sprout } from "@lucide/vue";

useSeoMeta({
  title: "Demo — Meadow",
  description:
    "Try the Meadow loop in your browser: search a song, plant it on a map, and find what other people left behind.",
});

// Placeholder. The real demo is specced in ../../docs/demo.md — this page
// exists so the nav link resolves and the route is reserved.
const steps = [
  {
    icon: Search,
    title: "Search a song",
    body: "Pick from a small, hand-chosen catalogue. No account, no Apple Music.",
  },
  {
    icon: MapPin,
    title: "Plant it somewhere",
    body: "Drop it on the map at a set location, with a note if you want one.",
  },
  {
    icon: Sprout,
    title: "Walk to a seed",
    body: "Move around the map. Seeds only open up when you are close enough.",
  },
  {
    icon: Music2,
    title: "Collect it",
    body: "Take the song. It joins a garden that lasts as long as the tab does.",
  },
];
</script>

<template>
  <main id="main" class="content-page">
    <SectionBadge :icon="Sprout" class="mb-7">Demo</SectionBadge>
    <h1
      class="!text-[clamp(34px,3.9vw,50px)] !font-medium !leading-[1.04] tracking-[-0.035em]"
    >
      Meadow, without<br />leaving your desk.
    </h1>
    <p class="mt-7 max-w-[520px] text-[17px] leading-[1.6]">
      <span class="text-[var(--muted-foreground)]"
        >The app is built for walking, so a browser can only ever be a
        rehearsal.</span
      >
      This one runs the whole loop — search, plant, discover, collect — on a map
      you move by hand.
    </p>

    <div class="mt-14 grid gap-5 sm:grid-cols-2 lg:grid-cols-4">
      <div
        v-for="step in steps"
        :key="step.title"
        class="rounded-2xl border border-[var(--border)] p-6"
      >
        <component :is="step.icon" :size="20" class="text-[var(--primary)]" />
        <h2 class="mt-5 !text-[16px] !font-medium">{{ step.title }}</h2>
        <p
          class="mt-2 text-[14px] leading-[1.6] text-[var(--muted-foreground)]"
        >
          {{ step.body }}
        </p>
      </div>
    </div>

    <p
      class="mt-12 rounded-2xl bg-[#f4f5f1] px-6 py-5 text-[14px] leading-[1.7] text-[var(--muted-foreground)]"
    >
      Not built yet. Nothing here talks to a server, and nothing you do in the
      demo will leave the tab you do it in.
    </p>
  </main>
</template>
