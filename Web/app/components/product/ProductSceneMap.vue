<script setup lang="ts">
/**
 * The map behind the product scenes, drawn rather than fetched.
 *
 * Three phones each loading a real basemap would mean three WebGL contexts and
 * a few hundred tile requests for what is, on this page, a backdrop. This is
 * the same palette in about thirty lines of CSS: a park, a couple of roads, a
 * river of pavement — enough for a seed to be somewhere rather than nowhere.
 */
</script>

<template>
  <div class="map">
    <span class="park" />
    <span class="pond" />
    <span class="road road-a" />
    <span class="road road-b" />
    <span class="road road-c" />
    <span class="block block-a" />
    <span class="block block-b" />
    <span class="block block-c" />
  </div>
</template>

<style scoped>
.map {
  position: absolute;
  inset: 0;
  background: #1b1f1c;
  overflow: hidden;
}

.park {
  position: absolute;
  top: 18%;
  left: -12%;
  width: 86%;
  height: 46%;
  border-radius: 46% 54% 40% 60%;
  background: #22331f;
}

.pond {
  position: absolute;
  top: 30%;
  left: 12%;
  width: 22%;
  height: 11%;
  border-radius: 50%;
  background: #1d2b35;
}

.road {
  position: absolute;
  background: #2b312c;
}

.road-a {
  top: 0;
  left: 63%;
  width: 11px;
  height: 100%;
}

.road-b {
  top: 68%;
  left: 0;
  width: 100%;
  height: 13px;
}

.road-c {
  top: 0;
  left: 22%;
  width: 6px;
  height: 100%;
  opacity: 0.75;
}

.block {
  position: absolute;
  border-radius: 3px;
  background: #232824;
}

.block-a {
  top: 74%;
  left: 8%;
  width: 30%;
  height: 12%;
}

.block-b {
  top: 74%;
  left: 44%;
  width: 14%;
  height: 9%;
}

.block-c {
  top: 4%;
  left: 70%;
  width: 24%;
  height: 14%;
}
</style>
