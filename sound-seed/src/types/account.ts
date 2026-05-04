export interface TasteProfile {
  favorite_genres: string[];
  favorite_artists: string[];
  discovery_modes: string[];
  energy_level: string | null;
  favorite_decade: string | null;
  notes: string | null;
  updated_at?: string | null;
}

export interface AccountProfile {
  user_id: string;
  display_name: string;
  first_name: string | null;
  last_name: string | null;
  birthdate: string | null;
  avatar_url: string | null;
  spotify_connected: boolean;
  onboarding_completed: boolean;
  setup_completed_at: string | null;
  created_at?: string;
  updated_at?: string;
  taste_profile: TasteProfile | null;
}

export interface AccountProfileInput {
  display_name: string;
  first_name: string;
  last_name: string;
  birthdate: string | null;
  avatar_url?: string | null;
}

export interface AccountDetailsInput {
  first_name: string;
  last_name: string;
  birthdate: string | null;
}

export interface FavoriteAlbumEntry {
  album_name: string;
  artist_name: string;
  album_art_url: string | null;
}

export interface ProfileSocialStats {
  follower_count: number;
  following_count: number;
  is_following: boolean;
}

export interface PublicProfile {
  user_id: string;
  handle: string;
  display_name: string;
  avatar_url: string | null;
  banner_url: string | null;
  status_text: string | null;
  bio: string | null;
  favorite_albums: FavoriteAlbumEntry[];
  provider_connections: string[];
  show_provider_connections: boolean;
  joined_at: string | null;
  created_at?: string;
  updated_at?: string;
}

export interface PublicProfileInput {
  handle: string;
  display_name: string;
  avatar_url?: string | null;
  banner_url?: string | null;
  status_text?: string | null;
  bio?: string | null;
  favorite_albums?: FavoriteAlbumEntry[];
  show_provider_connections?: boolean;
}

export interface TasteProfileInput {
  favorite_genres: string[];
  favorite_artists: string[];
  discovery_modes: string[];
  energy_level: string | null;
  favorite_decade: string | null;
  notes: string | null;
}