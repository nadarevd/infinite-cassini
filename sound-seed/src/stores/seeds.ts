import { defineStore } from 'pinia';
import { ref } from 'vue';
import mapboxgl from 'mapbox-gl';
import { supabase } from '@/supabase';
import { useAuthStore } from './auth';
import { useMapStore } from './map';
import { useLocation } from '@/composables/useLocation';
import type { MusicCatalogTrack } from '@/types/music';


export const NEARBY_DISCOVERY_RADIUS_METERS = 1000;
export const SEED_PICKUP_RADIUS_METERS = 40;
const LOCATION_REFRESH_DISTANCE_METERS = 15;

/**
 * Seeds Store
 * -----------
 * Handles all seed CRUD operations and maintains a
 * reactive cache of loaded seeds for the current session.
 */

export interface Seed {
    id: string;
    user_id: string;
    provider_id?: string;
    provider_track_id?: string;
    track_name: string;
    artist_name: string;
    album_art_url: string;
    album_name?: string;
    preview_url?: string | null;
    author_display_name?: string;
    author_avatar_url?: string | null;
    message?: string;
    location: string;
    created_at: string;
    expires_at?: string;
    pick_ups?: number;
    likes_count?: number;
    is_liked_by_user?: boolean;
    is_collected?: boolean;
    is_placed?: boolean;
    collected_at?: string;
    distance_meters?: number;
    is_collectible?: boolean;
    is_hidden?: boolean;
}

