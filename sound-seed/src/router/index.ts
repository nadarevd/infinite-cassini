import { createRouter, createWebHistory } from '@ionic/vue-router';
import { RouteRecordRaw } from 'vue-router';
import TabsPage from '../views/TabsPage.vue'
import { useAuthStore } from '@/stores/auth';

const authPages = ['/auth', '/auth/login', '/auth/signup', '/auth/signup/email', '/login'];
const setupPages = ['/setup', '/setup/spotify', '/setup/profile', '/setup/taste', '/setup/complete'];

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
    path: '/login',
    redirect: '/auth/login'
  },
  {
    path: '/setup',
    redirect: '/setup/profile'
  },
  {
    path: '/setup/spotify',
    component: () => import('@/views/SetupSpotifyPage.vue')
  },
  {
    path: '/setup/profile',
    component: () => import('@/views/SetupProfilePage.vue')
  },
  {
    path: '/setup/taste',
    component: () => import('@/views/SetupTastePage.vue')
  },
  {
    path: '/setup/complete',
    component: () => import('@/views/SetupCompletePage.vue')
  },
  {
    path: '/profile/edit',
    component: () => import('@/views/ProfileEditPage.vue')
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
        redirect: '/tabs/tab1'
      },
      {
        path: 'tab1',
        component: () => import('@/views/Tab1Page.vue') // Map
      },
      {
        path: 'tab2',
        redirect: '/tabs/tab2/main'
      },
      {
        path: 'tab2/main/:range?/:seedId?',
        component: () => import('@/views/Tab2Page.vue')
      },
      {
        path: 'tab3',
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
    : '/tabs/tab1';

  if (authPages.includes(to.path)) {
    const redirectTarget = typeof to.query.redirect === 'string'
      ? to.query.redirect
      : authStore.consumeAuthRedirect() || '/tabs/tab1';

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

  if (!nextOnboardingPath && to.path === '/setup/spotify') {
    next();
    return;
  }

  if (!nextOnboardingPath && setupPages.includes(to.path)) {
    next(defaultAuthenticatedTarget);
    return;
  }

  next();
});

export default router
