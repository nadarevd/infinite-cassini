<script setup lang="ts">
/**
 * The Meadow+ sheet: the one bold element on /pricing.
 *
 * Prices and the promise follow docs/marketing/facts.md (F25, X7, X19).
 * Nothing is sold during the beta, so the plan cards only toggle a visual
 * selection and the button joins the beta like every other CTA.
 *
 * The "Free:" column follows Meadow/docs/PRICING.md. Free accounts have no
 * background auto-plant at all, so that row says "Not included" rather than
 * quoting the foreground cap (X19 keeps auto-plant caps off the site).
 */
const rows = [
  { plus: "Plant without a daily limit", free: "Free: 3 a day" },
  { plus: "Seeds last 30 days", free: "Free: 5 days" },
  { plus: "Auto-plant in the background", free: "Free: not included" },
  { plus: "Stats for every year", free: "Free: Day and Week" },
];

const plans = [
  { id: "yearly", name: "Yearly", price: "$35.99", note: "$3.00/mo · 1 week free", pill: "Save 40%" },
  { id: "monthly", name: "Monthly", price: "$4.99", note: "Billed monthly", pill: "" },
] as const;

const selected = ref<"yearly" | "monthly">("yearly");
</script>

<template>
  <article class="sheet">
    <div class="sky" aria-hidden="true">
      <img
        src="/images/sky/noon-800.webp"
        srcset="/images/sky/noon-800.webp 800w, /images/sky/noon-1920.webp 1920w"
        sizes="560px"
        alt=""
        width="800"
        height="1700"
        fetchpriority="high"
      />
      <span class="puff puff-1" />
      <span class="puff puff-2" />
      <span class="puff puff-3" />
      <span class="puff puff-4" />
    </div>

    <div class="body">
      <img class="medal" src="/images/app/badges/meadow-plus.png" alt="Meadow+" width="92" height="92" />

      <h1 class="title">Plant as much as <em>you like.</em></h1>
      <p class="sub">Seeds that last a month, wherever you walk.</p>

      <ul class="rows">
        <li v-for="row in rows" :key="row.plus">
          <span class="row-plus">{{ row.plus }}</span>
          <span class="row-free">{{ row.free }}</span>
        </li>
      </ul>

      <div class="plans" role="radiogroup" aria-label="Plan">
        <button
          v-for="plan in plans"
          :key="plan.id"
          type="button"
          role="radio"
          class="plan"
          :class="{ 'plan--on': selected === plan.id }"
          :aria-checked="selected === plan.id"
          @click="selected = plan.id"
        >
          <span class="plan-head">
            <span class="plan-name">{{ plan.name }}</span>
            <span v-if="plan.pill" class="pill">{{ plan.pill }}</span>
          </span>
          <span class="plan-price">{{ plan.price }}</span>
          <span class="plan-note">{{ plan.note }}</span>
        </button>
      </div>

      <AppStoreLink class="join">Join the beta and get Meadow+</AppStoreLink>

      <p class="promise">
        Nothing is for sale during the beta. Everyone who joins before paid
        launch keeps Meadow+ for as long as Meadow offers it.
      </p>
      <p class="links">
        Prices after paid launch, in USD ·
        <NuxtLink to="/terms">Terms of Use</NuxtLink> ·
        <NuxtLink to="/privacy">Privacy</NuxtLink>
      </p>
    </div>
  </article>
</template>

<style scoped>
@font-face {
  font-family: "Instrument Serif";
  font-style: normal;
  font-weight: 400;
  font-display: swap;
  src: url("/fonts/instrument-serif-latin-400-normal.woff2") format("woff2");
}
@font-face {
  font-family: "Instrument Serif";
  font-style: italic;
  font-weight: 400;
  font-display: swap;
  src: url("/fonts/instrument-serif-latin-400-italic.woff2") format("woff2");
}

.sheet {
  position: relative;
  width: 100%;
  max-width: 560px;
  margin: 0 auto;
  overflow: hidden;
  border-radius: 40px;
  background: #fff;
  /* Neutral and soft: the sheet should lift off the map, not glow. */
  box-shadow:
    0 1px 2px rgb(0 0 0 / 0.04),
    0 24px 60px -12px rgb(0 0 0 / 0.16);
}

.sky {
  position: absolute;
  inset: 0 0 auto;
  height: 330px;
}

.sky img {
  width: 100%;
  height: 100%;
  object-fit: cover;
  object-position: 50% 0;
}

