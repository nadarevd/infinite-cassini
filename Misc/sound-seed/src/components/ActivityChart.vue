<template>
  <div class="relative select-none" @pointerleave="onPointerLeave">
    <!-- Tooltip card -->
    <Transition name="chart-tip">
      <div
        v-if="activePoint"
        class="pointer-events-none absolute z-10 border border-white/[0.16] bg-[rgba(10,10,10,0.92)] px-3 py-2 backdrop-blur-md"
        :style="tooltipStyle"
      >
        <p class="font-mono text-[10px] uppercase tracking-[0.16em] text-white/50">{{ activePoint.label }}</p>
        <p class="mt-px font-mono text-[20px] font-semibold leading-none text-white">{{ activePoint.count }}</p>
        <p class="mt-1 font-mono text-[9px] uppercase tracking-[0.14em] text-white/35">seeds planted</p>
      </div>
    </Transition>

    <!-- Chart SVG -->
    <svg
      ref="svgRef"
      class="block w-full touch-none cursor-crosshair"
      :viewBox="`0 0 ${W} ${H}`"
      :height="H"
      preserveAspectRatio="none"
      aria-hidden="true"
      @pointermove="onPointerMove"
    >
      <defs>
        <linearGradient :id="gradId" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0%" stop-color="#08C5C3" stop-opacity="0.20" />
          <stop offset="78%" stop-color="#08C5C3" stop-opacity="0.04" />
          <stop offset="100%" stop-color="#08C5C3" stop-opacity="0" />
        </linearGradient>
      </defs>

      <!-- Grid lines -->
      <line
        v-for="y in gridLines"
        :key="y"
        x1="0" :y1="y" :x2="W" :y2="y"
        stroke="rgba(255,255,255,0.055)"
        stroke-width="1"
        vector-effect="non-scaling-stroke"
      />

      <!-- Area fill -->
      <path
        v-if="areaPath"
        :d="areaPath"
        :fill="`url(#${gradId})`"
      />

      <!-- Line -->
      <path
        v-if="linePath"
        :d="linePath"
        fill="none"
        stroke="#08C5C3"
        stroke-width="2"
        stroke-linecap="round"
        stroke-linejoin="round"
        vector-effect="non-scaling-stroke"
      />

      <!-- Cursor line -->
      <line
        v-if="activePoint"
        :x1="activePoint.x" y1="0"
        :x2="activePoint.x" :y2="H"
        stroke="rgba(255,255,255,0.14)"
        stroke-width="1"
        stroke-dasharray="3 3"
        vector-effect="non-scaling-stroke"
      />

      <!-- Dots -->
      <g v-for="(pt, i) in chartPoints" :key="`dot-${i}`">
        <!-- Outer glow ring (active only) -->
        <circle
          v-if="hoverIndex === i"
          :cx="pt.x" :cy="pt.y" r="9"
          fill="rgba(8,197,195,0.14)"
        />
        <!-- Dot -->
        <circle
          :cx="pt.x" :cy="pt.y"
          :r="hoverIndex === i ? 4.5 : 3"
          :fill="hoverIndex === i ? '#08C5C3' : 'rgba(8,197,195,0.55)'"
          :stroke="hoverIndex === i ? 'rgba(8,197,195,0.25)' : 'none'"
          :stroke-width="hoverIndex === i ? 5 : 0"
          style="transition: r 0.1s, fill 0.1s"
        />
      </g>
    </svg>

    <!-- X-axis labels -->
    <div class="mt-2.5 flex justify-between">
      <span
        v-for="(pt, i) in chartPoints"
        :key="`lbl-${i}`"
        class="font-mono text-[10px] uppercase tracking-[0.13em]"
        :class="hoverIndex === i ? 'text-white/70' : 'text-white/28'"
        style="transition: color 0.1s"
      >
        {{ pt.label }}
      </span>
    </div>
  </div>
</template>

<script setup lang="ts">
import { computed, ref } from 'vue';

type DataPoint = { label: string; count: number };
type ChartPoint = { x: number; y: number; label: string; count: number };

const props = defineProps<{
  points: DataPoint[];
}>();

// ── Layout constants ───────────────────────────────────────────────────────────
const W = 640;
const H = 200;
const PAD_TOP = 24;
const PAD_BOTTOM = 10;

// Unique gradient ID so multiple charts on one page don't collide
const gradId = `activity-fill-${Math.random().toString(36).slice(2, 7)}`;

