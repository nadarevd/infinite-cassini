import { defineStore } from 'pinia';
import { ref } from 'vue';
import mapboxgl from 'mapbox-gl';
import { supabase } from '@/supabase';
import { useMapStore } from './map';
import { useLocation } from '@/composables/useLocation';


const WALKING_DISTANCE = 200; // 15 meters for seed discovery radius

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
    message?: string;
    location: string; // Ensure location is explicitly typed as a string
    created_at: string;
    is_collected?: boolean;
    is_placed?: boolean;
    collected_at?: string;
}

export const useSeedStore = defineStore('seeds', () => {
    // ── State ──────────────────────────────────────────
    const nearbySeeds = ref<Seed[]>([]);
    const isLoading = ref(false);
    const radiusMeters = WALKING_DISTANCE; // Strict discovery radius
    const lastFetchLocation = ref<{ latitude: number; longitude: number } | null>(null);

    const { getCurrentPosition } = useLocation();

    // ── Actions ────────────────────────────────────────

    /**
     * Drop a new seed at the user's current location.
     * Inserts into DB and updates the map store.
     */
    const dropSeed = async (track: any) => {
        const location = await getCurrentPosition();
        if (!location) return;

        const locationWKT = `POINT(${location.longitude} ${location.latitude})`;

        const { data, error } = await supabase
            .from('seeds')
            .insert({
                user_id: (await supabase.auth.getUser()).data.user?.id,
                spotify_track_id: track.id,
                track_name: track.name,
                artist_name: track.artists[0].name,
                album_art_url: track.album.images[0]?.url,
                location: locationWKT,
                message: 'Check this out!',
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
            location: locationWKT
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
        const location = await getCurrentPosition();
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

    /**
     * Generate mock seed data within a 400km radius.
     * Updates the map store's 'seeds' GeoJSON source.
     */
    const mockSeedData = async () => {
        const mapStore = useMapStore();

        // 1. Try to get real location if store doesn't have it yet
        if (!mapStore.userLocation) {
            const pos = await getCurrentPosition();
            if (pos) {
                mapStore.userLocation = pos;
            }
        }

        // 2. Use real location or fallback to Downtown Toronto
        const center = mapStore.userLocation || { latitude: 43.6426, longitude: -79.3871 };

        const count = 100;
        const radiusDegree = 100 / 111.32; // ~100km radius for testing

        const mockSeeds: Seed[] = [];

        for (let i = 0; i < count; i++) {
            const latOffset = (Math.random() - 0.5) * radiusDegree;
            const lngOffset = (Math.random() - 0.5) * (radiusDegree / Math.cos(center.latitude * (Math.PI / 180)));

            const mockSeed: Seed = {
                id: `mock-${i}-${Date.now()}`,
                user_id: 'mock-user',
                spotify_track_id: `spotify-track-${i}`,
                track_name: `Mock Track ${i}`,
                artist_name: `Mock Artist ${i}`,
                album_art_url: `https://picsum.photos/seed/${i}/200`,
                location: `POINT(${center.longitude + lngOffset} ${center.latitude + latOffset})`,
                message: i % 3 === 0 ? 'This is a mock message!' : undefined,
                created_at: new Date().toISOString(),
            };

            mockSeeds.push(mockSeed);
        }

        nearbySeeds.value = [...nearbySeeds.value, ...mockSeeds];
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
                            track_name: seed.track_name,
                            artist_name: seed.artist_name,
                            album_art_url: seed.album_art_url,
                            message: seed.message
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

        // 2. Fetch seeds collected by the user (TODO: collections table not yet created)
        // Uncomment when collections table is ready:
        // const { data: collected, error: collectedError } = await supabase
        //     .from('collections')
        //     .select('*, seeds(*)')
        //     .eq('user_id', user.id);
        // if (collectedError) console.error('Error fetching collected seeds:', collectedError);

        const collected: any[] = []; // Placeholder until collections table is created

        isLoading.value = false;

        // Flatten collected seeds if table exists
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
     * Collect a seed (add to user inventory).
     * TODO: Enable when collections table is created
     */
    const collectSeed = async (seed: Seed) => {
        const user = (await supabase.auth.getUser()).data.user;
        if (!user) return;

        // TODO: Uncomment when collections table is ready
        // const { error } = await supabase
        //     .from('collections')
        //     .insert({
        //         user_id: user.id,
        //         seed_id: seed.id
        //     });

        // if (error) {
        //     console.error('Error collecting seed:', error);
        //     return false;
        // }

        console.log('Collections table not yet created - seed collection disabled');
        return false;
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
        mockSeedData,
        collectSeed,
        fetchGardenSeeds,
    };
});

// ── Helpers (private to this module) ──────────────────

function createSeedMarkerElement(seedData: Seed): HTMLElement {
    const el = document.createElement('div');
    el.className = 'seed-marker';
    el.style.backgroundImage = `url(${seedData.album_art_url})`;
    el.style.width = '40px';
    el.style.height = '40px';
    el.style.backgroundSize = 'cover';
    el.style.borderRadius = '4px';
    el.style.border = '2px solid #fff';
    el.style.padding = '2px';
    el.style.cursor = 'pointer';
    return el;
}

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
