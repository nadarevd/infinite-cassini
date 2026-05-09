
import { defineStore } from 'pinia';
import { computed, ref } from 'vue';
import type { Session, User } from '@supabase/supabase-js';
import { supabase } from '@/supabase';
import type {
    AccountDetailsInput,
    AccountProfile,
    AccountProfileInput,
    FavoriteAlbumEntry,
    ProfileSocialStats,
    PublicProfile,
    PublicProfileInput,
    TasteProfile,
    TasteProfileInput,
} from '@/types/account';

const SPOTIFY_SCOPES = 'user-read-email user-library-read playlist-read-private playlist-modify-public playlist-modify-private user-read-private';
const ACCOUNT_SCHEMA_ERROR = 'SoundSeed account tables are missing. Run the Supabase onboarding SQL before finishing setup.';
const PUBLIC_PROFILE_SCHEMA_ERROR = 'SoundSeed public profile table is missing. Run the public profile SQL before editing or sharing profiles.';
const PROFILE_FOLLOW_SCHEMA_ERROR = 'SoundSeed follow table is missing. Run the latest public profile SQL before using follows.';
const SPOTIFY_TOKEN_STORAGE_KEY = 'soundseed.spotify.oauth';
const AUTH_REDIRECT_STORAGE_KEY = 'soundseed.auth.redirect';

type AccountProfileRow = Omit<AccountProfile, 'taste_profile'> & {
    user_music_tastes?: TasteProfile[] | TasteProfile | null;
};

type PublicProfileRow = PublicProfile;

const ACCOUNT_PROFILE_SELECT = `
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
`;

const PUBLIC_PROFILE_SELECT = `
    user_id,
    handle,
    display_name,
    avatar_url,
    banner_url,
    status_text,
    bio,
    favorite_albums,
    provider_connections,
    show_provider_connections,
    joined_at,
    created_at,
    updated_at
`;

type StoredSpotifyTokens = {
    userId: string;
    accessToken: string | null;
    refreshToken: string | null;
};

let authListenerBound = false;
let tokenRefreshTimer: ReturnType<typeof setInterval> | null = null;

const isMissingAccountSchema = (error: { code?: string; message?: string } | null | undefined) => {
    const message = error?.message || '';

    return error?.code === '42P01' ||
        message.includes('user_profiles') ||
        message.includes('user_music_tastes');
};

const isMissingPublicProfileSchema = (error: { code?: string; message?: string } | null | undefined) => {
    const message = error?.message || '';

    return error?.code === '42P01' || message.includes('public_profiles');
};

const isMissingProfileFollowSchema = (error: { code?: string; message?: string } | null | undefined) => {
    const message = error?.message || '';

    return error?.code === '42P01' || message.includes('profile_follows');
};

const normalizeText = (value: string | null | undefined) => {
    if (!value) return null;

    const trimmed = value.trim();
    return trimmed.length > 0 ? trimmed : null;
};

const resolveNullableText = (value: string | null | undefined, fallbackValue: string | null) => {
    return value === undefined ? fallbackValue : normalizeText(value);
};

