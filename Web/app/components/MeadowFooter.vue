<script setup lang="ts">
import { Mail } from '@lucide/vue'
const route = useRoute()
const pins = [
  { skin: 'cherry', w: 92 }, { skin: 'vinyl', w: 84 }, { skin: 'sparkle', w: 66 }, { skin: 'metallic', w: 62 },
]
</script>

<template>
  <footer class="meadow-footer">
    <section v-if="route.path === '/'" class="home-invitation" aria-labelledby="footer-invitation-title">
      <div class="home-invitation-inner">
        <div class="closing-copy">
          <h2 id="footer-invitation-title">Every song<br />has a place.</h2>
          <p>What song would you leave here?</p>
          <AppStoreBadge />
          <small>Free on iPhone · Collect as many songs as you like.</small>
        </div>
        <div class="closing-record" aria-hidden="true">
          <div class="record-label">
            <img src="/meadow-logo.svg" alt="" width="154" height="36" />
            <span>Side A</span>
          </div>
        </div>
      </div>
    </section>
    <section v-else class="footer-invitation" aria-labelledby="footer-invitation-title">
      <img v-for="pin in pins" :key="pin.skin" class="invitation-pin" :class="`pin-${pin.skin}`" :style="{ width: `${pin.w}px` }"
        :src="`/images/app/markers/marker-${pin.skin}-sm.webp`" alt="" loading="lazy" aria-hidden="true" />
      <div class="invitation-copy"><h2 id="footer-invitation-title">Meadow is on<br />the App Store.</h2><p>Free to download on iPhone.<br />Collecting is free and unlimited.<br />Free seeds last 5 days.<br />Meadow+ seeds last 30.</p><AppStoreBadge class="invitation-button" /></div>
    </section>
    <div class="footer-content">
      <div class="footer-columns">
        <div class="footer-about"><NuxtLink to="/" class="brand" aria-label="Meadow home"><img src="/meadow-logo.svg" alt="Meadow" width="154" height="36" /></NuxtLink><p>An iOS app for leaving songs<br />in real places.</p><a href="mailto:support@plantasong.com" class="contact-link"><Mail :size="16" /> Say hello</a></div>
        <nav aria-label="Footer company links"><h3>Meadow</h3><NuxtLink to="/">Home</NuxtLink><NuxtLink to="/pricing">Pricing</NuxtLink><NuxtLink to="/team">Team</NuxtLink><NuxtLink to="/resources">Contact</NuxtLink></nav>
        <nav aria-label="Footer product links"><h3>Explore</h3><NuxtLink to="/demo">Try the demo</NuxtLink><NuxtLink to="/examples">Ways to wander</NuxtLink><NuxtLink to="/resources">Questions & answers</NuxtLink><AppStoreLink>Download on the App Store</AppStoreLink><a class="discord-link" v-bind="DISCORD_LINK_ATTRS"><BaseDiscordIcon :size="15" /> Discord community</a></nav>
      </div>
      <div class="footer-legal"><span>Meadow</span><div><NuxtLink to="/privacy">Privacy Policy</NuxtLink><NuxtLink to="/terms">Terms of Use</NuxtLink><a href="mailto:support@plantasong.com">Contact</a></div></div>
    </div>
  </footer>
</template>

