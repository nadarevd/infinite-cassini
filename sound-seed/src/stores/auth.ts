
import { defineStore } from 'pinia';
import { supabase } from '@/supabase';
import { User } from '@supabase/supabase-js';

export const useAuthStore = defineStore('auth', {
    state: () => ({
        user: null as User | null,
        loading: true,
    }),
    actions: {
        async initialize() {
            const { data } = await supabase.auth.getUser();
            this.user = data.user;
            this.loading = false;

            supabase.auth.onAuthStateChange((_event, session) => {
                this.user = session?.user || null;
            });
        },
        async signInWithSpotify() {
            const baseUrl = import.meta.env.VITE_SITE_URL || window.location.origin;
            const redirectTo = new URL('/login', baseUrl).toString();
            const { error } = await supabase.auth.signInWithOAuth({
                provider: 'spotify',
                options: {
                    scopes: 'user-read-email user-library-read playlist-modify-public playlist-modify-private user-read-private',
                    redirectTo
                }
            });
            if (error) throw error;
        },
        async signOut() {
            await supabase.auth.signOut();
            this.user = null;
        }
    },
});
