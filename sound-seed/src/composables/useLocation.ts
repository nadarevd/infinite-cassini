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
            // console.log('Attempting to get current position...');

            // Explicitly check/request permissions to avoid silent failures
            const perms = await Geolocation.checkPermissions();
            if (perms.location !== 'granted') {
                const request = await Geolocation.requestPermissions();
                if (request.location !== 'granted') {
                    throw new Error('Location permission denied');
                }
            }

            let position: any;
            try {
                position = await Geolocation.getCurrentPosition({
                    enableHighAccuracy: true,
                    timeout: 8000
                });
            } catch (highAccuracyError: any) {
                // console.warn('High accuracy geolocation failed/timed out, falling back to low accuracy...', highAccuracyError);
                // Fallback to low accuracy (network/wifi based) which is much faster and less prone to timeouts
                position = await Geolocation.getCurrentPosition({
                    enableHighAccuracy: false,
                    timeout: 8000
                });
            }

            // console.log('Geolocation success:', position);
            coords.value = {
                latitude: position.coords.latitude,
                longitude: position.coords.longitude,
            };

            return coords.value;
        } catch (e: any) {
            console.error('Capacitor Geolocation failed, trying native browser API...', e);

            try {
                // Final fallback: pure browser API (works better for local dev/web)
                const browserPos = await new Promise<GeolocationPosition>((resolve, reject) => {
                    navigator.geolocation.getCurrentPosition(resolve, reject, {
                        enableHighAccuracy: false,
                        timeout: 10000,
                        maximumAge: 0
                    });
                });

                // console.log('Native geolocation success:', browserPos);
                coords.value = {
                    latitude: browserPos.coords.latitude,
                    longitude: browserPos.coords.longitude,
                };
                return coords.value;

            } catch (nativeError: any) {
                console.error('Native Geolocation totally failed:', nativeError);
                error.value = nativeError.message;
                // Fallback to default location ONLY when ALL methods fail
                coords.value = DEFAULT_LOCATION;
                return coords.value;
            }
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
