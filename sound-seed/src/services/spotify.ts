
import { useAuthStore } from '@/stores/auth';

const SPOTIFY_API_URL = 'https://api.spotify.com/v1';
const SPOTIFY_ACCOUNTS_URL = 'https://accounts.spotify.com/api/token';

const extractIdentityAccessToken = (identities: any[] | undefined) => {
    return identities?.find(identity => identity.provider === 'spotify')?.identity_data?.provider_access_token || null;
};

const extractIdentityRefreshToken = (identities: any[] | undefined) => {
    return identities?.find(identity => identity.provider === 'spotify')?.identity_data?.provider_refresh_token || null;
};

const buildSearchRequest = (query: string, token: string, type: 'track' | 'album' = 'track') => {
    return fetch(`${SPOTIFY_API_URL}/search?q=${encodeURIComponent(query)}&type=${type}&limit=10`, {
        headers: { Authorization: `Bearer ${token}` }
    });
};

const buildTrackRequest = (trackId: string, token: string) => {
    return fetch(`${SPOTIFY_API_URL}/tracks/${trackId}`, {
        headers: { Authorization: `Bearer ${token}` }
    });
};

const resolveFallbackPreviewUrl = async (trackName?: string | null, artistName?: string | null) => {
    if (!trackName || !artistName) {
        return null;
    }

    const response = await fetch(
        `https://itunes.apple.com/search?term=${encodeURIComponent(`${trackName} ${artistName}`)}&entity=song&limit=5`
    );

    if (!response.ok) {
        return null;
    }

    const data = await response.json().catch(() => null);
    const results = Array.isArray(data?.results) ? data.results : [];
    const normalizedTrackName = trackName.toLowerCase().trim();
    const normalizedArtistName = artistName.toLowerCase().trim();

    const exactMatch = results.find((result: any) => {
        const candidateTrack = typeof result?.trackName === 'string' ? result.trackName.toLowerCase().trim() : '';
        const candidateArtist = typeof result?.artistName === 'string' ? result.artistName.toLowerCase().trim() : '';

        return candidateTrack === normalizedTrackName && candidateArtist === normalizedArtistName;
    });

    const fallbackMatch = exactMatch || results.find((result: any) => typeof result?.previewUrl === 'string');
    return typeof fallbackMatch?.previewUrl === 'string' ? fallbackMatch.previewUrl : null;
};

const refreshSpotifyAccessToken = async () => {
    const authStore = useAuthStore();
    const refreshToken = authStore.spotifyRefreshToken || extractIdentityRefreshToken(authStore.user?.identities as any[] | undefined);
    const clientId = import.meta.env.VITE_SPOTIFY_CLIENT_ID;

    if (!refreshToken || !clientId) {
        return null;
    }

    const response = await fetch(SPOTIFY_ACCOUNTS_URL, {
        method: 'POST',
        headers: {
            'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: new URLSearchParams({
            grant_type: 'refresh_token',
            refresh_token: refreshToken,
            client_id: clientId,
        }),
    });

    const data = await response.json().catch(() => null);

    if (!response.ok) {
        if (data?.error === 'invalid_grant') {
            authStore.clearSpotifyTokens();
        }

        return null;
    }

    const accessToken = typeof data?.access_token === 'string' ? data.access_token : null;
    if (!accessToken) {
        return null;
    }

    const nextRefreshToken = typeof data?.refresh_token === 'string' ? data.refresh_token : refreshToken;
    authStore.storeSpotifyTokens(accessToken, nextRefreshToken, true);

    return accessToken;
};

const recoverSpotifyToken = async (currentToken?: string | null) => {
    const authStore = useAuthStore();

    const directRefreshToken = await refreshSpotifyAccessToken();
    if (directRefreshToken && directRefreshToken !== currentToken) {
        return directRefreshToken;
    }

    const refreshedSession = await authStore.refreshSession(true);
    const sessionToken = refreshedSession?.provider_token || extractIdentityAccessToken(refreshedSession?.user?.identities as any[] | undefined);

    if (sessionToken && sessionToken !== currentToken) {
        return sessionToken;
    }

    const refreshedAfterSession = await refreshSpotifyAccessToken();
    if (refreshedAfterSession && refreshedAfterSession !== currentToken) {
        return refreshedAfterSession;
    }

    return null;
};

const spotifyRequest = async (path: string, options: RequestInit = {}, retry = true) => {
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
        const refreshedToken = await recoverSpotifyToken(token);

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

    let token = authStore.spotifyAccessToken || extractIdentityAccessToken(authStore.user?.identities as any[] | undefined);

    if (!token) {
        token = await recoverSpotifyToken();
    }

    return token;
};

const searchSpotifyItems = async (query: string, type: 'track' | 'album') => {
    const authStore = useAuthStore();
    if (!authStore.hasSpotifyLinked) {
        throw new Error('SPOTIFY_LINK_REQUIRED');
    }

    let token = await getFreshToken();

    if (!token) throw new Error('SPOTIFY_AUTH_EXPIRED');

    let response = await buildSearchRequest(query, token, type);

    if (response.status === 401) {
        const refreshedToken = await recoverSpotifyToken(token);

        if (refreshedToken && refreshedToken !== token) {
            response = await buildSearchRequest(query, refreshedToken, type);
        }
    }

    if (!response.ok) {
        if (response.status === 401) {
            throw new Error('SPOTIFY_AUTH_EXPIRED');
        }

        throw new Error('Failed to fetch from Spotify');
    }

    const data = await response.json();
    return type === 'album' ? data.albums.items : data.tracks.items;
};

export const searchTracks = async (query: string) => {
    return searchSpotifyItems(query, 'track');
};

export const searchAlbums = async (query: string) => {
    return searchSpotifyItems(query, 'album');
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
        const refreshedToken = await recoverSpotifyToken(token);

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

    const track = await response.json();

    if (!track?.preview_url) {
        const fallbackPreviewUrl = await resolveFallbackPreviewUrl(track?.name, track?.artists?.[0]?.name);

        if (fallbackPreviewUrl) {
            return {
                ...track,
                preview_url: fallbackPreviewUrl,
            };
        }
    }

    return track;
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
