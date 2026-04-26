
import { useAuthStore } from '@/stores/auth';

const SPOTIFY_API_URL = 'https://api.spotify.com/v1';

const extractIdentityToken = (identities: any[] | undefined) => {
    return identities?.find(identity => identity.provider === 'spotify')?.identity_data?.provider_access_token || null;
};

const buildSearchRequest = (query: string, token: string) => {
    return fetch(`${SPOTIFY_API_URL}/search?q=${encodeURIComponent(query)}&type=track&limit=10`, {
        headers: { Authorization: `Bearer ${token}` }
    });
};

export const searchTracks = async (query: string) => {
    const authStore = useAuthStore();
    if (!authStore.hasSpotifyLinked) {
        throw new Error('SPOTIFY_LINK_REQUIRED');
    }

    let token = authStore.spotifyAccessToken || extractIdentityToken(authStore.user?.identities as any[] | undefined);

    if (!token) {
        const session = await authStore.refreshSession();
        token = session?.provider_token || extractIdentityToken(session?.user?.identities as any[] | undefined);
    }

    if (!token) throw new Error('SPOTIFY_AUTH_EXPIRED');

    let response = await buildSearchRequest(query, token);

    if (response.status === 401) {
        const refreshedSession = await authStore.refreshSession();
        const refreshedToken = refreshedSession?.provider_token || extractIdentityToken(refreshedSession?.user?.identities as any[] | undefined);

        if (refreshedToken && refreshedToken !== token) {
            response = await buildSearchRequest(query, refreshedToken);
        }
    }

    if (!response.ok) {
        if (response.status === 401) {
            throw new Error('SPOTIFY_AUTH_EXPIRED');
        }

        throw new Error('Failed to fetch from Spotify');
    }

    const data = await response.json();
    return data.tracks.items;
};
