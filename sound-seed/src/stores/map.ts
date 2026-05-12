import { defineStore } from 'pinia';
import { ref, shallowRef, render, h } from 'vue';
import mapboxgl from 'mapbox-gl';
import 'mapbox-gl/dist/mapbox-gl.css';
import { useLocation } from '@/composables/useLocation';
import MapSeedMarker from '@/components/MapSeedMarker.vue';
import { Geolocation } from '@capacitor/geolocation';

const SEED_CLUSTER_MAX_ZOOM = 17;
const SEED_CLUSTER_MIN_POINTS = 4;
const SEED_CLUSTER_RADIUS = 90;

export const mountSeedMarkerElement = (
	seedId: string,
	properties: any,
	appContext?: any,
	onClick?: (seedId: string, props: any) => void,
	options?: {
		interactive?: boolean;
	},
) => {
	const el = document.createElement('div');
	renderSeedMarkerElement(el, seedId, properties, appContext, onClick, options);
	return el;
};

export const updateSeedMarkerElement = (
	element: Element | null | undefined,
	seedId: string,
	properties: any,
	appContext?: any,
	onClick?: (seedId: string, props: any) => void,
	options?: {
		interactive?: boolean;
	},
) => {
	if (!(element instanceof HTMLElement)) return;

	renderSeedMarkerElement(element, seedId, properties, appContext, onClick, options);
};

const renderSeedMarkerElement = (
	element: HTMLElement,
	seedId: string,
	properties: any,
	appContext?: any,
	onClick?: (seedId: string, props: any) => void,
	options?: {
		interactive?: boolean;
	},
) => {
	const vnode = h(MapSeedMarker, {
		seedId,
		properties,
		onClick,
		interactive: options?.interactive ?? true,
	});

	if (appContext) {
		(vnode as any).appContext = appContext;
	}

	render(vnode, element);
};

