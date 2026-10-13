<script setup lang="ts">
/**
 * A seed marker as the map draws it (Figma Meadow/Markers): one silhouette of
 * rim, stem and knob, the album art inside the rim. Skins are the app's own
 * (MarkerSkin.swift): Matte in Meadow green, Glossy, Metallic Gold and Cherry
 * Blossom. Without art it is a mystery seed: the soil face and its question
 * mark, which is how every seed looks until you are within 50 m.
 */
const props = withDefaults(
  defineProps<{
    art?: string;
    skin?: "matte" | "glossy" | "gold" | "cherry";
    size?: number;
  }>(),
  { art: undefined, skin: "matte", size: 64 },
);

const uid = useId();
const fills: Record<string, [string, string]> = {
  matte: ["#34c759", "#34c759"],
  glossy: ["#f2a04b", "#c8661d"],
  gold: ["#f3dc9a", "#a77b2d"],
  cherry: ["#f6c3cf", "#d98a9e"],
};
const fill = computed(() => fills[props.skin] ?? fills.matte!);
</script>

<template>
  <span class="seed-pin" :style="{ width: `${size}px` }" aria-hidden="true">
    <svg viewBox="0 0 100 136" :width="size" :height="size * 1.36">
      <defs>
        <linearGradient :id="`${uid}-skin`" x1="0" y1="0" x2="0.4" y2="1">
          <stop offset="0" :stop-color="fill[0]" />
          <stop offset="1" :stop-color="fill[1]" />
        </linearGradient>
        <clipPath :id="`${uid}-face`"><circle cx="50" cy="48" r="37" /></clipPath>
      </defs>
      <path
        :fill="`url(#${uid}-skin)`"
        d="M50 2a46 46 0 0 1 14.5 89.7c-4.6 1.6-7.4 5.9-8.2 10.7l-2.1 13.3a7.6 7.6 0 1 1-8.4 0l-2.1-13.3c-.8-4.8-3.6-9.1-8.2-10.7A46 46 0 0 1 50 2z"
      />
      <image
        v-if="art"
        :href="art"
        x="13" y="11" width="74" height="74"
        preserveAspectRatio="xMidYMid slice"
        :clip-path="`url(#${uid}-face)`"
      />
      <g v-else>
        <circle cx="50" cy="48" r="37" fill="#4a3424" />
        <text x="50" y="62" text-anchor="middle" font-size="42" font-weight="700" fill="#faeed6"
          font-family="-apple-system, BlinkMacSystemFont, Inter, sans-serif">?</text>
      </g>
      <circle cx="50" cy="48" r="37" fill="none" stroke="#00000022" stroke-width="1" />
    </svg>
  </span>
</template>

<style scoped>
.seed-pin {
  display: block;
  filter: drop-shadow(0 6px 10px #0e2a1830);
}
.seed-pin svg {
  display: block;
}
</style>
