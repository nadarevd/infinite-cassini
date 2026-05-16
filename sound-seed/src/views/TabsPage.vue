<template>
  <ion-page>
    <div class="ss-tabs-shell">
      <div class="ss-tabs-stage">
        <Transition :name="transitionName">
          <KeepAlive :max="8">
            <component :is="activeRouteComponent" v-if="activeRouteComponent" :key="resolveViewCacheKey(route)" />
          </KeepAlive>
        </Transition>
      </div>

      <nav class="ss-tab-bar" role="tablist" aria-label="Primary tabs">
        <button
          v-for="tab in primaryTabs"
          :key="tab.key"
          type="button"
          role="tab"
          class="ss-tab-button"
          :class="{ 'is-active': activePrimaryTabKey === tab.key }"
          :aria-selected="activePrimaryTabKey === tab.key ? 'true' : 'false'"
          :aria-current="activePrimaryTabKey === tab.key ? 'page' : undefined"
          @click="navigateToPrimaryTab(tab.href)"
        >
          <ion-icon aria-hidden="true" :icon="tab.icon" class="ss-tab-button__icon" />
          <span class="ss-tab-button__label">{{ tab.label }}</span>
        </button>
      </nav>
    </div>
  </ion-page>
</template>

<script setup lang="ts">
import { IonIcon, IonPage } from '@ionic/vue';
import { mapOutline, leafOutline, statsChartOutline, personOutline } from 'ionicons/icons';
import { computed, ref, watch } from 'vue';
import { useRoute, useRouter, type RouteLocationNormalizedLoaded } from 'vue-router';
import {
  TAB_PATHS,
  isExplorePath,
  isGardenPath,
  isProfilePath,
  isStatsPath,
} from '@/router/paths';
import type { PrimaryTabKey } from '@/router/paths';

const primaryTabs = [
  { key: 'explore' as const, label: 'Explore', icon: mapOutline, href: TAB_PATHS.explore },
  { key: 'garden' as const, label: 'Garden', icon: leafOutline, href: TAB_PATHS.garden },
  { key: 'stats' as const, label: 'Stats', icon: statsChartOutline, href: TAB_PATHS.stats },
  { key: 'profile' as const, label: 'Profile', icon: personOutline, href: TAB_PATHS.profile },
];

const route = useRoute();
const router = useRouter();
const transitionName = ref('');
const activeRouteComponent = computed(() => {
  const lastMatchedRoute = route.matched[route.matched.length - 1];
  return lastMatchedRoute?.components?.default ?? null;
});

const resolvePrimaryTabKey = (path: string): PrimaryTabKey | null => {
  if (isExplorePath(path)) return 'explore';
  if (isGardenPath(path)) return 'garden';
  if (isStatsPath(path)) return 'stats';
  if (isProfilePath(path)) return 'profile';
  return null;
};

const resolvePrimaryTabIndex = (path: string) => {
  const tabKey = resolvePrimaryTabKey(path);
  if (!tabKey) return -1;
  return primaryTabs.findIndex(tab => tab.key === tabKey);
};

const resolveViewCacheKey = (childRoute: RouteLocationNormalizedLoaded) => {
  if (isExplorePath(childRoute.path)) return 'explore';
  if (isGardenPath(childRoute.path)) return 'garden';
  if (isStatsPath(childRoute.path)) return 'stats';
  if (childRoute.path.startsWith(TAB_PATHS.profile)) return 'profile-self';
  if (childRoute.path.startsWith(TAB_PATHS.account)) return 'profile-account';
  if (childRoute.path.startsWith('/u/')) {
    return `public-profile:${String(childRoute.params.handle ?? '')}`;
  }

  return childRoute.fullPath;
};

const activePrimaryTabKey = computed<PrimaryTabKey>(() => {
  return resolvePrimaryTabKey(route.path) ?? 'profile';
});

const resolveTransitionName = (fromPath: string, toPath: string) => {
  const fromIndex = resolvePrimaryTabIndex(fromPath);
  const toIndex = resolvePrimaryTabIndex(toPath);

  if (fromIndex === -1 || toIndex === -1 || fromIndex === toIndex) {
    return '';
  }

  return toIndex < fromIndex ? 'tab-slide-left' : 'tab-slide-right';
};

const navigateToPrimaryTab = (href: string) => {
  if (route.path === href || (href === TAB_PATHS.garden && isGardenPath(route.path))) {
    return;
  }

  router.push(href);
};

watch(
  () => route.path,
  (toPath, fromPath) => {
    transitionName.value = resolveTransitionName(fromPath, toPath);
  }
);
</script>

<style scoped>
.ss-tabs-shell {
  display: grid;
  grid-template-rows: minmax(0, 1fr) auto;
  height: 100%;
  background: var(--ss-bg);
}

.ss-tabs-stage {
  position: relative;
  min-height: 0;
  overflow: hidden;
}

.ss-tab-bar {
  display: grid;
  grid-template-columns: repeat(4, minmax(0, 1fr));
  border-top: 1px solid var(--meadow-line);
  background: var(--meadow-panel);
  padding-bottom: env(safe-area-inset-bottom, 0px);
}

.ss-tab-button {
  display: flex;
  min-height: 56px;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 4px;
  border: 0;
  background: transparent;
  color: var(--meadow-text-3);
  font-family: var(--meadow-font-mono);
  font-size: 0.63rem;
  font-weight: 600;
  letter-spacing: 0.06em;
  text-transform: uppercase;
  transition: color 180ms ease, background-color 180ms ease;
}

.ss-tab-button:active {
  background: rgba(255, 255, 255, 0.04);
}

.ss-tab-button.is-active {
  color: var(--meadow-lush);
}

.ss-tab-button__icon {
  font-size: 1.35rem;
}

.ss-tab-button__label {
  line-height: 1;
}

.ss-tabs-stage :deep(.ion-page) {
  inset: 0;
}

.ss-tabs-stage :deep(.tab-slide-left-enter-active),
.ss-tabs-stage :deep(.tab-slide-left-leave-active),
.ss-tabs-stage :deep(.tab-slide-right-enter-active),
.ss-tabs-stage :deep(.tab-slide-right-leave-active) {
  pointer-events: none;
  transition: transform 320ms cubic-bezier(0.22, 1, 0.36, 1), opacity 320ms cubic-bezier(0.22, 1, 0.36, 1);
  will-change: transform, opacity;
}

.ss-tabs-stage :deep(.tab-slide-left-enter-active),
.ss-tabs-stage :deep(.tab-slide-right-enter-active) {
  z-index: 2;
}

.ss-tabs-stage :deep(.tab-slide-left-leave-active),
.ss-tabs-stage :deep(.tab-slide-right-leave-active) {
  z-index: 1;
}

.ss-tabs-stage :deep(.tab-slide-left-enter-from) {
  opacity: 0.88;
  transform: translateX(-14%);
}

.ss-tabs-stage :deep(.tab-slide-left-leave-to) {
  opacity: 0.78;
  transform: translateX(10%);
}

.ss-tabs-stage :deep(.tab-slide-right-enter-from) {
  opacity: 0.88;
  transform: translateX(14%);
}

.ss-tabs-stage :deep(.tab-slide-right-leave-to) {
  opacity: 0.78;
  transform: translateX(-10%);
}
</style>