export const unmountSeedMarkerElement = (element: Element | null | undefined) => {
	if (element instanceof HTMLElement) {
		render(null, element);
	}
};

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
	const isSimulating = ref(false);

	// Markers management
	const activeMarkers = shallowRef<Map<string, mapboxgl.Marker>>(new Map());
	const activeMarkerSignatures = new Map<string, string>();
	const userMarker = shallowRef<mapboxgl.Marker | null>(null);
	let watchId: string | null = null;
	let currentAppContext: any = null;
	let simulationIntervalId: ReturnType<typeof setInterval> | null = null;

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
		// Clean up any previous map instance before re-initializing (e.g. after logout/login).
		// Without this, stale isMapReady=true, a dangling watchId, and orphaned event listeners
		// on the old detached canvas cause the new map to render black.
		if (instance.value) {
			destroyMap();
		}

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
					clusterMaxZoom: SEED_CLUSTER_MAX_ZOOM,
					clusterMinPoints: SEED_CLUSTER_MIN_POINTS,
					clusterRadius: SEED_CLUSTER_RADIUS
				});

				// Clusters (Seed Green)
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
					if (features.length === 0) return;

					const clusterId = features[0].properties?.cluster_id;
					const source = mapInstance.getSource('seeds') as mapboxgl.GeoJSONSource;
					source.getClusterExpansionZoom(clusterId, (err, zoom) => {
						if (err || zoom === null || zoom === undefined) return;

						const targetZoom = Math.min(
							Math.max(zoom, SEED_CLUSTER_MAX_ZOOM + 1),
							mapInstance.getMaxZoom(),
						);

						mapInstance.easeTo({ center: (features[0].geometry as any).coordinates, zoom: targetZoom });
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
			// Skip real GPS updates while simulation is running
			if (isSimulating.value) return;

			userLocation.value = position;

			if (userMarker.value) {
				userMarker.value.setLngLat([position.longitude, position.latitude]);
			}

			if (isTrackingUser.value && instance.value) {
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
				activeMarkerSignatures.delete(id);
			}
		});

		// 2. Add or Update markers
		inView.forEach(feature => {
			const id = feature.properties?.id;
			const lngLat = (feature.geometry as any).coordinates;
			const signature = JSON.stringify(feature.properties || {});

			if (!id) return;

			const existingMarker = activeMarkers.value.get(id);
			const previousSignature = activeMarkerSignatures.get(id);

			if (existingMarker) {
				existingMarker.setLngLat(lngLat);

				if (previousSignature !== signature) {
					updateSeedMarkerElement(
						existingMarker.getElement(),
						id,
						feature.properties,
						currentAppContext,
						(seedId: string, props: any) => {
							if (onPointClickCallback) onPointClickCallback(props, lngLat);
						},
					);
					activeMarkerSignatures.set(id, signature);
				}

				return;
			}

			const el = mountSeedMarkerElement(
				id,
				feature.properties,
				currentAppContext,
				(seedId: string, props: any) => {
					if (onPointClickCallback) onPointClickCallback(props, lngLat);
				},
			);

			const marker = new mapboxgl.Marker({ element: el })
				.setLngLat(lngLat)
				.addTo(instance.value!);

			activeMarkers.value.set(id, marker);
			activeMarkerSignatures.set(id, signature);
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
		const wasSimulating = isSimulating.value;
		if (wasSimulating) stopSimulation();

		// After simulation, force a fresh GPS read. Otherwise use cached location.
		let location = wasSimulating
			? await getCurrentPosition()
			: (userLocation.value || await getCurrentPosition());

		if (!location) {
			location = { latitude: 43.6577, longitude: -79.3806 };
		}

		if (location && instance.value) {
			userLocation.value = location;
			isTrackingUser.value = true;

			if (userMarker.value) {
				userMarker.value.setLngLat([location.longitude, location.latitude]);
			}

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
		activeMarkerSignatures.clear();
	};

	const destroyMap = () => {
		stopTracking();
		stopSimulation();
		clearSeedMarkers();
		instance.value?.remove();
		instance.value = null;
		isMapReady.value = false;
	};

	// ── Location Simulation (Dev Testing) ──────────────

	/**
	 * Simulate driving to a random point ~400m away.
	 * Useful for testing seed discovery and placement from a laptop.
	 * Click the locate button to stop and snap back to real GPS.
	 */
	const startSimulation = async () => {
		if (isSimulating.value) stopSimulation();

		if (!userLocation.value) {
			userLocation.value = await getCurrentPosition();
		}
		if (!userLocation.value) return;

		isSimulating.value = true;
		isTrackingUser.value = true;

		let destination = getRandomPointNearby(userLocation.value, 400);

		const CAR_SPEED_KMH = 90;
		const TICK_MS = 100;
		const METERS_PER_TICK = (CAR_SPEED_KMH * 1000 / 3600) * (TICK_MS / 1000);

		simulationIntervalId = setInterval(() => {
			if (!userLocation.value || !destination) return;

			const current = userLocation.value;
			const dist = getDistanceMeters(
				current.latitude, current.longitude,
				destination.latitude, destination.longitude
			);

			// Close enough → pick a new random destination
			if (dist < METERS_PER_TICK * 2) {
				destination = getRandomPointNearby(current, 400);
				return;
			}

			// Move one step toward destination
			const fraction = METERS_PER_TICK / dist;
			const newLat = current.latitude + (destination.latitude - current.latitude) * fraction;
			const newLng = current.longitude + (destination.longitude - current.longitude) * fraction;

			userLocation.value = { latitude: newLat, longitude: newLng };

			if (userMarker.value) {
				userMarker.value.setLngLat([newLng, newLat]);
			}

			if (instance.value && isTrackingUser.value) {
				instance.value.easeTo({ center: [newLng, newLat], duration: TICK_MS });
			}
		}, TICK_MS);
	};

	const stopSimulation = () => {
		if (simulationIntervalId) {
			clearInterval(simulationIntervalId);
			simulationIntervalId = null;
		}
		isSimulating.value = false;
	};

	return {
		instance,
		userLocation,
		isMapReady,
		isTrackingUser,
		isSimulating,
		initMap,
		centerOnUser,
		resize,
		updateSeedsSource,
		setOnPointClick,
		clearSeedMarkers,
		destroyMap,
		startSimulation,
		stopSimulation,
	};
});

// ── Helpers (private to this module) ──────────────────

function getDistanceMeters(lat1: number, lon1: number, lat2: number, lon2: number): number {
	const R = 6371e3;
	const toRad = (deg: number) => deg * Math.PI / 180;
	const φ1 = toRad(lat1), φ2 = toRad(lat2);
	const Δφ = toRad(lat2 - lat1), Δλ = toRad(lon2 - lon1);
	const a = Math.sin(Δφ / 2) ** 2 + Math.cos(φ1) * Math.cos(φ2) * Math.sin(Δλ / 2) ** 2;
	return R * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
}

function getRandomPointNearby(center: { latitude: number; longitude: number }, radiusMeters: number) {
	const bearing = Math.random() * 2 * Math.PI;
	const latOffset = (radiusMeters * Math.cos(bearing)) / 111320;
	const lngOffset = (radiusMeters * Math.sin(bearing)) / (111320 * Math.cos(center.latitude * Math.PI / 180));
	return {
		latitude: center.latitude + latOffset,
		longitude: center.longitude + lngOffset,
	};
}
