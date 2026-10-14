<script setup lang="ts">
import { ArrowRight, Users } from "@lucide/vue";
import { TEAM } from "~/data/team";

/**
 * Who made this.
 *
 * The grid is sized from the list, so one person is centred rather than
 * stranded in the left column of a four-up layout, and a fifth name later
 * needs no layout work.
 */
useMeadowSeo({
  title: "The team — Meadow",
  description: "The people who design and build Meadow.",
});
</script>

<template>
  <main id="main" class="team-page">
    <header class="intro">
      <SectionBadge :icon="Users" class="mx-auto mb-7">The team</SectionBadge>
      <h1
        class="!text-[clamp(32px,3.8vw,48px)] !font-medium !leading-[1.04] tracking-[-0.035em]"
      >
        Who built this.
      </h1>
      <p class="intro-copy">
        <span class="muted">Meadow is made by a very small team.</span>
        Small enough to fit on this page, and to answer your email personally.
      </p>
    </header>

    <section class="grid" :class="`count-${Math.min(TEAM.length, 4)}`" aria-label="The team">
      <BaseTeamCard v-for="member in TEAM" :key="member.id" :member="member" />
    </section>

    <section class="closing">
      <h2 class="closing-title">Want to help build it?</h2>
      <p class="closing-body">
        Meadow is early, and there is more to make than there are hands. If the
        idea appeals to you, say hello.
      </p>
      <a class="button button-primary" href="mailto:support@plantasong.com">
        Get in touch <ArrowRight :size="16" />
      </a>
    </section>
  </main>
</template>

<style scoped>
.team-page {
  width: 100%;
  max-width: 1104px;
  margin-inline: auto;
  padding: 72px 40px 48px;
}

/* Centred over the grid, as in the reference: a left-aligned heading above a
   centred card reads as two unrelated blocks. */
.intro {
  max-width: 620px;
  margin-inline: auto;
  text-align: center;
}

.intro-copy {
  margin: 22px auto 0;
  max-width: 540px;
  font-size: 17px;
  line-height: 1.65;
}

.muted {
  color: var(--muted-foreground);
}

/*
 * One column per person up to four, then wrap. `auto-fit` alone would stretch
 * a single card across the page; naming the count keeps one person the size of
 * one person.
 */
.grid {
  display: grid;
  justify-content: center;
  gap: 56px 40px;
  margin-top: 64px;
}

.count-1 {
  grid-template-columns: minmax(0, 360px);
}

.count-2 {
  grid-template-columns: repeat(2, minmax(0, 300px));
}

.count-3 {
  grid-template-columns: repeat(3, minmax(0, 260px));
}

.count-4 {
  grid-template-columns: repeat(auto-fit, minmax(220px, 250px));
}

.closing {
  margin-top: 88px;
  padding-top: 48px;
  border-top: 1px solid var(--border);
  text-align: center;
}

.closing-title {
  margin: 0;
  font-size: clamp(24px, 2.6vw, 30px);
  font-weight: 500;
  letter-spacing: -0.03em;
}

.closing-body {
  max-width: 420px;
  margin: 12px auto 24px;
  color: var(--muted-foreground);
  font-size: 14px;
  line-height: 1.8;
}

@media (max-width: 900px) {
  .team-page {
    padding: 52px 24px 40px;
  }
  .grid {
    gap: 48px 28px;
    margin-top: 48px;
  }
  .count-3,
  .count-4 {
    grid-template-columns: repeat(auto-fit, minmax(200px, 240px));
  }
}

@media (max-width: 520px) {
  .grid {
    grid-template-columns: minmax(0, 1fr);
  }
}
</style>
