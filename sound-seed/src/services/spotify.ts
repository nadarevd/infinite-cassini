
import { useAuthStore } from '@/stores/auth';
import { supabase } from '@/supabase';

const SPOTIFY_API_URL = 'https://api.spotify.com/v1';

export const searchTracks = async (query: string) => {
    const authStore = useAuthStore();
    let token = authStore.user?.identities?.[0]?.identity_data?.provider_access_token;

    console.log('AuthStore User:', authStore.user);

    // Fallback: Check raw session if store is not ready
    if (!token) {
        console.log('Store token missing, checking session...');
        const { data } = await supabase.auth.getSession();
        console.log('Session Data:', data.session);

        // Try getting token from session object top-level if available
        if (data.session?.provider_token) {
            token = data.session.provider_token;
            console.log('Found token in session.provider_token');
        }
        // Or try getting it from user identities in session
        else if (data.session?.user?.identities?.[0]?.identity_data?.provider_access_token) {
            token = data.session.user.identities[0].identity_data.provider_access_token;
            console.log('Found token in session.user.identities');
        }
    }

    if (!token) {
        console.error('No token found in store or session.');
        throw new Error('No Spotify access token found. Please log in again.');
    }

    const response = await fetch(`${SPOTIFY_API_URL}/search?q=${encodeURIComponent(query)}&type=track&limit=5`, {
        headers: {
            Authorization: `Bearer ${token}`
        }
    });

    if (!response.ok) {
        throw new Error('Failed to fetch from Spotify');
    }

    const data = await response.json();
    return data.tracks.items;
};
