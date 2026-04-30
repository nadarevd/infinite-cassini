
import { defineStore } from 'pinia';
import { computed, ref } from 'vue';
import type { Session, User } from '@supabase/supabase-js';
import { supabase } from '@/supabase';
import type { AccountProfile, AccountProfileInput, TasteProfile, TasteProfileInput } from '@/types/account';

const SPOTIFY_SCOPES = 'user-read-email user-library-read playlist-read-private playlist-modify-public playlist-modify-private user-read-private';
const ONBOARDING_SCHEMA_ERROR = 'SoundSeed onboarding tables are missing. Run the Supabase onboarding SQL before finishing setup.';
const SPOTIFY_TOKEN_STORAGE_KEY = 'soundseed.spotify.oauth';

type ProfileRow = Omit<AccountProfile, 'taste_profile'> & {
    user_music_tastes?: TasteProfile[] | TasteProfile | null;
};

type StoredSpotifyTokens = {
    userId: string;
    accessToken: string | null;
    refreshToken: string | null;
};

let authListenerBound = false;

const isMissingOnboardingSchema = (error: { code?: string; message?: string } | null | undefined) => {
    const message = error?.message || '';

    return error?.code === '42P01' ||
        message.includes('user_profiles') ||
        message.includes('user_music_tastes');
};

const normalizeText = (value: string | null | undefined) => {
    if (!value) return null;

    const trimmed = value.trim();
    return trimmed.length > 0 ? trimmed : null;
};

const inferDisplayName = (user: User) => {
    const candidate =
        user.user_metadata?.full_name ||
        user.user_metadata?.name ||
        user.user_metadata?.preferred_username ||
        user.email?.split('@')[0];

    return candidate?.toString().trim() || 'SoundSeed Explorer';
};

const collectProviders = (user: User | null) => {
    const providers = new Set<string>();

    for (const provider of user?.app_metadata?.providers || []) {
        providers.add(provider);
    }

    for (const identity of user?.identities || []) {
        if (identity.provider) {
            providers.add(identity.provider);
        }
    }

    return [...providers];
};

const buildSeedProfile = (user: User): Omit<AccountProfile, 'taste_profile'> => ({
    user_id: user.id,
    display_name: inferDisplayName(user),
    first_name: normalizeText(user.user_metadata?.given_name || user.user_metadata?.first_name),
    last_name: normalizeText(user.user_metadata?.family_name || user.user_metadata?.last_name),
    birthdate: normalizeText(user.user_metadata?.birthdate),
    avatar_url: normalizeText(user.user_metadata?.avatar_url),
    spotify_connected: collectProviders(user).includes('spotify'),
    onboarding_completed: false,
    setup_completed_at: null,
});

const mapProfileRow = (row: ProfileRow): AccountProfile => {
    const taste = Array.isArray(row.user_music_tastes)
        ? row.user_music_tastes[0] || null
        : row.user_music_tastes || null;

    return {
        user_id: row.user_id,
        display_name: row.display_name,
        first_name: row.first_name,
        last_name: row.last_name,
        birthdate: row.birthdate,
        avatar_url: row.avatar_url,
        spotify_connected: row.spotify_connected,
        onboarding_completed: row.onboarding_completed,
        setup_completed_at: row.setup_completed_at,
        created_at: row.created_at,
        updated_at: row.updated_at,
        taste_profile: taste
            ? {
                    favorite_genres: taste.favorite_genres || [],
                    favorite_artists: taste.favorite_artists || [],
                    discovery_modes: taste.discovery_modes || [],
                    energy_level: taste.energy_level || null,
                    favorite_decade: taste.favorite_decade || null,
                    notes: taste.notes || null,
                    updated_at: taste.updated_at || null,
                }
            : null,
    };
};

const buildRedirectUrl = (path: string) => {
    const currentOrigin = typeof window !== 'undefined' ? window.location.origin : '';
    const baseUrl = currentOrigin || import.meta.env.VITE_SITE_URL;

    return new URL(path, baseUrl).toString();
};

const extractSpotifyIdentityAccessToken = (user: User | null) => {
    return user?.identities?.find(identity => identity.provider === 'spotify')?.identity_data?.provider_access_token || null;
};

const extractSpotifyIdentityRefreshToken = (user: User | null) => {
    return user?.identities?.find(identity => identity.provider === 'spotify')?.identity_data?.provider_refresh_token || null;
};

