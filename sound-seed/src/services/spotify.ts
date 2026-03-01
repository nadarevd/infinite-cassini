
import { useAuthStore } from '@/stores/auth';
import { supabase } from '@/supabase';

const SPOTIFY_API_URL = 'https://api.spotify.com/v1';

export const searchTracks = async (query: string) => {
    const authStore = useAuthStore();
    let token = authStore.user?.identities?.[0]?.identity_data?.provider_access_token;

    // Fallback: Check raw session if store is not ready
    if (!token) {
        const { data } = await supabase.auth.getSession();

        // Try getting token from session object top-level if available
        if (data.session?.provider_token) token = data.session.provider_token;
        // Or try getting it from user identities in session
        else if (data.session?.user?.identities?.[0]?.identity_data?.provider_access_token) {
            token = data.session.user.identities[0].identity_data.provider_access_token;
        }
    }

    if (!token) throw new Error('SPOTIFY_AUTH_EXPIRED');

    const response = await fetch(`${SPOTIFY_API_URL}/search?q=${encodeURIComponent(query)}&type=track&limit=10`, {
        headers: { Authorization: `Bearer ${token}` }
    });

    if (!response.ok) {
        if (response.status === 401) {
            throw new Error('SPOTIFY_AUTH_EXPIRED');
        }
        throw new Error('Failed to fetch from Spotify');
    }

    const data = await response.json();
    return data.tracks.items;
};
