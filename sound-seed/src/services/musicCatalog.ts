import type { MusicCatalogTrack, MusicProviderCapabilities, MusicProviderId } from '@/types/music';

const YT_MUSIC_SEARCH_ENDPOINT = '/api/ytmusic-search';
export const MUSIC_SEARCH_ERROR_MESSAGE = 'Music search is temporarily unavailable right now.';

export interface MusicCatalogProvider {
  id: MusicProviderId;
  capabilities: MusicProviderCapabilities;
  searchTracks(query: string): Promise<MusicCatalogTrack[]>;
}

export const musicCatalogProvider: MusicCatalogProvider = {
  id: 'youtube',
  capabilities: {
    search: true,
    previews: false,
    userLibrary: false,
    userPlaylists: false,
  },
  async searchTracks(query: string) {
    const trimmedQuery = query.trim();
    if (!trimmedQuery) return [];

    const response = await fetch(`${YT_MUSIC_SEARCH_ENDPOINT}?${new URLSearchParams({ q: trimmedQuery })}`);

    let payload: { tracks?: MusicCatalogTrack[]; error?: string } | null = null;
    const contentType = response.headers.get('content-type') || '';

    if (contentType.includes('application/json')) {
      payload = await response.json();
    }

    if (!response.ok) {
      throw new Error(payload?.error || MUSIC_SEARCH_ERROR_MESSAGE);
    }

    if (!payload) {
      throw new Error('Search API returned an unexpected response.');
    }

    if (payload.error) {
      throw new Error(payload.error);
    }

    return payload.tracks || [];
  },
};