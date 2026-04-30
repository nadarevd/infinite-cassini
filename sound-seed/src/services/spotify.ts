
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

const buildTrackRequest = (trackId: string, token: string) => {
    return fetch(`${SPOTIFY_API_URL}/tracks/${trackId}`, {
        headers: { Authorization: `Bearer ${token}` }
    });
};

const spotifyRequest = async (path: string, options: RequestInit = {}, retry = true) => {
    const authStore = useAuthStore();

    let token = await getFreshToken();
    if (!token) {
        throw new Error('SPOTIFY_AUTH_EXPIRED');
    }

    const response = await fetch(`${SPOTIFY_API_URL}${path}`, {
        ...options,
        headers: {
            Authorization: `Bearer ${token}`,
            'Content-Type': 'application/json',
            ...(options.headers || {}),
        },
    });

    if (response.status === 401 && retry) {
        const refreshedSession = await authStore.refreshSession(true);
        const refreshedToken = refreshedSession?.provider_token || extractIdentityToken(refreshedSession?.user?.identities as any[] | undefined);

        if (refreshedToken && refreshedToken !== token) {
            return fetch(`${SPOTIFY_API_URL}${path}`, {
                ...options,
                headers: {
                    Authorization: `Bearer ${refreshedToken}`,
                    'Content-Type': 'application/json',
                    ...(options.headers || {}),
                },
            });
        }
    }

    return response;
};

const getFreshToken = async () => {
    const authStore = useAuthStore();

    let token = authStore.spotifyAccessToken || extractIdentityToken(authStore.user?.identities as any[] | undefined);

    if (!token) {
        const session = await authStore.refreshSession(true);
        token = session?.provider_token || extractIdentityToken(session?.user?.identities as any[] | undefined);
    }

    return token;
};

export const searchTracks = async (query: string) => {
    const authStore = useAuthStore();
    if (!authStore.hasSpotifyLinked) {
        throw new Error('SPOTIFY_LINK_REQUIRED');
    }

    let token = await getFreshToken();

    if (!token) throw new Error('SPOTIFY_AUTH_EXPIRED');

    let response = await buildSearchRequest(query, token);

    if (response.status === 401) {
        const refreshedSession = await authStore.refreshSession(true);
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

export const getTrackDetails = async (trackId: string) => {
    const authStore = useAuthStore();
    if (!authStore.hasSpotifyLinked) {
        throw new Error('SPOTIFY_LINK_REQUIRED');
    }

    let token = await getFreshToken();

    if (!token) throw new Error('SPOTIFY_AUTH_EXPIRED');

    let response = await buildTrackRequest(trackId, token);

    if (response.status === 401) {
        const refreshedSession = await authStore.refreshSession(true);
        const refreshedToken = refreshedSession?.provider_token || extractIdentityToken(refreshedSession?.user?.identities as any[] | undefined);

        if (refreshedToken && refreshedToken !== token) {
            response = await buildTrackRequest(trackId, refreshedToken);
        }
    }

    if (!response.ok) {
        if (response.status === 401) {
            throw new Error('SPOTIFY_AUTH_EXPIRED');
        }

        throw new Error('Failed to fetch track details from Spotify');
    }

    return response.json();
};

export const getCurrentSpotifyUser = async () => {
    const authStore = useAuthStore();
    if (!authStore.hasSpotifyLinked) {
        throw new Error('SPOTIFY_LINK_REQUIRED');
    }

    const response = await spotifyRequest('/me');
    if (!response.ok) {
        if (response.status === 401) throw new Error('SPOTIFY_AUTH_EXPIRED');
        throw new Error('SPOTIFY_PROFILE_FAILED');
    }

    return response.json();
};

export const listCurrentUserPlaylists = async () => {
    const authStore = useAuthStore();
    if (!authStore.hasSpotifyLinked) {
        throw new Error('SPOTIFY_LINK_REQUIRED');
    }

    const playlists: any[] = [];
    let offset = 0;
    const limit = 50;

    while (offset < 500) {
        const response = await spotifyRequest(`/me/playlists?limit=${limit}&offset=${offset}`);
        if (!response.ok) {
            if (response.status === 401) throw new Error('SPOTIFY_AUTH_EXPIRED');
            if (response.status === 403) throw new Error('SPOTIFY_SCOPE_MISSING');
            throw new Error('SPOTIFY_PLAYLISTS_FAILED');
        }

        const data = await response.json();
        playlists.push(...(data.items || []));

        if (!data.next) break;
        offset += limit;
    }

    return playlists;
};

export const createPlaylist = async (userId: string, params: { name: string; description?: string; isPublic?: boolean }) => {
    const authStore = useAuthStore();
    if (!authStore.hasSpotifyLinked) {
        throw new Error('SPOTIFY_LINK_REQUIRED');
    }

    const response = await spotifyRequest(`/users/${encodeURIComponent(userId)}/playlists`, {
        method: 'POST',
        body: JSON.stringify({
            name: params.name,
            description: params.description || '',
            public: params.isPublic ?? false,
        }),
    });

    if (!response.ok) {
        if (response.status === 401) throw new Error('SPOTIFY_AUTH_EXPIRED');
        if (response.status === 403) throw new Error('SPOTIFY_SCOPE_MISSING');
        throw new Error('SPOTIFY_PLAYLIST_CREATE_FAILED');
    }

    return response.json();
};

export const addTracksToPlaylist = async (playlistId: string, trackUris: string[]) => {
    if (!trackUris.length) return;

    const chunkSize = 100;
    for (let i = 0; i < trackUris.length; i += chunkSize) {
        const chunk = trackUris.slice(i, i + chunkSize);
        const response = await spotifyRequest(`/playlists/${encodeURIComponent(playlistId)}/tracks`, {
            method: 'POST',
            body: JSON.stringify({ uris: chunk }),
        });

        if (!response.ok) {
            if (response.status === 401) throw new Error('SPOTIFY_AUTH_EXPIRED');
            if (response.status === 403) throw new Error('SPOTIFY_SCOPE_MISSING');
            throw new Error('SPOTIFY_PLAYLIST_UPDATE_FAILED');
        }
    }
};
