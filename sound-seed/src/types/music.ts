export type MusicProviderId = 'youtube' | 'soundcloud' | 'apple-music' | 'massive-music';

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

export interface MusicArtistRelease {
  title: string;
  year?: string | null;
  type?: string | null;
  artworkUrl?: string | null;
  browseId?: string | null;
}

export interface MusicArtistProfile {
  name: string;
  description?: string | null;
  subscribers?: string | null;
  imageUrl?: string | null;
  bannerUrl?: string | null;
  albums: MusicArtistRelease[];
  singles: MusicArtistRelease[];
  featuredOn: MusicArtistRelease[];
}