import { createRouter, createWebHistory } from '@ionic/vue-router';
import { RouteRecordRaw } from 'vue-router';
import TabsPage from '../views/TabsPage.vue'
import { useAuthStore } from '@/stores/auth';
import { usePremiumStore } from '@/stores/premium';
import { buildGardenPath, TAB_PATHS } from '@/router/paths';

const authPages = ['/auth', '/auth/login', '/auth/signup', '/auth/signup/email', '/login', '/auth/reset-password'];
const setupPages = ['/setup', '/setup/onboarding', '/setup/profile', '/setup/taste', '/setup/complete'];
const resolveLegacyGardenPath = (params: Record<string, unknown>) => {
  return buildGardenPath(
    typeof params.range === 'string' ? params.range : null,
    typeof params.seedId === 'string' ? params.seedId : null,
  );
};

const routes: Array<RouteRecordRaw> = [
  {
    path: '/',
    redirect: '/auth'
  },
  {
    path: '/auth',
    component: () => import('@/views/LoginPage.vue')
  },
  {
    path: '/auth/login',
    component: () => import('@/views/AuthLoginPage.vue')
  },
  {
    path: '/auth/signup',
    component: () => import('@/views/AuthSignupPage.vue')
  },
  {
    path: '/auth/signup/email',
    redirect: '/auth/signup'
  },
  {
    path: '/auth/reset-password',
    component: () => import('@/views/AuthResetPasswordPage.vue')
  },
  {
    path: '/login',
    redirect: '/auth/login'
  },
  {
    path: '/setup',
    redirect: '/setup/onboarding'
  },
  {
    path: '/setup/onboarding',
    component: () => import('@/views/SetupOnboardingPage.vue')
  },
  {
    path: '/setup/profile',
    redirect: '/setup/onboarding'
  },
  {
    path: '/setup/taste',
    redirect: '/setup/onboarding'
  },
  {
    path: '/setup/complete',
    redirect: '/setup/onboarding'
  },
  {
    path: '/profile/edit',
    component: () => import('@/views/ProfileEditPage.vue')
  },
  {
    path: '/artist/:artistName',
    name: 'artist-profile',
    component: () => import('@/views/ArtistAlbumPage.vue')
  },
  {
    path: '/u/:handle',
    component: TabsPage,
    children: [
      {
        path: '',
        component: () => import('@/views/ProfilePage.vue')
      }
    ]
  },
  {
    path: '/tabs/',
    component: TabsPage,
    children: [
      {
        path: '',
        redirect: TAB_PATHS.explore
      },
      {
        path: 'tab1',
        redirect: TAB_PATHS.explore
      },
      {
        path: 'tab2',
        redirect: TAB_PATHS.garden
      },
      {
        path: 'tab2/main/:range?/:seedId?',
        redirect: to => resolveLegacyGardenPath(to.params)
      },
      {
        path: 'tab3',
        redirect: TAB_PATHS.stats
      },
      {
        path: 'explore',
        component: () => import('@/views/Tab1Page.vue') // Map
      },
      {
        path: 'garden/:range?/:seedId?',
        component: () => import('@/views/Tab2Page.vue')
      },
      {
        path: 'stats',
        component: () => import('@/views/Tab3Page.vue')
      },
      {
        path: 'profile',
        component: () => import('@/views/ProfilePage.vue')
      },
      {
        path: 'account',
        component: () => import('@/views/AccountPage.vue')
      }
    ]
  }
]

const router = createRouter({
  history: createWebHistory(import.meta.env.BASE_URL),
  routes
})

router.beforeEach(async (to, from, next) => {
  const authStore = useAuthStore();
  const isPublicProfileRoute = to.path.startsWith('/u/');

  if (!authStore.initialized) {
    await authStore.initialize();
    // Load premium status once after auth — best-effort, silent if column not migrated yet
    if (authStore.user) {
      usePremiumStore().loadPremiumStatus().catch(() => {});
    }
  }

  const authRequired = !authPages.includes(to.path) && !isPublicProfileRoute;
  const nextOnboardingPath = authStore.nextOnboardingPath;

  if (!authStore.user) {
    if (authRequired) {
      next({ path: '/auth', query: { redirect: to.fullPath } });
      return;
    }

    next();
    return;
  }

  const defaultAuthenticatedTarget = typeof to.query.redirect === 'string'
    ? to.query.redirect
    : TAB_PATHS.explore;

  if (authPages.includes(to.path)) {
    const redirectTarget = typeof to.query.redirect === 'string'
      ? to.query.redirect
      : authStore.consumeAuthRedirect() || TAB_PATHS.explore;

    next(nextOnboardingPath || redirectTarget);
    return;
  }

  if (to.path === '/setup') {
    next(nextOnboardingPath || defaultAuthenticatedTarget);
    return;
  }

  if (nextOnboardingPath && setupPages.includes(to.path) && to.path !== nextOnboardingPath) {
    next(nextOnboardingPath);
    return;
  }

  if (nextOnboardingPath && !setupPages.includes(to.path)) {
    next(nextOnboardingPath);
    return;
  }

  if (!nextOnboardingPath && setupPages.includes(to.path)) {
    next(defaultAuthenticatedTarget);
    return;
  }

  next();
});

export default router