const readStoredSpotifyTokens = (): StoredSpotifyTokens | null => {
    if (typeof window === 'undefined') return null;

    try {
        const raw = window.localStorage.getItem(SPOTIFY_TOKEN_STORAGE_KEY);
        if (!raw) return null;

        const parsed = JSON.parse(raw) as Partial<StoredSpotifyTokens>;
        if (typeof parsed?.userId !== 'string') {
            return null;
        }

        return {
            userId: parsed.userId,
            accessToken: typeof parsed.accessToken === 'string' ? parsed.accessToken : null,
            refreshToken: typeof parsed.refreshToken === 'string' ? parsed.refreshToken : null,
        };
    } catch {
        return null;
    }
};

const writeStoredSpotifyTokens = (tokens: StoredSpotifyTokens | null) => {
    if (typeof window === 'undefined') return;

    try {
        if (!tokens || (!tokens.accessToken && !tokens.refreshToken)) {
            window.localStorage.removeItem(SPOTIFY_TOKEN_STORAGE_KEY);
            return;
        }

        window.localStorage.setItem(SPOTIFY_TOKEN_STORAGE_KEY, JSON.stringify(tokens));
    } catch {
        // Ignore storage failures and fall back to in-memory session state.
    }
};

export const useAuthStore = defineStore('auth', () => {
    const user = ref<User | null>(null);
    const session = ref<Session | null>(null);
    const profile = ref<AccountProfile | null>(null);
    const loading = ref(true);
    const initialized = ref(false);
    const profileLoading = ref(false);
    const onboardingSchemaReady = ref(true);
    const storedSpotifyTokens = ref<StoredSpotifyTokens | null>(readStoredSpotifyTokens());

    const clearSpotifyTokens = () => {
        storedSpotifyTokens.value = null;
        writeStoredSpotifyTokens(null);
    };

    const storeSpotifyTokens = (accessToken: string | null, refreshToken: string | null, replace = false) => {
        if (!user.value) return;

        const existing = storedSpotifyTokens.value?.userId === user.value.id ? storedSpotifyTokens.value : null;
        const nextStored: StoredSpotifyTokens = {
            userId: user.value.id,
            accessToken: replace ? accessToken : accessToken || existing?.accessToken || null,
            refreshToken: replace ? refreshToken : refreshToken || existing?.refreshToken || null,
        };

        storedSpotifyTokens.value = nextStored.accessToken || nextStored.refreshToken ? nextStored : null;
        writeStoredSpotifyTokens(storedSpotifyTokens.value);
    };

    const syncSpotifyTokens = (nextSession: Session | null = session.value, nextUser: User | null = user.value) => {
        if (!nextUser) {
            clearSpotifyTokens();
            return;
        }

        const existing = storedSpotifyTokens.value?.userId === nextUser.id ? storedSpotifyTokens.value : null;
        const nextStored: StoredSpotifyTokens = {
            userId: nextUser.id,
            accessToken: nextSession?.provider_token || extractSpotifyIdentityAccessToken(nextUser) || existing?.accessToken || null,
            refreshToken: nextSession?.provider_refresh_token || extractSpotifyIdentityRefreshToken(nextUser) || existing?.refreshToken || null,
        };

        storedSpotifyTokens.value = nextStored.accessToken || nextStored.refreshToken ? nextStored : null;
        writeStoredSpotifyTokens(storedSpotifyTokens.value);
    };

    const linkedProviders = computed(() => collectProviders(user.value));
    const hasSpotifyLinked = computed(() => {
        if (linkedProviders.value.includes('spotify')) {
            return true;
        }

        return Boolean(profile.value?.spotify_connected);
    });
    const displayName = computed(() => profile.value?.display_name || (user.value ? inferDisplayName(user.value) : 'Music Explorer'));
    const avatarUrl = computed(() => profile.value?.avatar_url || normalizeText(user.value?.user_metadata?.avatar_url));
    const spotifyAccessToken = computed(() => {
        if (session.value?.provider_token) {
            return session.value.provider_token;
        }

        if (user.value) {
            const identityToken = extractSpotifyIdentityAccessToken(user.value);
            if (identityToken) return identityToken;
        }

        return storedSpotifyTokens.value?.userId === user.value?.id
            ? storedSpotifyTokens.value?.accessToken || null
            : null;
    });
    const spotifyRefreshToken = computed(() => {
        if (session.value?.provider_refresh_token) {
            return session.value.provider_refresh_token;
        }

        if (user.value) {
            const identityRefreshToken = extractSpotifyIdentityRefreshToken(user.value);
            if (identityRefreshToken) return identityRefreshToken;
        }

        return storedSpotifyTokens.value?.userId === user.value?.id
            ? storedSpotifyTokens.value?.refreshToken || null
            : null;
    });
    const canRefreshSpotifyAccess = computed(() => Boolean(spotifyRefreshToken.value && import.meta.env.VITE_SPOTIFY_CLIENT_ID));
    const hasSpotifyApiAccess = computed(() => Boolean(spotifyAccessToken.value || canRefreshSpotifyAccess.value));
    const needsSpotifyReconnect = computed(() => hasSpotifyLinked.value && !hasSpotifyApiAccess.value);
    const hasProfileBasics = computed(() => Boolean(
        profile.value?.display_name &&
        profile.value?.first_name &&
        profile.value?.last_name &&
        profile.value?.birthdate
    ));
    const hasTasteProfile = computed(() => {
        const taste = profile.value?.taste_profile;

        if (!taste) {
            return false;
        }

        return Boolean(
            taste.favorite_genres.length > 0 ||
            taste.favorite_artists.length > 0 ||
            taste.discovery_modes.length > 0 ||
            taste.energy_level ||
            taste.favorite_decade ||
            taste.notes
        );
    });
    const nextOnboardingPath = computed(() => {
        if (!user.value) return null;
        if (!hasSpotifyLinked.value) return '/setup/spotify';
        if (!hasProfileBasics.value) return '/setup/profile';
        if (!hasTasteProfile.value) return '/setup/taste';
        if (!profile.value?.onboarding_completed) return '/setup/complete';

        return null;
    });
    const needsOnboarding = computed(() => {
        return nextOnboardingPath.value !== null;
    });

    const upsertSeedProfile = async () => {
        if (!user.value) {
            profile.value = null;
            return null;
        }

        const seedProfile = buildSeedProfile(user.value);
        const { error } = await supabase.from('user_profiles').upsert(seedProfile, {
            onConflict: 'user_id',
        });

        if (error) {
            if (isMissingOnboardingSchema(error)) {
                onboardingSchemaReady.value = false;
                profile.value = { ...seedProfile, taste_profile: null };
                return seedProfile;
            }

            throw error;
        }

        onboardingSchemaReady.value = true;

        return seedProfile;
    };

    const refreshProfile = async () => {
        if (!user.value) {
            profile.value = null;
            return null;
        }

        profileLoading.value = true;

        const { data, error } = await supabase
            .from('user_profiles')
            .select(`
                user_id,
                display_name,
                first_name,
                last_name,
                birthdate,
                avatar_url,
                spotify_connected,
                onboarding_completed,
                setup_completed_at,
                created_at,
                updated_at,
                user_music_tastes (
                    favorite_genres,
                    favorite_artists,
                    discovery_modes,
                    energy_level,
                    favorite_decade,
                    notes,
                    updated_at
                )
            `)
            .eq('user_id', user.value.id)
            .maybeSingle<ProfileRow>();

        if (error) {
            if (isMissingOnboardingSchema(error)) {
                onboardingSchemaReady.value = false;
                profile.value = { ...buildSeedProfile(user.value), taste_profile: null };
                profileLoading.value = false;
                return profile.value;
            }

            profileLoading.value = false;
            throw error;
        }

        onboardingSchemaReady.value = true;

        if (!data) {
            await upsertSeedProfile();

            if (!onboardingSchemaReady.value) {
                profileLoading.value = false;
                return profile.value;
            }

            const { data: seeded, error: seededError } = await supabase
                .from('user_profiles')
                .select(`
                    user_id,
                    display_name,
                    first_name,
                    last_name,
                    birthdate,
                    avatar_url,
                    spotify_connected,
                    onboarding_completed,
                    setup_completed_at,
                    created_at,
                    updated_at,
                    user_music_tastes (
                        favorite_genres,
                        favorite_artists,
                        discovery_modes,
                        energy_level,
                        favorite_decade,
                        notes,
                        updated_at
                    )
                `)
                .eq('user_id', user.value.id)
                .maybeSingle<ProfileRow>();

            profileLoading.value = false;

            if (seededError) {
                if (isMissingOnboardingSchema(seededError)) {
                    onboardingSchemaReady.value = false;
                    profile.value = { ...buildSeedProfile(user.value), taste_profile: null };
                    return profile.value;
                }

                throw seededError;
            }

            onboardingSchemaReady.value = true;

            profile.value = seeded ? mapProfileRow(seeded) : { ...buildSeedProfile(user.value), taste_profile: null };
            return profile.value;
        }

        profile.value = mapProfileRow(data);
        profileLoading.value = false;

        return profile.value;
    };

    const refreshSession = async (force = false) => {
        const { data: currentData, error: currentError } = await supabase.auth.getSession();
        if (currentError) throw currentError;

        const currentSession = currentData.session;

        const shouldForceRefresh = force || (() => {
            if (!currentSession?.expires_at) return false;
            const secondsUntilExpiry = currentSession.expires_at - Math.floor(Date.now() / 1000);
            return secondsUntilExpiry < 120;
        })();

        if (shouldForceRefresh && currentSession?.refresh_token) {
            const { data: refreshedData, error: refreshedError } = await supabase.auth.refreshSession({
                refresh_token: currentSession.refresh_token,
            });

            if (!refreshedError && refreshedData.session) {
                session.value = refreshedData.session;
                user.value = refreshedData.session.user;
                syncSpotifyTokens(refreshedData.session, refreshedData.session.user);
                return refreshedData.session;
            }
        }

        session.value = currentSession;
        user.value = currentSession?.user || null;
        syncSpotifyTokens(currentSession, currentSession?.user || null);

        return currentSession;
    };

    const initialize = async () => {
        if (initialized.value) {
            return;
        }

        loading.value = true;

        const currentSession = await refreshSession();
        if (currentSession?.user) {
            await refreshProfile();
        } else {
            profile.value = null;
        }

        if (!authListenerBound) {
            supabase.auth.onAuthStateChange(async (event, nextSession) => {
                session.value = nextSession;
                user.value = nextSession?.user || null;
                syncSpotifyTokens(nextSession, nextSession?.user || null);

                if (!nextSession?.user) {
                    profile.value = null;
                    loading.value = false;
                    initialized.value = true;
                    return;
                }

                if (event === 'SIGNED_IN' || event === 'USER_UPDATED' || !profile.value) {
                    await refreshProfile();
                }

                if (event === 'TOKEN_REFRESHED' && profile.value) {
                    profile.value = {
                        ...profile.value,
                        spotify_connected: hasSpotifyLinked.value,
                    };
                }

                loading.value = false;
                initialized.value = true;
            });

            authListenerBound = true;
        }

        loading.value = false;
        initialized.value = true;
    };

    const syncUserMetadata = async (payload: AccountProfileInput) => {
        if (!user.value) return;

        const { error } = await supabase.auth.updateUser({
            data: {
                avatar_url: payload.avatar_url || null,
                birthdate: payload.birthdate || null,
                first_name: payload.first_name,
                full_name: payload.display_name,
                last_name: payload.last_name,
            },
        });

        if (!error) {
            await refreshSession();
        }
    };

    const updateAccountProfile = async (payload: AccountProfileInput) => {
        if (!user.value) throw new Error('AUTH_REQUIRED');
        if (!onboardingSchemaReady.value) throw new Error(ONBOARDING_SCHEMA_ERROR);

        const record = {
            user_id: user.value.id,
            display_name: payload.display_name.trim(),
            first_name: payload.first_name.trim(),
            last_name: payload.last_name.trim(),
            birthdate: payload.birthdate,
            avatar_url: normalizeText(payload.avatar_url),
            spotify_connected: hasSpotifyLinked.value,
        };

        const { error } = await supabase.from('user_profiles').upsert(record, {
            onConflict: 'user_id',
        });

        if (error) {
            if (isMissingOnboardingSchema(error)) {
                onboardingSchemaReady.value = false;
                throw new Error(ONBOARDING_SCHEMA_ERROR);
            }

            throw error;
        }

        await syncUserMetadata(payload);
        await refreshProfile();
    };

    const saveTasteProfile = async (payload: TasteProfileInput) => {
        if (!user.value) throw new Error('AUTH_REQUIRED');
        if (!onboardingSchemaReady.value) throw new Error(ONBOARDING_SCHEMA_ERROR);

        const record = {
            user_id: user.value.id,
            favorite_genres: payload.favorite_genres,
            favorite_artists: payload.favorite_artists,
            discovery_modes: payload.discovery_modes,
            energy_level: payload.energy_level,
            favorite_decade: payload.favorite_decade,
            notes: normalizeText(payload.notes),
        };

        const { error } = await supabase.from('user_music_tastes').upsert(record, {
            onConflict: 'user_id',
        });

        if (error) {
            if (isMissingOnboardingSchema(error)) {
                onboardingSchemaReady.value = false;
                throw new Error(ONBOARDING_SCHEMA_ERROR);
            }

            throw error;
        }

        await refreshProfile();
    };

    const completeOnboarding = async () => {
        if (!user.value) throw new Error('AUTH_REQUIRED');
        if (!hasSpotifyLinked.value) throw new Error('SPOTIFY_REQUIRED');
        if (!onboardingSchemaReady.value) throw new Error(ONBOARDING_SCHEMA_ERROR);

        const { error } = await supabase
            .from('user_profiles')
            .update({
                onboarding_completed: true,
                setup_completed_at: new Date().toISOString(),
                spotify_connected: true,
            })
            .eq('user_id', user.value.id);

        if (error) {
            if (isMissingOnboardingSchema(error)) {
                onboardingSchemaReady.value = false;
                throw new Error(ONBOARDING_SCHEMA_ERROR);
            }

            throw error;
        }

        await refreshProfile();
    };

    const signUpWithEmail = async (params: { email: string; password: string; displayName?: string }) => {
        const { data, error } = await supabase.auth.signUp({
            email: params.email,
            password: params.password,
            options: {
                data: {
                    full_name: params.displayName || params.email.split('@')[0],
                },
            },
        });

        if (error) throw error;

        if (data.session) {
            session.value = data.session;
            user.value = data.user;
        } else {
            session.value = null;
            user.value = null;
            profile.value = null;
        }

        if (data.session && data.user) {
            await upsertSeedProfile();
            await refreshProfile();
        }

        return {
            requiresEmailConfirmation: !data.session,
            user: data.user,
        };
    };

    const signInWithEmail = async (params: { email: string; password: string }) => {
        const { data, error } = await supabase.auth.signInWithPassword({
            email: params.email,
            password: params.password,
        });

        if (error) throw error;

        session.value = data.session;
        user.value = data.user;
        await refreshProfile();

        return data;
    };

    const signInWithSpotify = async (redirectPath = '/auth') => {
        const { error } = await supabase.auth.signInWithOAuth({
            provider: 'spotify',
            options: {
                scopes: SPOTIFY_SCOPES,
                redirectTo: buildRedirectUrl(redirectPath),
            },
        });

        if (error) throw error;
    };

    const startSpotifyOAuth = async (redirectPath: string, forcePrompt = false) => {
        const options = {
            scopes: SPOTIFY_SCOPES,
            redirectTo: buildRedirectUrl(redirectPath),
            queryParams: forcePrompt ? { show_dialog: 'true' } : undefined,
        };

        if (user.value && !linkedProviders.value.includes('spotify')) {
            const { error } = await supabase.auth.linkIdentity({
                provider: 'spotify',
                options,
            });

            if (error) throw error;
            return;
        }

        const { error } = await supabase.auth.signInWithOAuth({
            provider: 'spotify',
            options,
        });

        if (error) throw error;
    };

    const linkSpotify = async (redirectPath = '/setup/spotify', forcePrompt = false) => {
        if (!user.value) throw new Error('AUTH_REQUIRED');
        if (linkedProviders.value.includes('spotify') && !forcePrompt) return;

        await startSpotifyOAuth(redirectPath, forcePrompt);
    };

    const reauthorizeSpotify = async (redirectPath = '/setup/spotify') => {
        await startSpotifyOAuth(redirectPath, true);
    };

    const signOut = async () => {
        await supabase.auth.signOut();
        session.value = null;
        user.value = null;
        profile.value = null;
        clearSpotifyTokens();
    };

    return {
        user,
        session,
        profile,
        loading,
        initialized,
        profileLoading,
        onboardingSchemaReady,
        linkedProviders,
        hasSpotifyLinked,
        hasSpotifyApiAccess,
        needsSpotifyReconnect,
        hasProfileBasics,
        hasTasteProfile,
        displayName,
        avatarUrl,
        spotifyAccessToken,
        spotifyRefreshToken,
        canRefreshSpotifyAccess,
        nextOnboardingPath,
        needsOnboarding,
        initialize,
        refreshProfile,
        refreshSession,
        updateAccountProfile,
        saveTasteProfile,
        completeOnboarding,
        signUpWithEmail,
        signInWithEmail,
        signInWithSpotify,
        linkSpotify,
        reauthorizeSpotify,
        storeSpotifyTokens,
        clearSpotifyTokens,
        signOut,
    };
});
