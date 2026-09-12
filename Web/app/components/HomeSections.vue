<script setup lang="ts">
import {
  ArrowRight,
  Check,
  Flower2,
  Footprints,
  MessageCircle,
  Music2,
  Plus,
  Sprout,
  TreeDeciduous,
} from "@lucide/vue";
import SongBubbleCarousel from "~/components/SongBubbleCarousel.vue";

const garden = useState<string[]>("example-garden", () => []);
const billing = ref("monthly");
const questions = [
  {
    title: "What is a seed?",
    answer:
      "A seed is a song someone plants at their real location, with an optional personal note. You can discover it within 200 metres, hear a 30-second preview, and collect it when you are within 25 metres.",
  },
  {
    title: "Do I need an Apple Music subscription?",
    answer:
      "No. Meadow’s Preview Catalog works without an Apple Music subscription. An Apple Music subscription is required to use the Apple Music catalogue provider and export playlists with Meadow+.",
  },
  {
    title: "Is collecting really free?",
    answer:
      "Yes. There is no daily collecting limit and no garden cap. Free accounts also get five plants each week, and those seeds stay in the world for seven days.",
  },
  {
    title: "Can I browse songs in another city?",
    answer:
      "No. You have to be physically nearby to discover a seed. Meadow is made for finding music by going to the places where people left it.",
  },
  {
    title: "What happens when a seed expires?",
    answer:
      "It disappears from the discovery map, but anyone who collected it keeps it in their garden. Free seeds last seven days; seeds planted with Meadow+ last thirty days.",
  },
  {
    title: "When can I get Meadow?",
    answer:
      "Meadow is coming to iOS. There is no public App Store listing yet. Request launch updates to hear when it is available. Android is not currently planned.",
  },
];
</script>

