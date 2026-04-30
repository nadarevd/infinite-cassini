import { defineStore } from 'pinia';
import { ref } from 'vue';
import mapboxgl from 'mapbox-gl';
import { supabase } from '@/supabase';
import { useAuthStore } from './auth';
import { useMapStore } from './map';
import { useLocation } from '@/composables/useLocation';


const WALKING_DISTANCE = 200;
const AUTO_COLLECT_RADIUS = 25; // meters — must be right on top of the seed

/**
 * Seeds Store
 * -----------
 * Handles all seed CRUD operations and maintains a
 * reactive cache of loaded seeds for the current session.
 */

export interface Seed {
    id: string;
    user_id: string;
    spotify_track_id: string;
    track_name: string;
    artist_name: string;
    album_art_url: string;
    album_name?: string;
    author_display_name?: string;
    author_avatar_url?: string | null;
    message?: string;
    location: string;
    created_at: string;
    expires_at?: string;
    pick_ups?: number;
    is_collected?: boolean;
    is_placed?: boolean;
    collected_at?: string;
}

export const useSeedStore = defineStore('seeds', () => {
    // ── State ──────────────────────────────────────────
    const nearbySeeds = ref<Seed[]>([]);
    const isLoading = ref(false);
    const radiusMeters = WALKING_DISTANCE;
    const lastFetchLocation = ref<{ latitude: number; longitude: number } | null>(null);
    const autoCollectEnabled = ref(true); // flip to false to gate behind premium
    const collectedSeedIds = new Set<string>(); // local cache to avoid repeated DB calls

    const { getCurrentPosition } = useLocation();
    const authStore = useAuthStore();

    // ── Actions ────────────────────────────────────────

    /**
     * Drop a new seed at the user's current location.
     * Inserts into DB and updates the map store.
     */
    const dropSeed = async (track: any, message?: string) => {
        const location = await getCurrentPosition();
        if (!location) return;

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
                spotify_track_id: track.id,
                track_name: track.name,
                artist_name: track.artists[0].name,
                album_art_url: track.album.images[0]?.url,
                album_name: track.album?.name,
                location: locationWKT,
                message: message || 'Check this out!',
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

        nearbySeeds.value.push(seedWithWKT);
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
        const { coords, getCurrentPosition } = useLocation();

        // Use the existing tracked location from mapStore or composable if available,
        // otherwise wait for a fresh position
        const mapStore = useMapStore();
        let location = mapStore.userLocation || coords.value;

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
            if (dist < WALKING_DISTANCE) return;
        }

        isLoading.value = true;

        const { data, error } = await supabase.rpc('nearby_seeds', {
            lat: location.latitude,
            long: location.longitude,
            radius_meters: WALKING_DISTANCE, // Fetch more data for browsing/clustering
        });

        isLoading.value = false;

        if (error) {
            console.error('Error fetching seeds:', error);
            return;
        }

        nearbySeeds.value = data || [];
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
                    // Allow mock data to bypass the 150m discovery filter for developer testing
                    if (seed.id.startsWith('mock-')) return true;

                    const parsedLocation = parseLocation(seed.location);

                    const dist = getDistance(
                        mapStore.userLocation!.latitude, mapStore.userLocation!.longitude,
                        parsedLocation.coordinates[1], parsedLocation.coordinates[0]
                    );
                    return dist <= radiusMeters;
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
                            spotify_track_id: seed.spotify_track_id,
                            track_name: seed.track_name,
                            artist_name: seed.artist_name,
                            album_art_url: seed.album_art_url,
                            album_name: seed.album_name,
                            author_display_name: seed.author_display_name,
                            author_avatar_url: seed.author_avatar_url,
                            message: seed.message,
                            pick_ups: seed.pick_ups || 0,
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
     * Returns 'collected' on success, 'already' if duplicate, or 'error' on failure.
     */
    const collectSeed = async (seedId: string): Promise<'collected' | 'already' | 'error'> => {
        const user = (await supabase.auth.getUser()).data.user;
        if (!user) return 'error';

        const { error } = await supabase
            .from('collections')
            .insert({ user_id: user.id, seed_id: seedId });

        if (error) {
            // 23505 = unique_violation (already collected)
            if (error.code === '23505') return 'already';
            console.error('Error collecting seed:', error);
            return 'error';
        }

        return 'collected';
    };

    /**
     * Check nearby seeds and auto-collect any within 25m.
     * Called on every userLocation update from Tab1.
     * Skips seeds already collected this session (tracked in collectedSeedIds).
     */
    const autoCollectNearbySeeds = async () => {
        if (!autoCollectEnabled.value) return;

        const mapStore = useMapStore();
        if (!mapStore.userLocation || nearbySeeds.value.length === 0) return;

        const { latitude, longitude } = mapStore.userLocation;

        for (const seed of nearbySeeds.value) {
            if (collectedSeedIds.has(seed.id)) continue;

            const parsed = parseLocation(seed.location);
            const dist = getDistance(latitude, longitude, parsed.coordinates[1], parsed.coordinates[0]);

            if (dist > AUTO_COLLECT_RADIUS) continue;

            // Mark immediately so we don't try again on the next tick
            collectedSeedIds.add(seed.id);

            const result = await collectSeed(seed.id);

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