export const useSeedStore = defineStore('seeds', () => {
    // ── State ──────────────────────────────────────────
    const nearbySeeds = ref<Seed[]>([]);
    const isLoading = ref(false);
    const radiusMeters = NEARBY_DISCOVERY_RADIUS_METERS;
    const lastFetchLocation = ref<{ latitude: number; longitude: number } | null>(null);
    const autoCollectEnabled = ref(true); // flip to false to gate behind premium
    const collectedSeedIds = new Set<string>(); // local cache to avoid repeated DB calls

    const { coords, getCurrentPosition } = useLocation();
    const authStore = useAuthStore();

    const getCachedLocation = () => {
        const mapStore = useMapStore();
        return mapStore.userLocation || coords.value || lastFetchLocation.value;
    };

    const getFastLocation = async (timeoutMs = 1800) => {
        const cached = getCachedLocation();
        if (cached) return cached;

        try {
            const timeoutPromise = new Promise<null>((resolve) => {
                window.setTimeout(() => resolve(null), timeoutMs);
            });

            const freshLocation = await Promise.race([
                getCurrentPosition(),
                timeoutPromise,
            ]);

            return freshLocation || getCachedLocation();
        } catch {
            return getCachedLocation();
        }
    };

    const fetchNearbySeedsFallback = async (location: { latitude: number; longitude: number }) => {
        const nowIso = new Date().toISOString();
        const { data, error } = await supabase
            .from('seeds')
            .select('id, user_id, provider_id, provider_track_id, track_name, artist_name, album_art_url, album_name, preview_url, message, location, created_at, expires_at, public_profiles!seeds_user_id_fkey(display_name, avatar_url)')
            .or(`expires_at.is.null,expires_at.gt.${nowIso}`)
            .order('created_at', { ascending: false })
            .limit(300);

        if (error) {
            console.error('Fallback seed fetch failed:', error);
            return null;
        }

        const seeds = (data || []).map((row: any) => ({
            ...row,
            author_display_name: row.public_profiles?.display_name ?? undefined,
            author_avatar_url: row.public_profiles?.avatar_url ?? null,
            public_profiles: undefined,
        }));

        return hydrateNearbySeeds(seeds as Seed[], location);
    };

    const hydrateSeedProximity = (seed: Seed, location: { latitude: number; longitude: number } | null) => {
        if (!location || seed.id.startsWith('mock-')) {
            return {
                ...seed,
                distance_meters: seed.id.startsWith('mock-') ? 0 : seed.distance_meters,
                is_collectible: seed.id.startsWith('mock-') ? true : seed.is_collectible,
                is_hidden: seed.id.startsWith('mock-') ? false : seed.is_hidden,
            };
        }

        const parsedLocation = parseLocation(seed.location);
        const distanceMeters = Math.round(getDistance(
            location.latitude,
            location.longitude,
            parsedLocation.coordinates[1],
            parsedLocation.coordinates[0]
        ));

        return {
            ...seed,
            distance_meters: distanceMeters,
            is_collectible: distanceMeters <= SEED_PICKUP_RADIUS_METERS,
            is_hidden: distanceMeters > SEED_PICKUP_RADIUS_METERS,
        };
    };

    const hydrateNearbySeeds = (seeds: Seed[], location: { latitude: number; longitude: number } | null) => seeds
        .map(seed => hydrateSeedProximity(seed, location))
        .filter(seed => seed.id.startsWith('mock-') || (seed.distance_meters ?? Infinity) <= NEARBY_DISCOVERY_RADIUS_METERS);

    const getSeedLocation = async (seedId: string) => {
        const localSeed = nearbySeeds.value.find(seed => seed.id === seedId);
        if (localSeed?.location) return localSeed.location;

        const { data, error } = await supabase
            .from('seeds')
            .select('location')
            .eq('id', seedId)
            .maybeSingle();

        if (error || !data?.location) {
            if (error) {
                console.error('Error resolving seed location:', error);
            }
            return null;
        }

        return data.location as string;
    };

    const isSeedOwnedByUser = async (seedId: string, userId: string, seedUserId?: string | null) => {
        if (seedUserId) return seedUserId === userId;

        const localSeed = nearbySeeds.value.find(seed => seed.id === seedId);
        if (localSeed?.user_id) return localSeed.user_id === userId;

        const { data, error } = await supabase
            .from('seeds')
            .select('user_id')
            .eq('id', seedId)
            .maybeSingle();

        if (error) {
            console.error('Error resolving seed owner:', error);
            return false;
        }

        return data?.user_id === userId;
    };

    // ── Actions ────────────────────────────────────────

    /**
     * Drop a new seed at the user's current location.
     * Inserts into DB and updates the map store.
     */
    const dropSeed = async (track: MusicCatalogTrack, message?: string, expiryDays?: number) => {
        const location = await getFastLocation();
        if (!location) return null;

        // ── Premium: enforce active seed limit ─────────────────────────────────
        const { usePremiumStore, FREE_EXPIRY_DAYS, PREMIUM_EXPIRY_OPTIONS } = await import('@/stores/premium');
        const premiumStore = usePremiumStore();
        const { allowed, current, limit } = await premiumStore.checkSeedLimit();
        if (!allowed) {
            throw new Error(`You have ${current} of ${limit} active seeds. Upgrade to Meadow Plus to plant more.`);
        }

        // ── Resolve expiry ─────────────────────────────────────────────────────
        const resolvedExpiry: number = (() => {
            if (!expiryDays) return FREE_EXPIRY_DAYS;
            if (premiumStore.isPremium && (PREMIUM_EXPIRY_OPTIONS as readonly number[]).includes(expiryDays)) {
                return expiryDays;
            }
            return FREE_EXPIRY_DAYS;
        })();
        const expiresAt = new Date(Date.now() + resolvedExpiry * 86_400_000).toISOString();

        // Add a random offset of up to ~5 meters to prevent exact stacking
        // 1 degree lat/lng is ~111km, so 5 meters is roughly 0.000045 degrees
        const randomOffsetLng = (Math.random() - 0.5) * 0.00009;
        const randomOffsetLat = (Math.random() - 0.5) * 0.00009;

        const offsetLng = location.longitude + randomOffsetLng;
        const offsetLat = location.latitude + randomOffsetLat;

        const locationWKT = `POINT(${offsetLng} ${offsetLat})`;

        const { data, error } = await supabase
            .from('seeds')
            .insert({
                user_id: (await supabase.auth.getUser()).data.user?.id,
                provider_id: track.provider,
                provider_track_id: track.providerTrackId,
                track_name: track.title,
                artist_name: track.artists[0].name,
                album_art_url: track.album?.artworkUrl || null,
                album_name: track.album?.title || null,
                preview_url: track.previewUrl ?? null,
                location: locationWKT,
                message: message || 'Check this out!',
                expires_at: expiresAt,
            })
            .select()
            .single();

        if (error) {
            console.error('Error dropping seed:', error);
            return null;
        }

        // Transform the returned data to use WKT format instead of WKB hex
        const seedWithWKT = {
            ...data,
            location: locationWKT,
            author_display_name: authStore.displayName,
            author_avatar_url: authStore.avatarUrl,
        };

        nearbySeeds.value.push(hydrateSeedProximity(seedWithWKT, location));
        syncMapWithSeeds();

        return seedWithWKT;
    };

    /**
     * Calculate distance between two points in meters (Haversine).
     */
    const getDistance = (lat1: number, lon1: number, lat2: number, lon2: number) => {
        const R = 6371e3; // metres
        const φ1 = lat1 * Math.PI / 180;
        const φ2 = lat2 * Math.PI / 180;
        const Δφ = (lat2 - lat1) * Math.PI / 180;
        const Δλ = (lon2 - lon1) * Math.PI / 180;

        const a = Math.sin(Δφ / 2) * Math.sin(Δφ / 2) +
            Math.cos(φ1) * Math.cos(φ2) *
            Math.sin(Δλ / 2) * Math.sin(Δλ / 2);
        const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));

        return R * c;
    };

    /**
     * Load seeds near the user's current location.
     * Optimization: Only fetches if the user has moved more than 15 meters.
     */
    const loadNearbySeeds = async (force = false) => {
        // Use the existing tracked location from mapStore or composable if available,
        // otherwise wait for a fresh position
        let location = getCachedLocation();

        if (!location) {
            location = await getCurrentPosition();
        }

        if (!location) return;

        // Skip if moved less than 15 meters and not forced
        if (!force && lastFetchLocation.value) {
            const dist = getDistance(
                location.latitude, location.longitude,
                lastFetchLocation.value.latitude, lastFetchLocation.value.longitude
            );
            if (dist < LOCATION_REFRESH_DISTANCE_METERS) {
                nearbySeeds.value = hydrateNearbySeeds(nearbySeeds.value, location);
                syncMapWithSeeds();
                return;
            }
        }

        isLoading.value = true;

        let data: any[] | null = null;
        let error: any = null;

        try {
            const primaryRpc = await supabase.rpc('nearby_seeds', {
                lat: location.latitude,
                long: location.longitude,
                radius_meters: NEARBY_DISCOVERY_RADIUS_METERS,
            });

            data = primaryRpc.data;
            error = primaryRpc.error;

            // If overloaded functions exist in DB, RPC becomes ambiguous.
            // In that case we skip retries with alternate param names and fall back to direct table fetch.

            if (error) {
                console.error('Error fetching seeds via RPC:', error);
                const fallbackSeeds = await fetchNearbySeedsFallback(location);
                if (!fallbackSeeds) return;

                nearbySeeds.value = fallbackSeeds;
                lastFetchLocation.value = location;
                syncMapWithSeeds();
                return;
            }

            nearbySeeds.value = hydrateNearbySeeds(data || [], location);
        } finally {
            isLoading.value = false;
        }

        lastFetchLocation.value = location;
        syncMapWithSeeds();
    };

    const syncMapWithSeeds = () => {
        const mapStore = useMapStore();
        if (!mapStore.userLocation) return;

        const geojson = {
            type: 'FeatureCollection',
            features: nearbySeeds.value
                .filter(seed => {
                    // Allow mock data to bypass discovery filtering for developer testing
                    if (seed.id.startsWith('mock-')) return true;

                    return (seed.distance_meters ?? Infinity) <= radiusMeters;
                })
                .map(seed => {
                    const parsedLocation = parseLocation(seed.location);
                    return {
                        type: 'Feature',
                        geometry: {
                            type: 'Point',
                            coordinates: parsedLocation.coordinates
                        },
                        properties: {
                            id: seed.id,
                            user_id: seed.user_id,
                            provider_id: seed.provider_id ?? null,
                            provider_track_id: seed.provider_track_id ?? null,
                            track_name: seed.track_name,
                            artist_name: seed.artist_name,
                            album_art_url: seed.album_art_url,
                            album_name: seed.album_name,
                            preview_url: seed.preview_url ?? null,
                            author_display_name: seed.author_display_name,
                            author_avatar_url: seed.author_avatar_url,
                            message: seed.message,
                            pick_ups: seed.pick_ups || 0,
                            distance_meters: seed.distance_meters ?? null,
                            is_collectible: seed.is_collectible ?? false,
                            is_hidden: seed.is_hidden ?? true,
                            created_at: seed.created_at,
                            expires_at: seed.expires_at,
                            location: seed.location
                        }
                    };
                })
        };

        mapStore.updateSeedsSource(geojson);
    };

    const gardenSeeds = ref<Seed[]>([]);

    /**
     * Fetch seeds for the "Garden" view.
     * Includes seeds placed by the user and seeds collected by the user.
     */
    const fetchGardenSeeds = async () => {
        const user = (await supabase.auth.getUser()).data.user;
        if (!user) return;

        isLoading.value = true;

        // 1. Fetch seeds placed by the user
        const { data: placed, error: placedError } = await supabase
            .from('seeds')
            .select('*')
            .eq('user_id', user.id);

        if (placedError) console.error('Error fetching placed seeds:', placedError);

        // 2. Fetch seeds collected by the user
        const { data: collected, error: collectedError } = await supabase
            .from('collections')
            .select('*, seeds(*)')
            .eq('user_id', user.id);

        if (collectedError) console.error('Error fetching collected seeds:', collectedError);

        isLoading.value = false;

        const flattenedCollected = (collected || []).map((c: any) => ({
            ...c.seeds,
            collected_at: c.created_at,
            is_collected: true
        }));

        const markedPlaced = (placed || []).map((p: any) => ({
            ...p,
            is_placed: true
        }));

        gardenSeeds.value = [...markedPlaced, ...flattenedCollected];
    };

    /**
     * Collect a seed (add to user's collection).
     * Returns 'collected' on success, 'already' if duplicate, 'own_seed' if authored by the current user,
     * 'out_of_range' if too far, or 'error' on failure.
     */
    const collectSeed = async (seedId: string, seedUserId?: string | null): Promise<'collected' | 'already' | 'own_seed' | 'out_of_range' | 'error'> => {
        const user = (await supabase.auth.getUser()).data.user;
        if (!user) return 'error';

        if (await isSeedOwnedByUser(seedId, user.id, seedUserId)) {
            return 'own_seed';
        }

        const mapStore = useMapStore();
        const location = mapStore.userLocation || await getCurrentPosition();
        if (!location) return 'error';

        const seedLocation = await getSeedLocation(seedId);
        if (!seedLocation) return 'error';

        const parsedLocation = parseLocation(seedLocation);
        const distanceMeters = getDistance(
            location.latitude,
            location.longitude,
            parsedLocation.coordinates[1],
            parsedLocation.coordinates[0]
        );

        if (distanceMeters > SEED_PICKUP_RADIUS_METERS) {
            nearbySeeds.value = hydrateNearbySeeds(nearbySeeds.value, location);
            syncMapWithSeeds();
            return 'out_of_range';
        }

        const { error } = await supabase
            .from('collections')
            .insert({ user_id: user.id, seed_id: seedId });

        if (error) {
            // 23505 = unique_violation (already collected)
            if (error.code === '23505') {
                collectedSeedIds.add(seedId);
                return 'already';
            }
            console.error('Error collecting seed:', error);
            return 'error';
        }

        collectedSeedIds.add(seedId);
        return 'collected';
    };

    /**
     * Like or unlike a seed.
     * Returns 'liked', 'unliked', or 'error'.
     */
    const likeSeed = async (seedId: string): Promise<'liked' | 'unliked' | 'error'> => {
        const user = (await supabase.auth.getUser()).data.user;
        if (!user) return 'error';

        // First check if user already liked this seed
        const { data: existingLike, error: checkError } = await supabase
            .from('seed_likes')
            .select('id')
            .eq('user_id', user.id)
            .eq('seed_id', seedId)
            .maybeSingle();

        if (checkError) {
            console.error('Error checking like status:', checkError);
            return 'error';
        }

        // If already liked, unlike it
        if (existingLike) {
            const { error: deleteError } = await supabase
                .from('seed_likes')
                .delete()
                .eq('user_id', user.id)
                .eq('seed_id', seedId);

            if (deleteError) {
                console.error('Error unliking seed:', deleteError);
                return 'error';
            }

            // Update local seed data
            const seedIndex = nearbySeeds.value.findIndex(s => s.id === seedId);
            if (seedIndex !== -1) {
                const seed = nearbySeeds.value[seedIndex];
                nearbySeeds.value[seedIndex] = {
                    ...seed,
                    likes_count: Math.max(0, (seed.likes_count ?? 0) - 1),
                    is_liked_by_user: false,
                };
            }

            return 'unliked';
        }

        // Otherwise, like it
        const { error: insertError } = await supabase
            .from('seed_likes')
            .insert({ user_id: user.id, seed_id: seedId });

        if (insertError) {
            console.error('Error liking seed:', insertError);
            return 'error';
        }

        // Update local seed data
        const seedIndex = nearbySeeds.value.findIndex(s => s.id === seedId);
        if (seedIndex !== -1) {
            const seed = nearbySeeds.value[seedIndex];
            nearbySeeds.value[seedIndex] = {
                ...seed,
                likes_count: (seed.likes_count ?? 0) + 1,
                is_liked_by_user: true,
            };
        }

        return 'liked';
    };

    /**
     * Fetch likes information for a specific seed (count and whether current user liked it).
     * Called when displaying seed details to populate likes_count and is_liked_by_user.
     */
    const fetchSeedLikesInfo = async (seedId: string): Promise<{ likesCount: number; isLikedByUser: boolean }> => {
        const user = (await supabase.auth.getUser()).data.user;

        // Get total likes count
        const { count, error: countError } = await supabase
            .from('seed_likes')
            .select('*', { count: 'exact', head: true })
            .eq('seed_id', seedId);

        if (countError) {
            console.error('Error fetching likes count:', countError);
            return { likesCount: 0, isLikedByUser: false };
        }

        // Check if current user liked this seed
        let isLikedByUser = false;
        if (user) {
            const { data, error: checkError } = await supabase
                .from('seed_likes')
                .select('id')
                .eq('user_id', user.id)
                .eq('seed_id', seedId)
                .maybeSingle();

            if (!checkError && data) {
                isLikedByUser = true;
            }
        }

        return {
            likesCount: count ?? 0,
            isLikedByUser,
        };
    };

    /**
    * Check nearby seeds and auto-collect any within pickup range.
     * Called on every userLocation update from Tab1.
     * Skips seeds already collected this session (tracked in collectedSeedIds).
     */
    const autoCollectNearbySeeds = async () => {
        if (!autoCollectEnabled.value) return;

        const mapStore = useMapStore();
        if (!mapStore.userLocation || nearbySeeds.value.length === 0) return;

        const { latitude, longitude } = mapStore.userLocation;
        const user = (await supabase.auth.getUser()).data.user;
        if (!user) return;

        for (const seed of nearbySeeds.value) {
            if (collectedSeedIds.has(seed.id)) continue;
            if (seed.user_id === user.id) continue;

            const parsed = parseLocation(seed.location);
            const dist = seed.distance_meters ?? getDistance(latitude, longitude, parsed.coordinates[1], parsed.coordinates[0]);

            if (dist > SEED_PICKUP_RADIUS_METERS) continue;

            // Mark immediately so we don't try again on the next tick
            collectedSeedIds.add(seed.id);

            const result = await collectSeed(seed.id, seed.user_id);

            if (result === 'collected') {
                const { toastController } = await import('@ionic/vue');
                const toast = await toastController.create({
                    message: `🌱 Picked up "${seed.track_name}" by ${seed.artist_name}`,
                    duration: 2500,
                    position: 'top',
                    color: 'success',
                });
                toast.present();
            }
            // 'already' and 'error' are silently ignored for auto-collect
        }
    };

    return {
        // State
        nearbySeeds,
        gardenSeeds,
        isLoading,
        radiusMeters,
        // Actions
        dropSeed,
        loadNearbySeeds,
        collectSeed,
        likeSeed,
        fetchSeedLikesInfo,
        fetchGardenSeeds,
        autoCollectNearbySeeds,
        autoCollectEnabled,
    };
});

// ── Helpers (private to this module) ──────────────────

const parseLocation = (location: string | { type: string; coordinates: [number, number] }) => {
    if (typeof location === 'object' && location.type === 'Point' && Array.isArray(location.coordinates)) {
        return location; // Already parsed, return as is
    }

    if (typeof location !== 'string') {
        console.error('Invalid location value:', location);
        throw new Error('Location must be a string or a valid object');
    }

    const match = location.match(/POINT\(([-\d.]+) ([-\d.]+)\)/);
    if (!match) throw new Error('Invalid location format');

    return {
        type: 'Point',
        coordinates: [parseFloat(match[1]), parseFloat(match[2])],
    };
};