<style scoped>
.home-invitation {
  position: relative;
  overflow: hidden;
  background: #d9f3df;
  color: #103c2c;
}
.home-invitation-inner {
  max-width: 1180px;
  margin: auto;
  padding: 96px 40px;
  position: relative;
  text-align: left;
}
.closing-copy h2 {
  margin: 0;
  font-size: clamp(56px, 6vw, 84px);
  line-height: .99;
  font-weight: 700;
  letter-spacing: -.048em;
}
.closing-copy p { margin: 20px 0 30px; font-size: 21px; letter-spacing: -.02em; }
.closing-copy small { display: block; margin-top: 14px; font-size: 14px; }
.closing-record {
  position: absolute;
  left: 77%;
  top: 50%;
  transform: translate(-50%, -50%);
  width: min(56%, 660px);
  aspect-ratio: 1;
  border-radius: 50%;
  background:
    radial-gradient(circle, transparent 46%, #090a0cd9 46.1% 46.5%, transparent 46.6% 58%, #090a0cd9 58.1% 58.6%, transparent 58.7%),
    repeating-radial-gradient(circle, #ffffff13 0 1px, transparent 1.4px 4px),
    conic-gradient(from 22deg, #111315, #41484b 12%, #161919 21%, #090a0d 35%, #171a1b 50%, #46454f 62%, #181a1f 71%, #080909 85%, #111315);
  box-shadow: inset 0 0 0 5px #141519, 0 18px 36px #15392938;
}
.record-label {
  position: absolute;
  inset: 31%;
  border-radius: 50%;
  background: linear-gradient(150deg, #ffdf94, #ffa5a8 52%, #c6adff);
  box-shadow: 0 0 0 10px #101114, 0 0 0 11px #ffffff38;
  transform: rotate(-12deg);
  container-type: inline-size;
}
.record-label img, .record-label span, .record-label::after {
  position: absolute;
  left: 50%;
  transform: translate(-50%, -50%);
}
.record-label img { top: 29%; width: 65%; height: auto; }
.record-label span { top: 74%; color: #151317; text-transform: uppercase; font: 600 6cqw monospace; letter-spacing: .12em; }
.record-label::after {
  content: "";
  top: 50%;
  width: 6%;
  aspect-ratio: 1;
  border-radius: 50%;
  background: #d9f3df;
  box-shadow: inset 0 2px 3px #0006;
}
@media (max-width: 767px) {
  .home-invitation-inner { padding: 56px 16px 270px; text-align: center; }
  .closing-copy h2 { font-size: clamp(44px, 12vw, 60px); }
  .closing-copy p { font-size: 17px; margin: 16px 0 22px; }
  .closing-copy small { font-size: 12px; }
  .closing-record { width: 404px; left: 50%; top: calc(100% - 24px); }
}

.meadow-footer { margin-top: auto; background: #fff; border-top: 1px solid #e5e9e1; }
.footer-invitation { position: relative; isolation: isolate; min-height: 420px; display: grid; place-items: center; overflow: hidden; padding: 72px 24px; text-align: center; color: #fff;
  /* The app's welcome backdrop (WelcomeField) redrawn in its own greens, so it
     stays sharp at any width: heroGreen #009E28, accent #34C759, a pale glow. */
  background:
    radial-gradient(60% 90% at 12% 0%, #d9f5df 0%, #8fe0a400 60%),
    radial-gradient(55% 80% at 88% 100%, #34c759cc 0%, #34c75900 70%),
    radial-gradient(70% 90% at 55% 45%, #00701c 0%, #00701c00 70%),
    linear-gradient(180deg, #2fbf55 0%, #009e28 55%, #0b8a2c 100%); }
.invitation-pin { position: absolute; z-index: -1; height: auto; filter: drop-shadow(0 12px 16px #00330f40); }
.pin-cherry { left: 8%; top: 18%; transform: rotate(-8deg); }
.pin-sparkle { left: 20%; bottom: 14%; transform: rotate(6deg); }
.pin-vinyl { right: 9%; top: 22%; transform: rotate(7deg); }
.pin-metallic { right: 21%; bottom: 12%; transform: rotate(-5deg); }
.invitation-copy h2 { font-size: 46px; font-weight: 700; line-height: 1.02; letter-spacing: -0.035em; text-wrap: balance; margin: 0; }
.invitation-copy p { font-size: 16px; line-height: 1.6; margin: 18px 0 28px; color: #ffffffe6; }
.footer-content { max-width: 1152px; margin: 0 auto; padding: 64px 32px 24px; }
.footer-columns { display: grid; grid-template-columns: 1.6fr 1fr 1fr; gap: 32px; }
h3 { font-size: 16px; font-weight: 500; margin: 0 0 22px; color: #26322a; }
.footer-about p { font-size: 12px; line-height: 1.9; color: #778073; margin: 20px 0; }
nav { display: flex; flex-direction: column; align-items: flex-start; gap: 15px; }
nav h3 { margin-bottom: 7px; }
nav a, nav button, .contact-link { font-size: 12px; color: #6e796b; }
a:hover { color: var(--primary); }
.contact-link, .discord-link { display: inline-flex; gap: 9px; align-items: center; }
.footer-legal { margin-top: 56px; padding: 18px 20px; background: #ffffff90; border-radius: 6px; display: flex; justify-content: space-between; gap: 20px; font-size: 10px; color: #838b7e; }
.footer-legal > div { display: flex; gap: 26px; }
@media (max-width: 767px) { .footer-content { padding: 40px 24px 24px; }.footer-columns { grid-template-columns: 1fr 1fr; gap: 32px 22px; }.footer-about { grid-column: 1 / -1; }.footer-invitation { padding: 64px 20px; min-height: 380px; }.invitation-copy h2 { font-size: 34px; }.invitation-copy p { font-size: 14px; }.pin-sparkle, .pin-metallic { display: none; }.pin-cherry { left: -4%; top: 6%; }.pin-vinyl { right: -9%; top: auto; bottom: -4%; }.footer-legal { flex-direction: column; padding: 16px; margin-top: 32px; }.footer-legal > div { flex-wrap: wrap; gap: 20px; } }
</style>