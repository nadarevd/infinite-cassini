<script setup lang="ts">
/**
 * The Meadow+ sheet: the one bold element on /pricing.
 *
 * Prices and the promise follow docs/marketing/facts.md (F25, X7, X19).
 * The website sells nothing (Meadow+ is bought in the app, through Apple), so
 * the plan cards only toggle a visual selection and the button follows CTA_URL.
 * Founding membership closed in October 2026; the line under the button is for
 * the people who have it, not an offer.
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
        src="/images/sky/pricing-sheet-sky.jpg"
        alt=""
        width="1680"
        height="1140"
        fetchpriority="high"
      />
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

      <AppStoreLink class="join">Get Meadow on the App Store</AppStoreLink>

      <p class="promise">
        Meadow is free to download. Meadow+ is sold by Apple in the app and renews
        automatically until you cancel. Founding members from the beta keep
        Meadow+ for as long as Meadow offers it.
      </p>
      <p class="links">
        Prices in USD ·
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
  height: auto;
  aspect-ratio: 560 / 380;
}

.sky img {
  width: 100%;
  height: 100%;
  object-fit: cover;
  object-position: 50% 0;
}

/* Sky, clouds and the fade into white are one image exported from the
   Figma sheet at 3x, so the web card matches the design exactly. */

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
