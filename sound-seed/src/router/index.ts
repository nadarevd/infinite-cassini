import { createRouter, createWebHistory } from '@ionic/vue-router';
import { RouteRecordRaw } from 'vue-router';
import TabsPage from '../views/TabsPage.vue'
import { useAuthStore } from '@/stores/auth';
import { supabase } from '@/supabase';

const routes: Array<RouteRecordRaw> = [
  {
    path: '/',
    redirect: '/tabs/tab1'
  },
  {
    path: '/login',
    component: () => import('@/views/LoginPage.vue')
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
        component: () => import('@/views/Tab2Page.vue') // Buffer/Inventory
      },
      {
        path: 'tab3',
        component: () => import('@/views/Tab3Page.vue')
      },
      {
        path: 'profile',
        component: () => import('@/views/ProfilePage.vue')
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

  // Wait for auth to settle
  if (authStore.loading) {
    await authStore.initialize();
  }

  const publicPages = ['/login'];
  const authRequired = !publicPages.includes(to.path);

  if (authRequired) {
    // Double check with Supabase directly if store is empty (page refresh scenario)
    if (!authStore.user) {
      const { data } = await supabase.auth.getSession();
      if (data.session) {
        authStore.user = data.session.user; // Hydrate store
        next();
      } else {
        next('/login');
      }
    } else {
      next();
    }
  } else {
    // If going to login but already logged in, redirect to home
    if (to.path === '/login' && authStore.user) {
      next('/tabs/tab1');
    } else {
      next();
    }
  }
});

export default router
