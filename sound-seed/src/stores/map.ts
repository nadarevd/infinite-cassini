import { defineStore } from 'pinia';
import { ref, shallowRef, render, h } from 'vue';
import mapboxgl from 'mapbox-gl';
import 'mapbox-gl/dist/mapbox-gl.css';
import { useLocation } from '@/composables/useLocation';
import MapSeedMarker from '@/components/MapSeedMarker.vue';
import { Geolocation } from '@capacitor/geolocation';

/**
 * Map Store
 * ---------
 * Manages the Mapbox GL instance, user location marker,
 * and all map-level interactions (pan, zoom, center).
 */
export const useMapStore = defineStore('map', () => {
	// ── State ──────────────────────────────────────────
	const instance = shallowRef<mapboxgl.Map | null>(null);
	const userLocation = ref<{ latitude: number; longitude: number } | null>(null);
	const isMapReady = ref(false);
	const isTrackingUser = ref(false);

	// Markers management
	const activeMarkers = shallowRef<Map<string, mapboxgl.Marker>>(new Map());
	const userMarker = shallowRef<mapboxgl.Marker | null>(null);
	let watchId: string | null = null;
	let currentAppContext: any = null;

	const { getCurrentPosition, watchPosition } = useLocation();
	// ── Callbacks ──────────────────────────────────────
	// This is used to handle clicks on the map.
	let onPointClickCallback: ((props: any, lngLat: [number, number]) => void) | null = null;
	let pendingGeoJSON: any = null;

	// ── Actions ────────────────────────────────────────

	/**
	 * Initialize the Mapbox map.
	 * @param containerId The ID of the container element
	 * @param appContext Optional Vue app context for global state sharing (e.g. Pinia, Router)
	 */
	const initMap = async (containerId = 'map', appContext?: any) => {
		currentAppContext = appContext;
		const location = await getCurrentPosition();
		userLocation.value = location;

		// no location? default to toronto city hall!
		const initialCenter: [number, number] = location
			? [location.longitude, location.latitude]
			: [-79.3832, 43.6532];

		// grab our mapbox token from env
		mapboxgl.accessToken = import.meta.env.VITE_MAPBOX_TOKEN;

		// create the map
		const mapInstance = new mapboxgl.Map({
			container: containerId,
			style: 'mapbox://styles/quadralift/cme4nh21m01md01qp9u63bp9e',
			center: initialCenter,
			zoom: 17,
		});

		// set the map instance. shallowRef prevents deep reactivity for complex Mapbox objects.
		// then, we set the map instance to the instance variable. This is because we need to access the map instance from other components.
		// This is tentative because i needed a workaround, this is not the best way to do it.
		instance.value = mapInstance;


		// This makes the nice pinging animation. So we define the HTML and whatever.
		const userLocEl = document.createElement('div');
		userLocEl.className = 'user-location-container';
		userLocEl.innerHTML = `
            <div class="user-location-dot"></div>
            <div class="user-location-ping"></div>
        `;

		// create the marker and add it to the map
		const marker = new mapboxgl.Marker({ element: userLocEl })
			.setLngLat(initialCenter)
			.addTo(mapInstance);

		userMarker.value = marker;

		// Start Continuous Tracking. We do this to fetch seeds when we move. 
		startTracking();

		// initMap() returns a promise that resolves when the map is loaded. This is because we need to wait for the map to load before we can add the seeds to it.
		return new Promise<void>((resolve) => {
			mapInstance.on('load', () => {
				// GeoJSON Source for Clustering
				// Now this is a bit of a complex topic, but what I'm doing is creating a GeoJSON source for the seeds.
				// This is because we need to add the seeds to the map, but we also need to cluster them.
				// So we create a GeoJSON source for the seeds, and then we add the seeds to it.
				mapInstance.addSource('seeds', {
					type: 'geojson',
					data: { type: 'FeatureCollection', features: [] },
					cluster: true,
					clusterMaxZoom: 14,
					clusterRadius: 50
				});

				// Clusters (Spotify Green)
				// Will have to re-visit this because im having trouble figuring out how to make it look good.
				mapInstance.addLayer({
					id: 'clusters',
					type: 'circle',
					source: 'seeds',
					slot: 'top',
					filter: ['has', 'point_count'],
					paint: {
						'circle-color': '#1DB954',
						'circle-emissive-strength': 1,
						'circle-radius': ['step', ['get', 'point_count'], 20, 10, 30, 50, 40],
					}
				});

				// Cluster Count (Black)
				// Will have to re-visit this because im having trouble figuring out how to make it look good.
				mapInstance.addLayer({
					id: 'cluster-count',
					type: 'symbol',
					source: 'seeds',
					filter: ['has', 'point_count'],
					layout: {
						'text-field': '{point_count}',
						'text-font': ['DIN Offc Pro Medium', 'Arial Unicode MS Bold'],
						'text-size': 12
					},
					paint: { 'text-color': '#000000' }
				});

				// Hidden layer for marker sync
				mapInstance.addLayer({
					id: 'unclustered-point',
					type: 'circle',
					source: 'seeds',
					filter: ['!', ['has', 'point_count']],
					paint: {
						'circle-radius': 1,
						'circle-opacity': 0
					}
				});

				// ── Apply Buffered Data ────
				// If we have any pending GeoJSON, apply it now.
				if (pendingGeoJSON) {
					const source = mapInstance.getSource('seeds') as mapboxgl.GeoJSONSource;
					if (source) source.setData(pendingGeoJSON);
					pendingGeoJSON = null;
				}

				// Sync Events
				// Im doing this to update the markers when the map moves.
				const updateMarkers = () => syncMarkers();
				mapInstance.on('move', updateMarkers);
				mapInstance.on('moveend', updateMarkers);

				// Stop tracking if user manually drags the map
				mapInstance.on('dragstart', (e) => {
					if (e.originalEvent) {
						isTrackingUser.value = false;
					}
				});
				mapInstance.on('data', (e: any) => {
					if (e.sourceId === 'seeds' && e.isSourceLoaded) updateMarkers();
				});

				// Interactions
				mapInstance.on('click', 'clusters', (e) => {
					const features = mapInstance.queryRenderedFeatures(e.point, { layers: ['clusters'] });
					const clusterId = features[0].properties?.cluster_id;
					const source = mapInstance.getSource('seeds') as mapboxgl.GeoJSONSource;
					source.getClusterExpansionZoom(clusterId, (err, zoom) => {
						if (err || zoom === null || zoom === undefined) return;
						mapInstance.easeTo({ center: (features[0].geometry as any).coordinates, zoom: zoom });
					});
				});

				const setCursor = (cursor: string) => { mapInstance.getCanvas().style.cursor = cursor; };
				mapInstance.on('mouseenter', 'clusters', () => setCursor('pointer'));
				mapInstance.on('mouseleave', 'clusters', () => setCursor(''));
				mapInstance.on('mouseenter', 'unclustered-point', () => setCursor('pointer'));
				mapInstance.on('mouseleave', 'unclustered-point', () => setCursor(''));

				isMapReady.value = true;
				resolve();
			});
		});
	};

	/**
	 * Start continuous location tracking.
	 */
	const startTracking = async () => {
		if (watchId) return;

		console.log('Starting tracking...');
		watchId = await watchPosition((position) => {
			console.log('Map tracking callback fired:', position.latitude, position.longitude, 'isTrackingUser:', isTrackingUser.value);

			// Update marker position on map smoothly
			if (userMarker.value) {
				userMarker.value.setLngLat([position.longitude, position.latitude]);
			}

			// Smoothly follow user if tracking is enabled
			if (isTrackingUser.value && instance.value) {
				// use easeTo so it's smooth and doesn't interrupt zooming as much
				instance.value.easeTo({ center: [position.longitude, position.latitude], duration: 1000 });
			}
		});
	};

	const stopTracking = async () => {
		if (watchId) {
			await Geolocation.clearWatch({ id: watchId });
			watchId = null;
		}
	};

	/**
	 * Sync Vue markers for individual seeds using lightweight render().
	 * This avoids creating a separate application instance for every marker.
	 */
	const syncMarkers = () => {
		if (!instance.value || !isMapReady.value) return;

		const inView = instance.value.queryRenderedFeatures({ layers: ['unclustered-point'] });
		const inViewIds = new Set(inView.map(f => f.properties?.id));

		// 1. Unmount and remove markers no longer in view
		activeMarkers.value.forEach((marker, id) => {
			if (!inViewIds.has(id)) {
				// Properly unmount Vue component from marker element
				render(null, marker.getElement());
				marker.remove();
				activeMarkers.value.delete(id);
			}
		});

		// 2. Add or Update markers
		inView.forEach(feature => {
			const id = feature.properties?.id;
			const lngLat = (feature.geometry as any).coordinates;

			if (!activeMarkers.value.has(id)) {
				const el = document.createElement('div');

				const vnode = h(MapSeedMarker, {
					seedId: id,
					properties: feature.properties,
					onClick: (seedId: string, props: any) => {
						if (onPointClickCallback) onPointClickCallback(props, lngLat);
					}
				});

				// Attach app context so markers can access global stores if needed
				if (currentAppContext) {
					(vnode as any).appContext = currentAppContext;
				}

				render(vnode, el);

				const marker = new mapboxgl.Marker({ element: el })
					.setLngLat(lngLat)
					.addTo(instance.value!);

				activeMarkers.value.set(id, marker);
			} else {
				activeMarkers.value.get(id)?.setLngLat(lngLat);
			}
		});
	};

	const setOnPointClick = (cb: (props: any, lngLat: [number, number]) => void) => {
		onPointClickCallback = cb;
	};

	const updateSeedsSource = (geojson: any) => {
		if (instance.value && isMapReady.value) {
			const source = instance.value.getSource('seeds') as mapboxgl.GeoJSONSource;
			if (source) {
				source.setData(geojson);
				return;
			}
		}
		// Buffer data if map isn't ready
		pendingGeoJSON = geojson;
	};

	const centerOnUser = async () => {
		console.log('Centering on user location...');
		// Use the background-tracked location first to avoid hitting the GPS hardware and timing out
		let location = userLocation.value || await getCurrentPosition();
		if (!location) {
			//default to eaton centre if no location found
			location = {
				latitude: 43.6577,
				longitude: -79.3806
			};
		}
		console.log('Current location:', location);
		if (location && instance.value) {
			userLocation.value = location;
			isTrackingUser.value = true;
			console.log('Flying to:', [location.longitude, location.latitude]);
			instance.value.flyTo({ center: [location.longitude, location.latitude], zoom: 17, essential: true });
		}
	};

	const resize = () => instance.value?.resize();

	const clearSeedMarkers = () => {
		activeMarkers.value.forEach(marker => {
			render(null, marker.getElement());
			marker.remove();
		});
		activeMarkers.value.clear();
	};

	const destroyMap = () => {
		stopTracking();
		clearSeedMarkers();
		instance.value?.remove();
		instance.value = null;
		isMapReady.value = false;
	};

	return {
		instance,
		userLocation,
		isMapReady,
		isTrackingUser,
		initMap,
		centerOnUser,
		resize,
		updateSeedsSource,
		setOnPointClick,
		clearSeedMarkers,
		destroyMap,
	};
});
