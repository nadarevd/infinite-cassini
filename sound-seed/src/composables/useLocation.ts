import { Geolocation } from '@capacitor/geolocation';
import { ref } from 'vue';

// Default location: AURA Condos, Yonge & Gerrard, Toronto
const DEFAULT_LOCATION = (() => {
    const baseLatitude = 43.6577;
    const baseLongitude = -79.3806;

    // Random offset within ~250 meters (0.00225 degrees latitude/longitude)
    const randomOffset = () => (Math.random() - 0.5) * 0.0045;

    return {
        latitude: baseLatitude,
        longitude: baseLongitude
    };
})();

export function useLocation() {
    const coords = ref<{ latitude: number; longitude: number } | null>(null);
    const error = ref<string | null>(null);

    const getCurrentPosition = async () => {
        try {
            console.log('Attempting to get current position...');
            let position = await Geolocation.getCurrentPosition();
            // if fails, use toronto eaton centre as default location
        
            console.log('Geolocation success:', position);
            coords.value = {
                latitude: position.coords.latitude,
                longitude: position.coords.longitude,
            };

            return coords.value;
        } catch (e: any) {
            console.error('Geolocation error:', e);
            error.value = e.message;
            // Fallback to default location when geolocation fails
            coords.value = DEFAULT_LOCATION;
            return coords.value;
        }
    };

    const watchPosition = (callback: (position: { latitude: number; longitude: number }) => void) => {
        return Geolocation.watchPosition({}, (position, err) => {
            if (err) {
                error.value = err.message;
                return;
            }
            if (position) {
                coords.value = {
                    latitude: position.coords.latitude,
                    longitude: position.coords.longitude,
                };
                callback(coords.value);
            }
        });
    };

    return {
        coords,
        error,
        getCurrentPosition,
        watchPosition
    };
}
