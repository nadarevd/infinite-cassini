import { createVNode, render } from 'vue';
import mapboxgl from 'mapbox-gl';
import BaseSeedPopup from '@/components/BaseSeedPopup.vue';

/**
 * useMapPopup
 * -----------
 * Stateless composable for creating Mapbox popups
 * backed by Vue components.
 *
 * Returns a { element, popup } object that can be
 * passed directly to mapStore.addSeedMarker().
 */

interface SeedPopupData {
    track_name: string;
    artist_name: string;
    album_art_url?: string;
    message?: string;
    id?: string;
}

/**
 * Creates a Mapbox popup with a Vue-rendered BaseSeedPopup.
 * @param seedData - Seed information to display.
 * @param appContext - Vue app context (for Ionic components to work inside the popup).
 */
export function createSeedPopup(
    seedData: SeedPopupData,
    appContext?: any,
): { element: HTMLElement; popup: mapboxgl.Popup } {
    const container = document.createElement('div');
    const mountEl = document.createElement('div');
    container.appendChild(mountEl);

    const vnode = createVNode(BaseSeedPopup, {
        trackName: seedData.track_name,
        artistName: seedData.artist_name,
        albumArtUrl: seedData.album_art_url,
        message: seedData.message,
        seedId: seedData.id,
        onCollect: (seedId: string | undefined) => {
            console.log('Collecting seed:', seedId);
            // TODO: Hook into seedStore.collectSeed()
        },
    });

    // Attach Vue app context so Ionic components resolve properly
    if (appContext) {
        vnode.appContext = appContext;
    }

    const renderPopup = () => render(vnode, mountEl);
    const cleanup = () => render(null, mountEl);

    const popup = new mapboxgl.Popup({ offset: 25 })
        .setDOMContent(container);

    popup.on('open', renderPopup);
    popup.on('close', cleanup);

    // Initial render
    renderPopup();

    return { element: container, popup };
}
