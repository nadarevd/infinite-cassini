export type MusicProviderId = 'soundcloud' | 'apple-music' | 'youtube-music' | 'massive-music';

export interface MusicTrackArtist {
  name: string;
  providerArtistId?: string | null;
}

export interface MusicTrackAlbum {
  title: string | null;
  artworkUrl: string | null;
  providerAlbumId?: string | null;
}

export interface MusicCatalogTrack {
  provider: MusicProviderId;
  providerTrackId: string;
  title: string;
  artists: MusicTrackArtist[];
  album: MusicTrackAlbum | null;
  previewUrl?: string | null;
  externalUrl?: string | null;
  isPlayable?: boolean;
}

export interface MusicProviderCapabilities {
  search: boolean;
  previews: boolean;
  userLibrary: boolean;
  userPlaylists: boolean;
}