const normalizeHandle = (value: string | null | undefined) => {
    const normalized = (value || '')
        .toLowerCase()
        .trim()
        .replace(/['’]/g, '')
        .replace(/[^a-z0-9]+/g, '-')
        .replace(/^-+|-+$/g, '')
        .slice(0, 32);

    return normalized || 'listener';
};

const sameStringArray = (left: string[] | null | undefined, right: string[] | null | undefined) => {
    const leftValue = [...(left || [])].sort().join('|');
    const rightValue = [...(right || [])].sort().join('|');

    return leftValue === rightValue;
};

const sanitizeFavoriteAlbums = (albums: FavoriteAlbumEntry[] | null | undefined) => {
    return (albums || [])
        .map(album => ({
            album_name: (album?.album_name || '').trim(),
            artist_name: (album?.artist_name || '').trim(),
            album_art_url: normalizeText(album?.album_art_url),
        }))
        .filter(album => album.album_name && album.artist_name)
        .slice(0, 5);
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

const buildDefaultHandle = (user: User, displayName?: string | null) => {
    const handleBase = normalizeHandle(displayName || inferDisplayName(user)).slice(0, 24);
    return `${handleBase}-${user.id.slice(0, 6).toLowerCase()}`;
};

const buildSeedPublicProfile = (user: User, accountProfile: AccountProfile | null): PublicProfile => ({
    user_id: user.id,
    handle: buildDefaultHandle(user, accountProfile?.display_name),
    display_name: accountProfile?.display_name || inferDisplayName(user),
    avatar_url: accountProfile?.avatar_url || normalizeText(user.user_metadata?.avatar_url),
    banner_url: null,
    status_text: null,
    bio: null,
    favorite_albums: [],
    provider_connections: collectProviders(user),
    show_provider_connections: true,
    joined_at: user.created_at || accountProfile?.created_at || new Date().toISOString(),
    created_at: accountProfile?.created_at,
    updated_at: accountProfile?.updated_at,
});

const mapProfileRow = (row: AccountProfileRow): AccountProfile => {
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

const mapPublicProfileRow = (row: PublicProfileRow): PublicProfile => ({
    user_id: row.user_id,
    handle: row.handle,
    display_name: row.display_name,
    avatar_url: row.avatar_url,
    banner_url: row.banner_url,
    status_text: row.status_text,
    bio: row.bio,
    favorite_albums: sanitizeFavoriteAlbums(row.favorite_albums),
    provider_connections: row.provider_connections || [],
    show_provider_connections: row.show_provider_connections,
    joined_at: row.joined_at,
    created_at: row.created_at,
    updated_at: row.updated_at,
});

const buildRedirectUrl = (path: string) => {
    // Prefer explicit config over window.location.origin
    const baseUrl = import.meta.env.VITE_SITE_URL || window.location.origin;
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

const normalizeAuthRedirect = (value: string | null | undefined) => {
    if (!value) return null;

    const trimmed = value.trim();
    if (!trimmed.startsWith('/') || trimmed.startsWith('//')) {
        return null;
    }

    return trimmed;
};

const readStoredAuthRedirect = () => {
    if (typeof window === 'undefined') return null;

    try {
        return normalizeAuthRedirect(window.sessionStorage.getItem(AUTH_REDIRECT_STORAGE_KEY));
    } catch {
        return null;
    }
};

const writeStoredAuthRedirect = (path: string | null) => {
    if (typeof window === 'undefined') return;

    try {
        if (!path) {
            window.sessionStorage.removeItem(AUTH_REDIRECT_STORAGE_KEY);
            return;
        }

        window.sessionStorage.setItem(AUTH_REDIRECT_STORAGE_KEY, path);
    } catch {
        // Ignore storage failures and fall back to default auth routing.
    }
};

export const useAuthStore = defineStore('auth', () => {
    const user = ref<User | null>(null);
    const session = ref<Session | null>(null);
    const profile = ref<AccountProfile | null>(null);
    const publicProfile = ref<PublicProfile | null>(null);
    const loading = ref(true);
    const initialized = ref(false);
    const profileLoading = ref(false);
    const publicProfileLoading = ref(false);
    const onboardingSchemaReady = ref(true);
    const publicProfileSchemaReady = ref(true);
    const storedSpotifyTokens = ref<StoredSpotifyTokens | null>(readStoredSpotifyTokens());
    const storedAuthRedirect = ref<string | null>(readStoredAuthRedirect());

    const clearSpotifyTokens = () => {
        storedSpotifyTokens.value = null;
        writeStoredSpotifyTokens(null);
    };

    const persistAuthRedirect = (path?: string | null) => {
        const nextPath = normalizeAuthRedirect(path);
        storedAuthRedirect.value = nextPath;
        writeStoredAuthRedirect(nextPath);
    };

    const consumeAuthRedirect = () => {
        const nextPath = storedAuthRedirect.value;
        storedAuthRedirect.value = null;
        writeStoredAuthRedirect(null);
        return nextPath;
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
    const displayName = computed(() => publicProfile.value?.display_name || profile.value?.display_name || (user.value ? inferDisplayName(user.value) : 'Music Explorer'));
    const avatarUrl = computed(() => publicProfile.value?.avatar_url || profile.value?.avatar_url || normalizeText(user.value?.user_metadata?.avatar_url));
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
        displayName.value &&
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
            if (isMissingAccountSchema(error)) {
                onboardingSchemaReady.value = false;
                profile.value = { ...seedProfile, taste_profile: null };
                return seedProfile;
            }

            throw error;
        }

        onboardingSchemaReady.value = true;

        return seedProfile;
    };

    const buildPublicProfileRecord = (payload: Partial<PublicProfileInput>) => {
        if (!user.value) throw new Error('AUTH_REQUIRED');

        const fallbackProfile = publicProfile.value || buildSeedPublicProfile(user.value, profile.value);

        return {
            user_id: user.value.id,
            handle: normalizeHandle(payload.handle === undefined ? fallbackProfile.handle : payload.handle),
            display_name: normalizeText(payload.display_name) || fallbackProfile.display_name,
            avatar_url: resolveNullableText(payload.avatar_url, fallbackProfile.avatar_url),
            banner_url: resolveNullableText(payload.banner_url, fallbackProfile.banner_url),
            status_text: resolveNullableText(payload.status_text, fallbackProfile.status_text),
            bio: resolveNullableText(payload.bio, fallbackProfile.bio),
            favorite_albums: sanitizeFavoriteAlbums(payload.favorite_albums === undefined ? fallbackProfile.favorite_albums : payload.favorite_albums),
            provider_connections: linkedProviders.value,
            show_provider_connections: payload.show_provider_connections ?? fallbackProfile.show_provider_connections,
            joined_at: fallbackProfile.joined_at || user.value.created_at || new Date().toISOString(),
        };
    };

    const upsertSeedPublicProfile = async (payload: Partial<PublicProfileInput> = {}) => {
        if (!user.value) {
            publicProfile.value = null;
            return null;
        }

        const record = buildPublicProfileRecord(payload);
        const { error } = await supabase.from('public_profiles').upsert(record, {
            onConflict: 'user_id',
        });

        if (error) {
            if (isMissingPublicProfileSchema(error)) {
                publicProfileSchemaReady.value = false;
                publicProfile.value = buildSeedPublicProfile(user.value, profile.value);
                return publicProfile.value;
            }

            throw error;
        }

        publicProfileSchemaReady.value = true;

        return record;
    };

    const buildPublicProfileSystemPatch = (currentProfile: PublicProfile) => {
        if (!user.value) {
            return {} as Partial<PublicProfile>;
        }

        const providerConnections = linkedProviders.value;
        const patch: Partial<PublicProfile> = {};

        if (!sameStringArray(currentProfile.provider_connections, providerConnections)) {
            patch.provider_connections = providerConnections;
        }

        if (!currentProfile.joined_at) {
            patch.joined_at = user.value.created_at || profile.value?.created_at || new Date().toISOString();
        }

        return patch;
    };

    const refreshProfile = async () => {
        if (!user.value) {
            profile.value = null;
            return null;
        }

        profileLoading.value = true;

        const { data, error } = await supabase
            .from('user_profiles')
            .select(ACCOUNT_PROFILE_SELECT)
            .eq('user_id', user.value.id)
            .maybeSingle<AccountProfileRow>();

        if (error) {
            if (isMissingAccountSchema(error)) {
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
                .select(ACCOUNT_PROFILE_SELECT)
                .eq('user_id', user.value.id)
                .maybeSingle<AccountProfileRow>();

            profileLoading.value = false;

            if (seededError) {
                if (isMissingAccountSchema(seededError)) {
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

    const refreshPublicProfile = async () => {
        if (!user.value) {
            publicProfile.value = null;
            return null;
        }

        publicProfileLoading.value = true;

        const { data, error } = await supabase
            .from('public_profiles')
            .select(PUBLIC_PROFILE_SELECT)
            .eq('user_id', user.value.id)
            .maybeSingle<PublicProfileRow>();

        if (error) {
            if (isMissingPublicProfileSchema(error)) {
                publicProfileSchemaReady.value = false;
                publicProfile.value = buildSeedPublicProfile(user.value, profile.value);
                publicProfileLoading.value = false;
                return publicProfile.value;
            }

            publicProfileLoading.value = false;
            throw error;
        }

        publicProfileSchemaReady.value = true;

        if (!data) {
            await upsertSeedPublicProfile({
                display_name: profile.value?.display_name || inferDisplayName(user.value),
                avatar_url: profile.value?.avatar_url || normalizeText(user.value.user_metadata?.avatar_url),
            });

            if (!publicProfileSchemaReady.value) {
                publicProfileLoading.value = false;
                return publicProfile.value;
            }

            const { data: seeded, error: seededError } = await supabase
                .from('public_profiles')
                .select(PUBLIC_PROFILE_SELECT)
                .eq('user_id', user.value.id)
                .maybeSingle<PublicProfileRow>();

            if (seededError) {
                publicProfileLoading.value = false;

                if (isMissingPublicProfileSchema(seededError)) {
                    publicProfileSchemaReady.value = false;
                    publicProfile.value = buildSeedPublicProfile(user.value, profile.value);
                    return publicProfile.value;
                }

                throw seededError;
            }

            publicProfile.value = seeded ? mapPublicProfileRow(seeded) : buildSeedPublicProfile(user.value, profile.value);
            publicProfileLoading.value = false;
            return publicProfile.value;
        }

        let nextPublicProfile = mapPublicProfileRow(data);
        const systemPatch = buildPublicProfileSystemPatch(nextPublicProfile);

        if (Object.keys(systemPatch).length > 0) {
            const { data: patched, error: patchError } = await supabase
                .from('public_profiles')
                .update(systemPatch)
                .eq('user_id', user.value.id)
                .select(PUBLIC_PROFILE_SELECT)
                .maybeSingle<PublicProfileRow>();

            if (patchError) {
                publicProfileLoading.value = false;

                if (isMissingPublicProfileSchema(patchError)) {
                    publicProfileSchemaReady.value = false;
                    publicProfile.value = buildSeedPublicProfile(user.value, profile.value);
                    return publicProfile.value;
                }

                throw patchError;
            }

            nextPublicProfile = patched ? mapPublicProfileRow(patched) : { ...nextPublicProfile, ...systemPatch };
        }

        publicProfile.value = nextPublicProfile;
        publicProfileLoading.value = false;

        return publicProfile.value;
    };

    const refreshAllProfiles = async () => {
        await refreshProfile();
        await refreshPublicProfile();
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

    const stopTokenRefreshTimer = () => {
        if (tokenRefreshTimer !== null) {
            clearInterval(tokenRefreshTimer);
            tokenRefreshTimer = null;
        }
    };

    const startTokenRefreshTimer = () => {
        stopTokenRefreshTimer();

        tokenRefreshTimer = setInterval(async () => {
            if (!session.value?.expires_at || !user.value) return;

            const secondsUntilExpiry = session.value.expires_at - Math.floor(Date.now() / 1000);

            // Refresh proactively 5 minutes before the session expires
            if (secondsUntilExpiry < 300 && secondsUntilExpiry > 0) {
                await refreshSession(true);
            }
        }, 60_000); // Check once per minute
    };

    const initialize = async () => {
        if (initialized.value) {
            return;
        }

        loading.value = true;

        const currentSession = await refreshSession();
        if (currentSession?.user) {
            await refreshAllProfiles();
            startTokenRefreshTimer();
        } else {
            profile.value = null;
            publicProfile.value = null;
        }

        if (!authListenerBound) {
            supabase.auth.onAuthStateChange(async (event, nextSession) => {
                session.value = nextSession;
                user.value = nextSession?.user || null;
                syncSpotifyTokens(nextSession, nextSession?.user || null);

                if (!nextSession?.user) {
                    profile.value = null;
                    publicProfile.value = null;
                    stopTokenRefreshTimer();
                    loading.value = false;
                    initialized.value = true;
                    return;
                }

                if (event === 'SIGNED_IN' || event === 'USER_UPDATED' || !profile.value) {
                    await refreshAllProfiles();
                    startTokenRefreshTimer();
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

    const syncPublicProfileFromAccount = async (payload: Pick<AccountProfileInput, 'display_name' | 'avatar_url'>) => {
        if (!user.value) return;

        try {
            await upsertSeedPublicProfile({
                display_name: payload.display_name,
                avatar_url: payload.avatar_url,
            });
        } catch (error: any) {
            if (isMissingPublicProfileSchema(error)) {
                publicProfileSchemaReady.value = false;
                return;
            }

            throw error;
        }
    };

    const updateAccountProfile = async (payload: AccountProfileInput) => {
        if (!user.value) throw new Error('AUTH_REQUIRED');
        if (!onboardingSchemaReady.value) throw new Error(ACCOUNT_SCHEMA_ERROR);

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
            if (isMissingAccountSchema(error)) {
                onboardingSchemaReady.value = false;
                throw new Error(ACCOUNT_SCHEMA_ERROR);
            }

            throw error;
        }

        await syncUserMetadata(payload);
        await refreshProfile();
        await syncPublicProfileFromAccount(payload);
        await refreshPublicProfile();
    };

    const updateAccountDetails = async (payload: AccountDetailsInput) => {
        await updateAccountProfile({
            display_name: displayName.value,
            first_name: payload.first_name,
            last_name: payload.last_name,
            birthdate: payload.birthdate,
            avatar_url: avatarUrl.value,
        });
    };

    const updatePublicProfile = async (payload: PublicProfileInput) => {
        if (!user.value) throw new Error('AUTH_REQUIRED');
        if (!publicProfileSchemaReady.value) throw new Error(PUBLIC_PROFILE_SCHEMA_ERROR);

        const nextHandle = normalizeHandle(payload.handle);
        if (nextHandle.length < 3) {
            throw new Error('Handle must be at least 3 characters long.');
        }

        if (!normalizeText(payload.display_name)) {
            throw new Error('Display name is required.');
        }

        const record = buildPublicProfileRecord(payload);
        const { error } = await supabase.from('public_profiles').upsert(record, {
            onConflict: 'user_id',
        });

        if (error) {
            if (isMissingPublicProfileSchema(error)) {
                publicProfileSchemaReady.value = false;
                throw new Error(PUBLIC_PROFILE_SCHEMA_ERROR);
            }

            if (error.code === '23505') {
                throw new Error('That handle is already taken.');
            }

            throw error;
        }

        await refreshPublicProfile();
    };

    const getPublicProfileByHandle = async (handle: string) => {
        const normalized = normalizeHandle(handle);
        const { data, error } = await supabase
            .from('public_profiles')
            .select(PUBLIC_PROFILE_SELECT)
            .eq('handle', normalized)
            .maybeSingle<PublicProfileRow>();

        if (error) {
            if (isMissingPublicProfileSchema(error)) {
                publicProfileSchemaReady.value = false;
                throw new Error(PUBLIC_PROFILE_SCHEMA_ERROR);
            }

            throw error;
        }

        publicProfileSchemaReady.value = true;

        return data ? mapPublicProfileRow(data) : null;
    };

    const getProfileSocialStats = async (profileUserId: string): Promise<ProfileSocialStats> => {
        if (!profileUserId) {
            return {
                follower_count: 0,
                following_count: 0,
                is_following: false,
            };
        }

        const relationPromise = user.value
            ? supabase
                .from('profile_follows')
                .select('follower_user_id')
                .eq('follower_user_id', user.value.id)
                .eq('following_user_id', profileUserId)
                .maybeSingle<{ follower_user_id: string }>()
            : Promise.resolve({ data: null, error: null });

        const [followersResult, followingResult, relationResult] = await Promise.all([
            supabase
                .from('profile_follows')
                .select('following_user_id', { count: 'exact', head: true })
                .eq('following_user_id', profileUserId),
            supabase
                .from('profile_follows')
                .select('follower_user_id', { count: 'exact', head: true })
                .eq('follower_user_id', profileUserId),
            relationPromise,
        ]);

        const error = followersResult.error || followingResult.error || relationResult.error;
        if (error) {
            if (isMissingProfileFollowSchema(error)) {
                throw new Error(PROFILE_FOLLOW_SCHEMA_ERROR);
            }

            throw error;
        }

        return {
            follower_count: followersResult.count || 0,
            following_count: followingResult.count || 0,
            is_following: Boolean(relationResult.data),
        };
    };

    const followProfile = async (profileUserId: string) => {
        if (!user.value) throw new Error('AUTH_REQUIRED');

        if (profileUserId === user.value.id) {
            return getProfileSocialStats(profileUserId);
        }

        const { error } = await supabase.from('profile_follows').upsert({
            follower_user_id: user.value.id,
            following_user_id: profileUserId,
        }, {
            onConflict: 'follower_user_id,following_user_id',
        });

        if (error) {
            if (isMissingProfileFollowSchema(error)) {
                throw new Error(PROFILE_FOLLOW_SCHEMA_ERROR);
            }

            if (error.code === '23514') {
                throw new Error('You cannot follow your own profile.');
            }

            throw error;
        }

        return getProfileSocialStats(profileUserId);
    };

    const unfollowProfile = async (profileUserId: string) => {
        if (!user.value) throw new Error('AUTH_REQUIRED');

        const { error } = await supabase
            .from('profile_follows')
            .delete()
            .eq('follower_user_id', user.value.id)
            .eq('following_user_id', profileUserId);

        if (error) {
            if (isMissingProfileFollowSchema(error)) {
                throw new Error(PROFILE_FOLLOW_SCHEMA_ERROR);
            }

            throw error;
        }

        return getProfileSocialStats(profileUserId);
    };

    const saveTasteProfile = async (payload: TasteProfileInput) => {
        if (!user.value) throw new Error('AUTH_REQUIRED');
        if (!onboardingSchemaReady.value) throw new Error(ACCOUNT_SCHEMA_ERROR);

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
            if (isMissingAccountSchema(error)) {
                onboardingSchemaReady.value = false;
                throw new Error(ACCOUNT_SCHEMA_ERROR);
            }

            throw error;
        }

        await refreshProfile();
        await refreshPublicProfile();
    };

    const completeOnboarding = async () => {
        if (!user.value) throw new Error('AUTH_REQUIRED');
        if (!onboardingSchemaReady.value) throw new Error(ACCOUNT_SCHEMA_ERROR);

        const { error } = await supabase
            .from('user_profiles')
            .update({
                onboarding_completed: true,
                setup_completed_at: new Date().toISOString(),
                spotify_connected: hasSpotifyLinked.value,
            })
            .eq('user_id', user.value.id);

        if (error) {
            if (isMissingAccountSchema(error)) {
                onboardingSchemaReady.value = false;
                throw new Error(ACCOUNT_SCHEMA_ERROR);
            }

            throw error;
        }

        await refreshProfile();
        await refreshPublicProfile();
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
            publicProfile.value = null;
        }

        if (data.session && data.user) {
            await upsertSeedProfile();
            await refreshAllProfiles();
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
        await refreshAllProfiles();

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

    const signInWithGoogle = async (redirectPath = '/auth') => {
        const { error } = await supabase.auth.signInWithOAuth({
            provider: 'google',
            options: {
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
        stopTokenRefreshTimer();
        await supabase.auth.signOut();
        session.value = null;
        user.value = null;
        profile.value = null;
        publicProfile.value = null;
        clearSpotifyTokens();
    };

    return {
        user,
        session,
        profile,
        publicProfile,
        loading,
        initialized,
        profileLoading,
        publicProfileLoading,
        onboardingSchemaReady,
        publicProfileSchemaReady,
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
        refreshPublicProfile,
        refreshSession,
        updateAccountProfile,
        updateAccountDetails,
        updatePublicProfile,
        getPublicProfileByHandle,
        getProfileSocialStats,
        followProfile,
        unfollowProfile,
        saveTasteProfile,
        completeOnboarding,
        signUpWithEmail,
        signInWithEmail,
        signInWithGoogle,
        signInWithSpotify,
        linkSpotify,
        reauthorizeSpotify,
        persistAuthRedirect,
        consumeAuthRedirect,
        storeSpotifyTokens,
        clearSpotifyTokens,
        signOut,
    };
});
