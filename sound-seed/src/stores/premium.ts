import { defineStore } from 'pinia';
import { computed, ref } from 'vue';
import { Browser } from '@capacitor/browser';
import { supabase } from '@/supabase';

// ── Tier limits ────────────────────────────────────────────────────────────────
export const FREE_ACTIVE_SEED_LIMIT = 5;
export const FREE_EXPIRY_DAYS = 3;
export const PREMIUM_EXPIRY_OPTIONS = [3, 7, 14, 30] as const;
export type ExpiryDays = (typeof PREMIUM_EXPIRY_OPTIONS)[number];

// Price ID for "Meadow Plus" monthly — set in .env as VITE_STRIPE_PRICE_ID
const STRIPE_PRICE_ID = import.meta.env.VITE_STRIPE_PRICE_ID as string | undefined;

// Your deployed web app domain — used as Stripe success/cancel redirect
const WEB_APP_ORIGIN = import.meta.env.VITE_WEB_APP_URL || 'https://meadow.app';

export const usePremiumStore = defineStore('premium', () => {
    // ── State ──────────────────────────────────────────────────────────────────
    /** Flip this via the dev toggle in AccountPage or via Stripe webhook result. */
    const isPremium = ref(false);
    const isLoadingPremium = ref(false);
    const isCheckingOut = ref(false);
    const checkoutError = ref<string | null>(null);

    // ── Computed ───────────────────────────────────────────────────────────────
    const activeSeedLimit = computed(() => (isPremium.value ? Infinity : FREE_ACTIVE_SEED_LIMIT));
    const defaultExpiryDays = computed<ExpiryDays>(() => (isPremium.value ? 7 : FREE_EXPIRY_DAYS));

    // ── Actions ────────────────────────────────────────────────────────────────

    /**
     * Load premium status from the user_profiles table.
     * The `is_premium` column is set to true by the Stripe webhook edge function.
     */
    const loadPremiumStatus = async () => {
        const { data: { user } } = await supabase.auth.getUser();
        if (!user) {
            isPremium.value = false;
            return;
        }

        isLoadingPremium.value = true;
        try {
            const { data, error } = await supabase
                .from('user_profiles')
                .select('is_premium')
                .eq('user_id', user.id)
                .maybeSingle();

            if (!error && data) {
                isPremium.value = Boolean((data as any).is_premium);
            }
        } finally {
            isLoadingPremium.value = false;
        }
    };

    /**
     * Count the user's currently active (non-expired) seeds.
     */
    const getActiveSeedCount = async (): Promise<number> => {
        const { data: { user } } = await supabase.auth.getUser();
        if (!user) return 0;

        const nowIso = new Date().toISOString();
        const { count, error } = await supabase
            .from('seeds')
            .select('id', { count: 'exact', head: true })
            .eq('user_id', user.id)
            .or(`expires_at.is.null,expires_at.gt.${nowIso}`);

        if (error) {
            console.error('Error counting active seeds:', error);
            return 0;
        }

        return count ?? 0;
    };

    /**
     * Returns whether the user can drop another seed.
     * Premium users are always allowed.
     */
    const checkSeedLimit = async (): Promise<{ allowed: boolean; current: number; limit: number }> => {
        if (isPremium.value) return { allowed: true, current: 0, limit: Infinity };

        const current = await getActiveSeedCount();
        return {
            allowed: current < FREE_ACTIVE_SEED_LIMIT,
            current,
            limit: FREE_ACTIVE_SEED_LIMIT,
        };
    };

    /**
     * Open Stripe Checkout in the device's native system browser.
     *
     * Option B: We never redirect inside the app's webview — Apple/Google
     * can't object to payment happening in a real browser. When the user
     * finishes and returns to the app, App.vue calls loadPremiumStatus() on
     * the `appStateChange` resume event to pick up the updated is_premium flag.
     */
    const startCheckout = async () => {
        checkoutError.value = null;

        if (!STRIPE_PRICE_ID) {
            checkoutError.value = 'Stripe is not configured. Set VITE_STRIPE_PRICE_ID in your environment.';
            throw new Error(checkoutError.value);
        }

        isCheckingOut.value = true;

        try {
            const { data: { session } } = await supabase.auth.getSession();
            if (!session) throw new Error('You must be logged in to upgrade.');

            const { data, error } = await supabase.functions.invoke('create-checkout', {
                body: {
                    priceId: STRIPE_PRICE_ID,
                    successUrl: `${WEB_APP_ORIGIN}/upgrade/success`,
                    cancelUrl: `${WEB_APP_ORIGIN}/upgrade/cancelled`,
                },
            });

            if (error) throw new Error(error.message || 'Could not start checkout.');

            const checkoutUrl = data?.url as string | undefined;
            if (!checkoutUrl) throw new Error('No checkout URL returned.');

            // Open in the device's native system browser, not the app webview.
            // This keeps Stripe completely outside the app shell, satisfying
            // App Store / Play Store billing policy for web-based payments.
            await Browser.open({ url: checkoutUrl, windowName: '_system' });
        } catch (err: any) {
            checkoutError.value = err?.message || 'Checkout failed. Try again.';
            throw err;
        } finally {
            isCheckingOut.value = false;
        }
    };

    /**
     * Dev-only: manually toggle premium state (bypasses Stripe).
     * Persists to user_profiles so the flag survives page reloads.
     */
    const devTogglePremium = async (value: boolean) => {
        const { data: { user } } = await supabase.auth.getUser();
        if (!user) return;

        isPremium.value = value;

        // Best-effort persist — will fail silently if column doesn't exist yet
        await supabase
            .from('user_profiles')
            .update({ is_premium: value } as any)
            .eq('user_id', user.id);
    };

    return {
        isPremium,
        isLoadingPremium,
        isCheckingOut,
        checkoutError,
        activeSeedLimit,
        defaultExpiryDays,
        loadPremiumStatus,
        getActiveSeedCount,
        checkSeedLimit,
        startCheckout,
        devTogglePremium,
    };
});

