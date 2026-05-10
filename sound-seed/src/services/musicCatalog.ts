import type { MusicCatalogTrack, MusicProviderCapabilities, MusicProviderId } from '@/types/music';

export const MUSIC_SEARCH_UNAVAILABLE_MESSAGE = 'Music search is temporarily unavailable while SoundSeed switches providers.';

export interface MusicCatalogProvider {
  id: MusicProviderId;
  capabilities: MusicProviderCapabilities;
  searchTracks(query: string): Promise<MusicCatalogTrack[]>;
}

export const unavailableMusicCatalogProvider: MusicCatalogProvider = {
  id: 'soundcloud',
  capabilities: {
    search: false,
    previews: false,
    userLibrary: false,
    userPlaylists: false,
  },
  async searchTracks() {
    throw new Error(MUSIC_SEARCH_UNAVAILABLE_MESSAGE);
  },
};