<template>
  <div class="home-sections">

    <section
      id="inside-meadow"
      class="song-showcase section-inner"
      aria-labelledby="showcase-title"
    >
      <div class="section-heading">
        <h2 id="showcase-title">
          Less searching.<br /><span>More stumbling.</span>
        </h2>
        <p>Collect seeds: songs meaningfully placed by people like you.</p>
      </div>
      <SongBubbleCarousel />
    </section>


    <section
      class="garden-section section-inner"
      aria-labelledby="garden-title"
    >
      <div class="garden-art" aria-label="Your example music garden">
        <img
          class="album album-one"
          :class="{ 'album-collected': garden.includes('pinkwhite') }"
          src="/images/pinkwhite.jpg"
          alt="Blonde by Frank Ocean"
          width="200"
          height="200"
          loading="lazy"
        /><img
          class="album album-two"
          :class="{ 'album-collected': garden.includes('lovemaze') }"
          src="/images/lovemaze.jpg"
          alt="Love Yourself: Tear by BTS"
          width="220"
          height="220"
          loading="lazy"
        /><img
          class="album album-three"
          :class="{ 'album-collected': garden.includes('volumealpha') }"
          src="/images/volumealpha.jpg"
          alt="Minecraft Volume Alpha by C418"
          width="200"
          height="200"
          loading="lazy"
        />
      </div>
      <div class="garden-copy">
        <p class="eyebrow">Your garden, your story</p>
        <h2 id="garden-title">Keep the songs.<br />Remember the wandering.</h2>
        <p>
          A collection that sounds like everywhere you’ve been. Search your
          finds, revisit an artist, and watch your own little corner of Meadow
          grow.
        </p>
        <ul>
          <li><Check :size="18" />Unlimited collecting. No garden cap.</li>
          <li><Check :size="18" />Your collected seeds stay yours.</li>
          <li><Check :size="18" />Search by song, artist, or album.</li>
        </ul>
        <NuxtLink to="/features#garden" class="inline-link"
          >Make room for a new favorite <ArrowRight :size="17"
        /></NuxtLink>
      </div>
    </section>

    <section id="plans" class="pricing-band" aria-labelledby="plans-title">
      <div class="section-inner">
        <div class="pricing-heading">
          <div class="section-heading">
            <p class="eyebrow">Room to grow</p>
            <h2 id="plans-title">
              Free is for finding.<br /><span>Meadow+ is for planting.</span>
            </h2>
          </div>
          <div
            class="billing-toggle"
            role="group"
            aria-label="Meadow+ billing period"
          >
            <button
              :aria-pressed="billing === 'monthly'"
              @click="billing = 'monthly'"
            >
              Monthly</button
            ><button
              :aria-pressed="billing === 'yearly'"
              @click="billing = 'yearly'"
            >
              Yearly <span>Save 48%</span>
            </button>
          </div>
        </div>
        <div class="home-plans">
          <article>
            <p class="plan-name"><Sprout :size="21" /> Meadow</p>
            <h3>For every explorer.</h3>
            <div class="plan-price">$0<span> / forever</span></div>
            <p>Everything you need to find your people through their music.</p>
            <ul>
              <li><Check :size="17" />Unlimited discovery and collecting</li>
              <li><Check :size="17" />5 plants a week, lasting 7 days</li>
              <li><Check :size="17" />Your permanent garden</li>
              <li><Check :size="17" />Community, comments, and profiles</li>
            </ul>
            <AppStoreLink class="button button-ghost"
              >Start with a little curiosity <ArrowRight :size="16"
            /></AppStoreLink>
          </article>
          <article class="plus-plan">
            <p class="plan-name">
              <TreeDeciduous :size="21" /> Meadow+<span class="plan-tag"
                >A little more possibility</span
              >
            </p>
            <h3>For the songs you leave.</h3>
            <div class="plan-price" aria-live="polite">
              {{ billing === "monthly" ? "$3.99" : "$24.99"
              }}<span> / {{ billing === "monthly" ? "month" : "year" }}</span>
            </div>
            <p>
              {{
                billing === "monthly"
                  ? "$0.99 for your first month, for eligible new subscribers."
                  : "Billed yearly. About $2.08 per month."
              }}
            </p>
            <ul>
              <li><Check :size="17" />Unlimited plants, lasting 30 days</li>
              <li><Check :size="17" />Export your garden to Apple Music</li>
              <li><Check :size="17" />Month, 6-month, and year stats</li>
              <li><Check :size="17" />Gold, Neon, and Vinyl markers</li>
            </ul>
            <AppStoreLink class="button button-primary"
              >Leave a little more <ArrowRight :size="16"
            /></AppStoreLink>
          </article>
        </div>
        <p class="price-disclosure">
          Subscriptions are purchased in the iOS app. Playlist export requires
          Apple Music. Monthly introductory offer is subject to eligibility; one
          per subscription group per Apple Account.
          <NuxtLink to="/pricing"
            >All plan details <ArrowRight :size="13"
          /></NuxtLink>
        </p>
      </div>
    </section>

    <section class="faq-section section-inner" aria-labelledby="faq-title">
      <div>
        <p class="eyebrow">Before you head out</p>
        <h2 id="faq-title">A few good<br />questions.</h2>
        <p>Something else on your mind?</p>
        <a class="inline-link" href="mailto:admin@plantasong.com"
          >Say hello <ArrowRight :size="16"
        /></a>
      </div>
      <div class="faq-list">
        <details v-for="question in questions" :key="question.title">
          <summary>{{ question.title }}<Plus :size="18" /></summary>
          <p>{{ question.answer }}</p>
        </details>
      </div>
    </section>
  </div>
</template>