const svgRef = ref<SVGElement | null>(null);
const hoverIndex = ref<number | null>(null);

// ── Chart points ───────────────────────────────────────────────────────────────
const chartPoints = computed<ChartPoint[]>(() => {
  const pts = props.points;
  if (!pts.length) return [];

  const maxCount = Math.max(1, ...pts.map(p => p.count));
  const usableH = H - PAD_TOP - PAD_BOTTOM;

  return pts.map((pt, i) => ({
    x: pts.length === 1 ? W / 2 : (W / (pts.length - 1)) * i,
    y: PAD_TOP + usableH - (pt.count / maxCount) * usableH,
    label: pt.label,
    count: pt.count,
  }));
});

// ── Smooth cubic bezier path (catmull-rom → bezier) ───────────────────────────
const linePath = computed(() => {
  const pts = chartPoints.value;
  if (pts.length < 2) return '';

  const t = 0.35;
  const floor = H - PAD_BOTTOM;
  const clampY = (v: number) => Math.max(PAD_TOP, Math.min(floor, v));
  const parts: string[] = [`M ${f(pts[0].x)} ${f(pts[0].y)}`];

  for (let i = 1; i < pts.length; i++) {
    const p0 = pts[i - 2] ?? pts[i - 1];
    const p1 = pts[i - 1];
    const p2 = pts[i];
    const p3 = pts[i + 1] ?? pts[i];

    const cp1x = p1.x + (p2.x - p0.x) * t;
    const cp1y = clampY(p1.y + (p2.y - p0.y) * t);
    const cp2x = p2.x - (p3.x - p1.x) * t;
    const cp2y = clampY(p2.y - (p3.y - p1.y) * t);

    parts.push(`C ${f(cp1x)} ${f(cp1y)} ${f(cp2x)} ${f(cp2y)} ${f(p2.x)} ${f(p2.y)}`);
  }

  return parts.join(' ');
});

// ── Area fill path ─────────────────────────────────────────────────────────────
const areaPath = computed(() => {
  const pts = chartPoints.value;
  if (!pts.length || !linePath.value) return '';
  const bottom = H - PAD_BOTTOM;
  return `${linePath.value} L ${f(pts[pts.length - 1].x)} ${bottom} L ${f(pts[0].x)} ${bottom} Z`;
});

// ── Grid lines ─────────────────────────────────────────────────────────────────
const gridLines = computed(() => {
  const usableH = H - PAD_TOP - PAD_BOTTOM;
  return [0, 1, 2, 3].map(i => PAD_TOP + (usableH / 3) * i);
});

// ── Tooltip ────────────────────────────────────────────────────────────────────
const activePoint = computed(() =>
  hoverIndex.value !== null ? chartPoints.value[hoverIndex.value] : null,
);

const tooltipStyle = computed(() => {
  const pt = activePoint.value;
  if (!pt) return {};
  const pct = pt.x / W;
  const translateX = pct < 0.12 ? '0%' : pct > 0.82 ? '-100%' : '-50%';
  return {
    left: `${(pt.x / W) * 100}%`,
    top: 0,
    transform: `translateX(${translateX}) translateY(-110%)`,
  };
});

// ── Interaction ────────────────────────────────────────────────────────────────
const onPointerMove = (e: PointerEvent) => {
  const svg = svgRef.value;
  if (!svg || !chartPoints.value.length) return;

  const rect = svg.getBoundingClientRect();
  const svgX = ((e.clientX - rect.left) / rect.width) * W;

  let nearestIdx = 0;
  let nearestDist = Infinity;

  chartPoints.value.forEach((pt, i) => {
    const dist = Math.abs(pt.x - svgX);
    if (dist < nearestDist) {
      nearestDist = dist;
      nearestIdx = i;
    }
  });

  hoverIndex.value = nearestIdx;
};

const onPointerLeave = () => {
  hoverIndex.value = null;
};

// ── Helpers ────────────────────────────────────────────────────────────────────
const f = (n: number) => n.toFixed(1);
</script>

<style scoped>
.chart-tip-enter-active,
.chart-tip-leave-active {
  transition: opacity 0.1s ease, transform 0.1s ease;
}
.chart-tip-enter-from,
.chart-tip-leave-to {
  opacity: 0;
  transform: translateX(var(--tip-tx, -50%)) translateY(calc(-110% + 6px));
}
</style>