/* A long eased fade so the sky dissolves into the sheet instead of ending. */
.sky::after {
  content: "";
  position: absolute;
  inset: 0;
  background: linear-gradient(
    to bottom,
    rgb(255 255 255 / 0) 30%,
    rgb(255 255 255 / 0.12) 48%,
    rgb(255 255 255 / 0.4) 62%,
    rgb(255 255 255 / 0.72) 76%,
    rgb(255 255 255 / 0.92) 88%,
    #fff 100%
  );
}

/* Cloud puffs that break over the sky's lower edge into the white. */
.puff {
  position: absolute;
  z-index: 1;
  border-radius: 50%;
  background: radial-gradient(closest-side, #fff 55%, rgb(255 255 255 / 0));
}
.puff-1 { left: -40px; bottom: 30px; width: 220px; height: 110px; }
.puff-2 { left: 120px; bottom: 6px; width: 200px; height: 90px; }
.puff-3 { right: 90px; bottom: 18px; width: 230px; height: 100px; }
.puff-4 { right: -50px; bottom: 44px; width: 200px; height: 110px; }

.body {
  position: relative;
  z-index: 2;
  padding: 44px 36px 30px;
  text-align: center;
}

.medal {
  display: block;
  width: 92px;
  height: 92px;
  margin: 0 auto;
}

.title {
  margin: 96px 0 0;
  font-family: "Instrument Serif", Georgia, serif;
  font-size: 54px;
  font-weight: 400;
  line-height: 1;
  letter-spacing: -0.01em;
  color: #111;
  text-wrap: balance;
  max-width: 400px;
  margin-inline: auto;
}

.title em {
  font-style: italic;
}

.sub {
  margin: 12px 0 0;
  font-size: 15px;
  color: #6b6b6b;
}

.rows {
  margin: 26px 0 0;
  padding: 0;
  list-style: none;
  text-align: left;
}

.rows li {
  display: flex;
  justify-content: space-between;
  gap: 16px;
  padding: 12px 0;
  border-bottom: 1px solid #e9e9e6;
  font-size: 14px;
}

.row-plus {
  font-weight: 600;
  color: #111;
}

.row-free {
  color: #6b6b6b;
  white-space: nowrap;
}

.plans {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 12px;
  margin-top: 22px;
}

.plan {
  display: flex;
  flex-direction: column;
  align-items: flex-start;
  gap: 4px;
  padding: 14px 16px;
  border: 1.5px solid #e1e1dd;
  border-radius: 18px;
  background: #fff;
  font: inherit;
  text-align: left;
  color: #111;
  cursor: pointer;
  transition: border-color 160ms ease;
}

.plan--on {
  border-color: #34c759;
}

.plan-head {
  display: flex;
  width: 100%;
  min-height: 22px;
  align-items: center;
  justify-content: space-between;
  gap: 8px;
}

.plan-name {
  font-size: 13px;
  color: #555;
}

.plan--on .plan-name,
.plan--on .plan-note {
  color: #1e8e4e;
}

.pill {
  padding: 2px 8px;
  border-radius: 999px;
  background: #e3f6e7;
  color: #1e8e4e;
  font-size: 11px;
  font-weight: 600;
}

.plan-price {
  font-size: 24px;
  font-weight: 700;
  letter-spacing: -0.01em;
}

.plan-note {
  font-size: 12px;
  color: #6b6b6b;
}

.join {
  display: flex;
  width: 100%;
  align-items: center;
  justify-content: center;
  min-height: 52px;
  margin-top: 18px;
  border-radius: 999px;
  background: #34c759;
  /* A single inner highlight on the top edge, so the button reads as a
     surface without a gradient. */
  box-shadow: inset 0 1px 0 rgb(255 255 255 / 0.35);
  color: #08240f;
  font-size: 16px;
  font-weight: 600;
  text-decoration: none;
  transition: background-color 140ms ease, transform 120ms ease;
}

.join:hover {
  background: #3fd165;
}

.join:active {
  transform: scale(0.97);
}

.promise {
  margin: 18px auto 0;
  max-width: 400px;
  font-size: 13px;
  line-height: 1.55;
  color: #555;
}

.links {
  margin: 12px 0 0;
  font-size: 11.5px;
  color: #888;
}

.links a {
  color: inherit;
}

@media (max-width: 520px) {
  .sheet { border-radius: 32px; }
  .sky { height: 280px; }
  .body { padding: 36px 20px 24px; }
  .medal { width: 76px; height: 76px; }
  .title { margin-top: 84px; font-size: 44px; }
  .rows li { font-size: 13px; }
  .plans { gap: 10px; }
  .plan { padding: 12px; }
  .plan-price { font-size: 21px; }
  .plan-note { font-size: 11px; }
}
</style>
