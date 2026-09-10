<template>
  <BaseModule padding="p-0" overflow-hidden>
    <div ref="mapElement" class="h-[280px] w-full sm:h-[360px]"></div>
  </BaseModule>
</template>

<script setup lang="ts">
import { computed, getCurrentInstance, nextTick, onUnmounted, ref, shallowRef, watch } from 'vue';
import mapboxgl from 'mapbox-gl';
import 'mapbox-gl/dist/mapbox-gl.css';
import BaseModule from '@/components/base/BaseModule.vue';
import { mountSeedMarkerElement, unmountSeedMarkerElement, useMapStore } from '@/stores/map';
import type { Seed } from '@/stores/seeds';

type GardenRange = 'today' | 'yesterday' | 'past-7-days' | 'past-month' | 'archive';

const props = defineProps<{
  seeds: Seed[];
  range: GardenRange | null;
  visible: boolean;
}>();

const mapStore = useMapStore();
const vueInstance = getCurrentInstance();
const mapElement = ref<HTMLElement | null>(null);
const gardenMap = shallowRef<mapboxgl.Map | null>(null);
const gardenMarkers = shallowRef<Map<string, mapboxgl.Marker>>(new Map());
const mapReady = ref(false);

const seedsKey = computed(() => props.seeds.map(seed => `${seed.id}:${seed.location}:${seed.album_art_url}`).join('|'));

const parseSeedCoords = (location: string | { type: string; coordinates: [number, number] }) => {
  if (typeof location === 'object' && Array.isArray(location.coordinates)) {
    const [lng, lat] = location.coordinates;
    if (!Number.isFinite(lng) || !Number.isFinite(lat)) return null;
    return [lng, lat] as [number, number];
  }

  if (typeof location !== 'string') return null;

  const match = location.match(/POINT\(([-\d.]+) ([-\d.]+)\)/);
  if (!match) return null;

  const lng = parseFloat(match[1]);
  const lat = parseFloat(match[2]);
  if (!Number.isFinite(lng) || !Number.isFinite(lat)) return null;

  return [lng, lat] as [number, number];
};

const rangeZoom = (range: GardenRange | null, single = false) => {
  if (single) return 16.3;
  if (range === 'today') return 15.4;
  if (range === 'yesterday') return 14.8;
  if (range === 'past-7-days') return 13.8;
  if (range === 'past-month') return 12.9;
  if (range === 'archive') return 11.8;
  return 12.7;
};

const waitForPaint = async () => {
  await nextTick();
  await new Promise<void>(resolve => {
    requestAnimationFrame(() => resolve());
  });
};

const clearMapMarkers = () => {
  gardenMarkers.value.forEach(marker => {
    unmountSeedMarkerElement(marker.getElement());
    marker.remove();
  });
  gardenMarkers.value.clear();
};

const ensureGardenMap = async () => {
  if (gardenMap.value || !mapElement.value || !props.visible) return;

  const loc = mapStore.userLocation;
  const center: [number, number] = loc
    ? [loc.longitude, loc.latitude]
    : [-79.3832, 43.6532];

  mapboxgl.accessToken = import.meta.env.VITE_MAPBOX_TOKEN;
  gardenMap.value = new mapboxgl.Map({
    container: mapElement.value,
    style: 'mapbox://styles/quadralift/cme4nh21m01md01qp9u63bp9e',
    center,
    zoom: 12.7,
    interactive: false,
    attributionControl: false,
    dragRotate: false,
  });

  gardenMap.value.on('load', async () => {
    mapReady.value = true;
    await waitForPaint();
    gardenMap.value?.resize();
    syncMarkersAndCamera();
  });
};

const syncMarkersAndCamera = () => {
  if (!props.visible || !gardenMap.value || !mapReady.value) return;

  const validSeeds = props.seeds
    .map(seed => {
      const coords = parseSeedCoords(seed.location);
      return coords ? { seed, coords } : null;
    })
    .filter((entry): entry is { seed: Seed; coords: [number, number] } => Boolean(entry));

  const activeIds = new Set(validSeeds.map(({ seed }) => seed.id));

  gardenMarkers.value.forEach((marker, id) => {
    if (!activeIds.has(id)) {
      unmountSeedMarkerElement(marker.getElement());
      marker.remove();
      gardenMarkers.value.delete(id);
    }
  });

  validSeeds.forEach(({ seed, coords }) => {
    const existingMarker = gardenMarkers.value.get(seed.id);
    if (existingMarker) {
      existingMarker.setLngLat(coords);
      return;
    }

    const markerElement = mountSeedMarkerElement(
      seed.id,
      seed,
      vueInstance?.appContext,
      undefined,
      { interactive: false },
    );

    const marker = new mapboxgl.Marker({ element: markerElement })
      .setLngLat(coords)
      .addTo(gardenMap.value!);

    gardenMarkers.value.set(seed.id, marker);
  });

  if (!validSeeds.length) {
    const loc = mapStore.userLocation;
    gardenMap.value.flyTo({
      center: loc ? [loc.longitude, loc.latitude] : [-79.3832, 43.6532],
      zoom: rangeZoom(props.range),
      duration: 280,
      essential: true,
    });
    return;
  }

  if (validSeeds.length === 1) {
    gardenMap.value.flyTo({
      center: validSeeds[0].coords,
      zoom: rangeZoom(props.range, true),
      duration: 320,
      essential: true,
    });
    return;
  }

  try {
    const bounds = new mapboxgl.LngLatBounds();
    validSeeds.forEach(({ coords }) => bounds.extend(coords));
    gardenMap.value.fitBounds(bounds, {
      padding: 40,
      maxZoom: rangeZoom(props.range),
      duration: 360,
      essential: true,
    });
  } catch (error) {
    console.warn('Garden map bounds failed, falling back to first seed center.', error);
    gardenMap.value.flyTo({
      center: validSeeds[0].coords,
      zoom: rangeZoom(props.range, true),
      duration: 280,
      essential: true,
    });
  }
};

const destroyGardenMap = () => {
  clearMapMarkers();
  gardenMap.value?.remove();
  gardenMap.value = null;
  mapReady.value = false;
};

watch([
  () => props.visible,
  () => props.range,
  seedsKey,
], async ([visible]) => {
  if (!visible) return;

  await waitForPaint();
  await ensureGardenMap();
  gardenMap.value?.resize();
  syncMarkersAndCamera();
}, { flush: 'post', immediate: true });

onUnmounted(() => {
  destroyGardenMap();
});
</script>