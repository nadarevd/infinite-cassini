
import { Geolocation } from '@capacitor/geolocation';
import { ref } from 'vue';

export function useLocation() {
    const coords = ref<{ latitude: number; longitude: number } | null>(null);
    const error = ref<string | null>(null);

    const getCurrentPosition = async () => {
        try {
            const position = await Geolocation.getCurrentPosition();
            coords.value = {
                latitude: position.coords.latitude,
                longitude: position.coords.longitude,
            };
            return coords.value;
        } catch (e: any) {
            error.value = e.message;
            return null;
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