<style scoped>
.home-sections {
  margin-top: 0;
  text-align: left;
}
.song-showcase {
  padding-block: 90px 70px;
}
.song-showcase .section-heading {
  text-align: center;
}
.song-showcase .section-heading > p {
  max-width: 520px;
  margin: 18px auto 0;
  color: var(--muted-foreground);
  font-size: 14px;
  line-height: 1.7;
}
@media (max-width: 600px) {
  .song-showcase.section-inner {
    padding-inline: 12px;
  }
}
.section-inner {
  width: 100%;
  max-width: 1104px;
  padding-inline: 40px;
  margin-inline: auto;
}
h2 {
  font-size: 42px;
  font-weight: 500;
  line-height: 1.18;
  text-wrap: balance;
}
h2 span {
  color: var(--primary);
}
.inline-link {
  display: inline-flex;
  align-items: center;
  gap: 12px;
  color: var(--primary);
  font-size: 13px;
  font-weight: 500;
  line-height: 1.6;
}
.inline-link:hover {
  text-decoration: underline;
  text-underline-offset: 5px;
}
.intro-band {
  border-block: 1px solid var(--border);
}
.intro-inner {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 32px;
  padding-block: 34px;
}
.intro-inner p {
  font-size: 16px;
  line-height: 1.7;
  color: var(--muted-foreground);
  margin: 0;
}
.intro-inner strong {
  color: var(--foreground);
  font-weight: 500;
}
.intro-inner > div {
  display: flex;
  gap: 32px;
}
.intro-inner span {
  display: flex;
  gap: 9px;
  align-items: center;
  font-size: 12px;
}
.intro-inner svg {
  color: var(--primary);
}
.showcase {
  padding-block: 100px 80px;
}
.showcase .section-heading {
  text-align: center;
}
.showcase-tabs {
  display: flex;
  justify-content: center;
  gap: 8px;
  width: fit-content;
  max-width: 100%;
  padding: 5px;
  margin: 32px auto 28px;
  background: #eff2ed;
  border: 1px solid #e3e8df;
  border-radius: 999px;
}
.showcase-tabs button {
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 8px;
  min-height: 42px;
  padding: 10px 22px;
  background: transparent;
  border: 0;
  border-radius: 999px;
  font-size: 13px;
}
.showcase-tabs button[aria-selected="true"] {
  background: white;
  color: #28763a;
  box-shadow: 0 2px 6px #203a2010;
}
.showcase-content {
  display: grid;
  grid-template-columns: 1fr 1fr;
  align-items: center;
  gap: 64px;
  min-height: 650px;
}
.showcase-copy h3 {
  font-size: 32px;
  line-height: 1.3;
  font-weight: 500;
  white-space: pre-line;
  margin: 20px 0;
}
.section-number {
  color: #98a294;
  font-size: 11px;
}
.showcase-copy > p,
.planting-copy > p:not(.eyebrow),
.garden-copy > p:not(.eyebrow) {
  font-size: 15px;
  line-height: 1.9;
  color: var(--muted-foreground);
}
.local-rule {
  display: flex;
  align-items: flex-start;
  gap: 12px;
  padding: 20px 0;
  border-block: 1px solid var(--border);
  margin: 25px 0;
  font-size: 12px;
  line-height: 1.8;
}
.local-rule svg {
  color: var(--primary);
  flex-shrink: 0;
  margin-top: 2px;
}
.app-stage {
  min-width: 0;
  display: flex;
  justify-content: center;
  align-items: center;
  height: 650px;
}
.map-phone {
  height: 614px;
  width: 300px;
  object-fit: contain;
  max-width: 100%;
}
.app-example {
  width: 300px;
  height: 614px;
  flex-shrink: 0;
  background: #121a17;
  color: #fff;
  border: 7px solid #242826;
  border-radius: 42px;
  padding: 16px 16px 20px;
  overflow: hidden;
  box-shadow: 0 18px 40px #16312415;
}
.phone-top {
  height: 36px;
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  font-size: 11px;
  position: relative;
  padding: 2px 4px;
}
.island {
  width: 100px;
  height: 25px;
  background: #000;
  position: absolute;
  left: 50%;
  top: -5px;
  transform: translateX(-50%);
  border-radius: 99px;
}
.example-topline {
  display: flex;
  justify-content: space-between;
  font-size: 9px;
  color: #a4b9ad;
  margin: 20px 0 17px;
}
.example-topline > span:first-child {
  display: flex;
  align-items: center;
  gap: 5px;
}
.seed-art {
  display: block;
  width: 155px;
  height: 155px;
  border-radius: 8px;
  margin: 0 auto 18px;
}
.seed-example h4 {
  font-size: 24px;
  font-weight: 500;
  text-align: center;
  margin: 0;
}
.artist {
  margin: 6px 0 20px;
  text-align: center;
  color: #b0bcb6;
  font-size: 14px;
}
.seed-stats {
  display: flex;
  justify-content: space-around;
  border-block: 1px solid #ffffff20;
  padding: 15px 0;
}
.seed-stats div {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 5px;
}
.seed-stats strong {
  font-size: 16px;
  font-weight: 500;
}
.seed-stats span {
  font-size: 9px;
  color: #a4b9ad;
}
blockquote {
  font-size: 13px;
  color: #d3e7d7;
  margin: 20px 0;
  text-align: center;
}
.collect-button {
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 8px;
  min-height: 44px;
  width: 100%;
  border: 1px solid #5bcc8960;
  background: #3cce8130;
  color: #72e5a1;
  border-radius: 999px;
  font-size: 13px;
}
.collect-button:disabled {
  cursor: default;
  background: #3cce8114;
}
.example-caption {
  text-align: center;
  color: #a4b9ad;
  font-size: 9px;
  line-height: 1.6;
  margin-top: 12px;
}
.feed-example {
  background: #080a09;
}
.feed-title {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 12px 2px 20px;
}
.feed-scope {
  display: flex;
  justify-content: space-between;
  border-bottom: 1px solid #ffffff25;
  padding-bottom: 14px;
  font-size: 12px;
  color: #919c96;
}
.feed-scope strong {
  display: flex;
  align-items: center;
  gap: 4px;
  color: #fff;
  font-weight: 500;
}
.example-post {
  display: grid;
  grid-template-columns: 28px minmax(0, 1fr);
  gap: 8px;
  padding: 14px 0;
  border-bottom: 1px solid #ffffff20;
}
.avatar {
  display: grid;
  place-items: center;
  width: 28px;
  height: 28px;
  border-radius: 50%;
  background: #29483a;
  color: #97cfaa;
}
.avatar.lilac {
  background: #363040;
  color: #d9c9eb;
}
.example-post p {
  font-size: 11px;
  line-height: 1.6;
  margin: 0 0 10px;
}
.example-post .post-author {
  font-size: 10px;
  font-weight: 500;
}
.post-author span {
  font-size: 9px;
  font-weight: 400;
  color: #94a198;
}
.post-reactions {
  display: flex;
  gap: 24px;
  margin-top: 14px;
  color: #8ea698;
}
.post-reactions span {
  display: flex;
  align-items: center;
  gap: 6px;
  font-size: 10px;
}
.post-reactions span:last-child {
  color: #ec7390;
}
.plant-label {
  display: flex;
  align-items: center;
  gap: 5px;
  color: #95a79b;
}
.feed-track {
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 8px;
  background: #ffffff10;
  border-radius: 6px;
}
.feed-track img {
  border-radius: 4px;
  width: 42px;
  height: 42px;
}
.feed-track div {
  display: flex;
  flex-direction: column;
  gap: 5px;
  font-size: 11px;
}
.feed-track strong {
  font-weight: 500;
}
.feed-track span {
  color: #94a198;
  font-size: 10px;
}
.planting-band {
  background: #f0f5ed;
  border-block: 1px solid #e4ebdf;
}
.planting-inner {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 80px;
  padding-block: 80px;
  align-items: center;
}
.planting-copy .inline-link {
  margin-top: 15px;
}
.planting-steps {
  list-style: none;
  padding: 0;
  margin: 0;
}
.planting-steps li {
  display: flex;
  align-items: flex-start;
  gap: 20px;
  padding: 26px 0;
  border-bottom: 1px solid #d8e2d0;
}
.planting-steps li:first-child {
  border-top: 1px solid #d8e2d0;
}
.planting-steps li > span {
  font-size: 11px;
  color: #7f9375;
  padding-top: 5px;
}
.planting-steps li > svg {
  margin-left: auto;
  color: #688a5c;
  flex-shrink: 0;
}
.planting-steps h3 {
  font-size: 19px;
  font-weight: 500;
  margin: 0 0 8px;
}
.planting-steps p {
  font-size: 13px;
  line-height: 1.8;
  margin: 0;
  color: #788370;
}
.garden-section {
  display: grid;
  grid-template-columns: 1fr 1fr;
  align-items: center;
  gap: 64px;
  padding-block: 110px;
}
.garden-art {
  height: 380px;
  position: relative;
  min-width: 0;
}
.album {
  position: absolute;
  width: 43%;
  height: auto;
  aspect-ratio: 1;
  object-fit: cover;
  box-shadow: 0 16px 28px #1d2c231f;
  border-radius: 5px;
  transform: rotate(var(--album-tilt));
  animation: album-float 6s ease-in-out infinite;
  animation-delay: var(--album-phase);
  will-change: transform;
}
@keyframes album-float {
  0%,
  100% {
    transform: translateY(0) rotate(var(--album-tilt));
  }
  50% {
    transform: translateY(-14px) rotate(var(--album-tilt));
  }
}
@media (prefers-reduced-motion: reduce) {
  .album {
    animation: none;
  }
}
.album-collected {
  outline: 3px solid #75ad67;
  outline-offset: 5px;
}
@media (min-width: 1024px) and (min-height: 850px) and (prefers-reduced-motion: no-preference) {
  .showcase {
    height: 2200px;
    padding-block: 40px;
  }
  .showcase-pin {
    position: sticky;
    top: 24px;
  }
  .showcase .section-heading h2 {
    font-size: 34px;
  }
  .showcase-tabs {
    margin-block: 20px 10px;
  }
  .showcase-content {
    min-height: 620px;
  }
  .app-stage {
    height: 620px;
  }
}
.album-one {
  --album-tilt: -12deg;
  --album-phase: 0s;
  left: 0;
  top: 50px;
}
.album-two {
  --album-tilt: 5deg;
  --album-phase: -2s;
  width: 48%;
  left: 27%;
  top: 22px;
  z-index: 2;
}
.album-three {
  --album-tilt: 14deg;
  --album-phase: -4s;
  right: 0;
  top: 115px;
  z-index: 3;
}
.garden-label {
  position: absolute;
  display: flex;
  align-items: center;
  gap: 9px;
  bottom: 8px;
  left: 15%;
  font-size: 12px;
  color: #648458;
}
.garden-copy ul,
.home-plans ul {
  list-style: none;
  margin: 24px 0;
  padding: 0;
}
.garden-copy li,
.home-plans li {
  display: flex;
  align-items: flex-start;
  gap: 10px;
  font-size: 13px;
  line-height: 1.8;
  margin: 12px 0;
}
.garden-copy li svg,
.home-plans li svg {
  color: var(--primary);
  flex-shrink: 0;
  margin-top: 3px;
}
.pricing-band {
  padding-block: 80px;
  background: #f5f5f1;
  border-block: 1px solid #e7e8df;
}
.pricing-heading {
  display: flex;
  justify-content: space-between;
  align-items: flex-end;
  gap: 28px;
}
.billing-toggle {
  display: flex;
  gap: 3px;
  padding: 4px;
  border: 1px solid #dddeda;
  border-radius: 999px;
  flex-shrink: 0;
}
.billing-toggle button {
  min-height: 40px;
  padding: 9px 15px;
  border: 0;
  border-radius: 999px;
  background: transparent;
  font-size: 12px;
}
.billing-toggle button[aria-pressed="true"] {
  background: #fff;
  box-shadow: 0 2px 5px #1a25130d;
}
.billing-toggle span {
  font-size: 9px;
  color: var(--primary);
  margin-left: 4px;
}
.home-plans {
  display: grid;
  grid-template-columns: 1fr 1fr;
  margin-top: 45px;
  border-block: 1px solid #dbdfd4;
}
.home-plans article {
  padding: 36px 44px 36px 0;
  min-width: 0;
}
.home-plans article + article {
  border-left: 1px solid #dbdfd4;
  padding: 36px 0 36px 44px;
}
.plan-name {
  display: flex;
  align-items: center;
  gap: 8px;
  font-size: 16px;
  font-weight: 500;
  color: #427634;
  margin: 0 0 22px;
}
.plan-tag {
  margin-left: auto;
  font-size: 10px;
  font-weight: 400;
  color: #8c845f;
}
.home-plans h3 {
  font-size: 25px;
  font-weight: 500;
  margin: 0;
}
.plan-price {
  font-size: 46px;
  font-weight: 500;
  margin: 20px 0 10px;
  font-variant-numeric: tabular-nums;
}
.plan-price span {
  font-size: 12px;
  color: var(--muted-foreground);
  font-weight: 400;
}
.home-plans article > p:not(.plan-name) {
  font-size: 13px;
  color: var(--muted-foreground);
  line-height: 1.8;
  min-height: 47px;
}
.home-plans .button {
  min-height: 46px;
}
.price-disclosure {
  font-size: 10px;
  line-height: 1.9;
  color: var(--muted-foreground);
  max-width: 760px;
  margin-top: 22px;
}
.price-disclosure a {
  color: #3d783b;
  display: inline-flex;
  gap: 4px;
  align-items: center;
}
.faq-section {
  display: grid;
  grid-template-columns: 1fr 1.5fr;
  gap: 80px;
  padding-block: 100px;
}
.faq-section > div > p:not(.eyebrow) {
  color: var(--muted-foreground);
  font-size: 13px;
  margin-top: 25px;
}
.faq-list details {
  border-bottom: 1px solid var(--border);
}
.faq-list details:first-child {
  border-top: 1px solid var(--border);
}
.faq-list summary {
  list-style: none;
  cursor: pointer;
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 16px;
  padding: 22px 0;
  font-size: 14px;
  line-height: 1.6;
}
.faq-list summary::-webkit-details-marker {
  display: none;
}
.faq-list summary svg {
  flex-shrink: 0;
  color: #7b9073;
  transition: transform 180ms;
}
.faq-list details[open] summary svg {
  transform: rotate(45deg);
}
.faq-list details p {
  margin: 0 24px 22px 0;
  color: var(--muted-foreground);
  line-height: 1.9;
  font-size: 13px;
}
.closing-band {
  background: #eaf3e5;
  border-block: 1px solid #dce9d4;
}
.closing-inner {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 40px;
  padding-block: 70px;
}
.closing-inner h2 {
  font-size: 36px;
}
.closing-inner p:not(.eyebrow) {
  font-size: 14px;
  color: #708267;
  margin-bottom: 0;
}
.closing-inner .button {
  flex-shrink: 0;
  padding: 16px 26px;
}
@media (max-width: 1023px) {
  .intro-inner {
    align-items: flex-start;
  }
  .intro-inner > div {
    flex-direction: column;
    gap: 15px;
  }
  .showcase-content,
  .garden-section {
    gap: 32px;
  }
  .planting-inner,
  .faq-section {
    gap: 40px;
  }
  .pricing-heading {
    align-items: flex-start;
    flex-direction: column;
  }
  .plan-tag {
    display: none;
  }
}
@media (max-width: 767px) {
  .home-sections {
    margin-top: 0;
  }
  .section-inner {
    padding-inline: 24px;
  }
  h2 {
    font-size: 32px;
  }
  .intro-inner {
    flex-direction: column;
    gap: 24px;
    padding-block: 28px;
  }
  .intro-inner > div {
    gap: 18px;
  }
  .showcase {
    padding-block: 64px 48px;
  }
  .showcase-tabs {
    gap: 0;
    margin-block: 25px;
    width: 100%;
    max-width: 350px;
  }
  .showcase-tabs button {
    padding: 9px 12px;
    gap: 6px;
    font-size: 12px;
    flex: 1;
  }
  .showcase-content {
    grid-template-columns: 1fr;
    gap: 20px;
    min-height: 0;
  }
  .showcase-copy h3 {
    font-size: 27px;
  }
  .showcase-copy > p {
    font-size: 14px;
  }
  .app-stage {
    height: 650px;
  }
  .app-example {
    max-width: 100%;
  }
  .planting-inner {
    grid-template-columns: 1fr;
    gap: 30px;
    padding-block: 56px;
  }
  .garden-section {
    grid-template-columns: 1fr;
    gap: 20px;
    padding-block: 60px;
  }
  .garden-art {
    width: 100%;
    max-width: 390px;
    height: 330px;
    margin-inline: auto;
  }
  .garden-label {
    bottom: 0;
  }
  .garden-copy {
    order: -1;
  }
  .pricing-band {
    padding-block: 56px;
  }
  .home-plans {
    grid-template-columns: 1fr;
    margin-top: 30px;
  }
  .home-plans article {
    padding: 30px 0;
  }
  .home-plans article + article {
    border-left: 0;
    border-top: 1px solid #dbdfd4;
    padding: 30px 0;
  }
  .home-plans article > p:not(.plan-name) {
    min-height: 0;
  }
  .faq-section {
    grid-template-columns: 1fr;
    gap: 30px;
    padding-block: 60px;
  }
  .closing-inner {
    flex-direction: column;
    align-items: flex-start;
    gap: 28px;
    padding-block: 54px;
  }
  .closing-inner h2 {
    font-size: 30px;
  }
}
@media (max-width: 359px) {
  .section-inner {
    padding-inline: 18px;
  }
  .showcase-tabs button {
    padding-inline: 9px;
  }
  .app-example {
    padding-inline: 12px;
  }
  .showcase-copy h3 {
    font-size: 25px;
  }
  .garden-art {
    height: 290px;
  }
}
</style>
