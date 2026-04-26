<template>
  <ion-page>
    <ion-content :fullscreen="true">
      <div class="landing-shell">
        <header class="landing-header">
          <div class="landing-brand-mark">S</div>
          <p class="landing-brand-name">SoundSeed</p>
        </header>

        <div class="landing-copy">
          <p class="landing-kicker">Real-world music discovery</p>
          <h1 class="landing-title">Set up once, then walk straight into the map.</h1>
          <p class="landing-subtitle">
            Sign up, authorize Spotify, finish your account details in bite-sized screens,
            and start planting tracks without another bulky setup wall.
          </p>
        </div>

        <div class="landing-visual">
          <div class="landing-disc disc-back"></div>
          <div class="landing-disc disc-mid"></div>
          <div class="landing-disc disc-front"></div>
          <div class="landing-art">Launch artwork placeholder</div>
        </div>

        <footer class="landing-actions">
          <button type="button" class="landing-secondary" @click="goToLogin">Log in</button>
          <button type="button" class="landing-primary" @click="goToSignup">Sign up</button>
        </footer>
      </div>
    </ion-content>
  </ion-page>
</template>

<script setup lang="ts">
import { IonContent, IonPage } from '@ionic/vue';
import { computed } from 'vue';
import { useRoute, useRouter } from 'vue-router';

const route = useRoute();
const router = useRouter();

const redirectQuery = computed(() => typeof route.query.redirect === 'string'
  ? { redirect: route.query.redirect }
  : undefined);

const goToLogin = () => {
  router.push({ path: '/auth/login', query: redirectQuery.value });
};

const goToSignup = () => {
  router.push({ path: '/auth/signup', query: redirectQuery.value });
};
</script>

<style scoped>
.landing-shell {
  min-height: 100%;
  display: flex;
  flex-direction: column;
  gap: 24px;
  padding: 22px;
  background:
    radial-gradient(circle at top center, rgba(255, 255, 255, 0.08), transparent 25%),
    radial-gradient(circle at bottom center, rgba(29, 185, 84, 0.12), transparent 28%),
    var(--ss-bg);
}

.landing-header {
  display: flex;
  align-items: center;
  gap: 12px;
}

.landing-brand-mark {
  width: 34px;
  height: 34px;
  border-radius: 10px;
  display: flex;
  align-items: center;
  justify-content: center;
  background: white;
  color: black;
  font-weight: 900;
}

.landing-brand-name,
.landing-kicker,
.landing-subtitle,
.landing-art {
  margin: 0;
}

.landing-brand-name {
  color: white;
  font-size: 1rem;
  font-weight: 600;
}

.landing-copy {
  display: flex;
  flex-direction: column;
  gap: 12px;
}

.landing-kicker {
  color: var(--ss-text-3);
  font-size: 0.74rem;
  letter-spacing: 0.16em;
  text-transform: uppercase;
}

.landing-title {
  margin: 0;
  color: white;
  font-size: clamp(2.8rem, 10vw, 4.8rem);
  line-height: 0.95;
  letter-spacing: -0.06em;
  font-weight: 800;
}

.landing-subtitle {
  max-width: 34rem;
  color: var(--ss-text-2);
  font-size: 1rem;
  line-height: 1.7;
}

.landing-visual {
  position: relative;
  flex: 1;
  min-height: 340px;
  border-radius: 32px;
  border: 1px solid rgba(255, 255, 255, 0.08);
  background: linear-gradient(180deg, rgba(255, 255, 255, 0.04), rgba(255, 255, 255, 0.02));
  overflow: hidden;
}

.landing-disc {
  position: absolute;
  left: 50%;
  border-radius: 999px;
  transform: translateX(-50%);
  filter: blur(0.2px);
}

.disc-back {
  top: 28px;
  width: 240px;
  height: 240px;
  background: radial-gradient(circle at 35% 30%, #3b4257, #171a24 68%, #0f1117 100%);
}

.disc-mid {
  top: 136px;
  width: 270px;
  height: 270px;
  background: radial-gradient(circle at 35% 30%, #80665e, #3b241d 68%, #211513 100%);
}

.disc-front {
  bottom: 38px;
  width: 300px;
  height: 160px;
  background: radial-gradient(circle at 45% 30%, #e5e7eb, #82858d 70%, #383a3f 100%);
  transform: translateX(-50%) perspective(900px) rotateX(72deg);
}

.landing-art {
  position: absolute;
  inset: auto 20px 18px auto;
  padding: 10px 14px;
  border-radius: 999px;
  background: rgba(0, 0, 0, 0.5);
  color: var(--ss-text-2);
  font-size: 0.76rem;
  letter-spacing: 0.14em;
  text-transform: uppercase;
}

.landing-actions {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 12px;
}

.landing-primary,
.landing-secondary {
  min-height: 58px;
  border-radius: 999px;
  border: 0;
  font-weight: 700;
}

.landing-primary {
  background: white;
  color: black;
}

.landing-secondary {
  background: rgba(255, 255, 255, 0.05);
  color: white;
  border: 1px solid rgba(255, 255, 255, 0.08);
}

@media (max-width: 640px) {
  .landing-shell {
    padding: 18px;
  }

  .landing-visual {
    min-height: 300px;
  }
}
</style>
