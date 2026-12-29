<script setup lang="ts">
/**
 * What Meadow+ adds, shown with the things themselves: seeds, days on the
 * ruler, covers, a skin. What everybody gets is one sentence, not five rows.
 * Every value must match Meadow/docs/PRICING.md.
 */
import { ALBUMS } from '~/site/albums'

const marker = (skin: string) => `/images/app/markers/marker-${skin}-sm.webp`
const FREE = ['glossy', 'matte', 'glossy']
const PLUS = ['metallic', 'cherry', 'vinyl', 'glossy', 'sparkle', 'eldertree', 'matte']
const covers = [3, 9, 14].map(i => ALBUMS[i]!.art.replaceAll('{s}', '100'))
</script>

<template>
  <div class="side">
    <table aria-labelledby="both-title">
      <thead>
        <tr>
          <td />
          <th scope="col"><img :src="marker('glossy')" alt="" width="40" height="54">Meadow</th>
          <th scope="col"><img :src="marker('metallic')" alt="" width="40" height="54">Meadow+</th>
        </tr>
      </thead>
      <tbody>
        <tr>
          <th scope="row">Planting</th>
          <td><span class="seeds" aria-hidden="true"><img v-for="(s, i) in FREE" :key="i" :src="marker(s)" alt=""></span>3 a day, up to 10 a week</td>
          <td><span class="seeds" aria-hidden="true"><img v-for="(s, i) in PLUS" :key="i" :src="marker(s)" alt=""></span>No daily limit</td>
        </tr>
        <tr>
          <th scope="row">Seeds last</th>
          <td><span class="days" aria-hidden="true"><i v-for="d in 30" :key="d" :class="{ up: d <= 5 }" /></span>5 days</td>
          <td><span class="days gold" aria-hidden="true"><i v-for="d in 30" :key="d" class="up" /></span>30 days</td>
        </tr>
        <tr>
          <th scope="row">Stats</th>
          <td>Day and Week</td>
          <td>Every year</td>
        </tr>
        <tr>
          <th scope="row">Auto-plant in the background</th>
          <td class="none"><span class="sr">Not included</span></td>
          <td>Included</td>
        </tr>
        <tr>
          <th scope="row">Export to an Apple Music playlist</th>
          <td class="none"><span class="sr">Not included</span></td>
          <td><span class="covers" aria-hidden="true"><img v-for="c in covers" :key="c" :src="c" alt=""></span>Included</td>
        </tr>
        <tr>
          <th scope="row">Meadow+ marker skins</th>
          <td class="none"><span class="sr">Not included</span></td>
          <td><img class="one" :src="marker('metallic')" alt="">Included</td>
        </tr>
        <tr>
          <th scope="row">+ badge by your name</th>
          <td class="none"><span class="sr">Not included</span></td>
          <td><img class="one" src="/images/app/badges/meadow-plus.png" alt="">Included, and you can hide it</td>
        </tr>
      </tbody>
    </table>
    <p class="all">Unlimited collecting, your garden, search, quests and the feed are free for everybody.</p>
  </div>
</template>

<style scoped>
.side { max-width: 860px; margin: clamp(28px, 3vw, 44px) auto 0; }
table { width: 100%; border-collapse: collapse; table-layout: fixed; text-align: left; }
thead td { width: 34%; }
thead th { padding: 0 0 14px; color: var(--deep); font-size: 17px; font-weight: 700; }
thead img { display: block; width: auto; height: 54px; margin-bottom: 8px; }
/* Hairlines in the walking route's dots, kept faint. */
tbody tr { background: radial-gradient(circle, rgb(10 60 30 / 0.3) 0.8px, transparent 1.2px) 0 0 / 7px 2px repeat-x; }
tbody th, tbody td { height: 58px; padding: 10px 16px 10px 0; vertical-align: middle; font-size: 16px; line-height: 1.35; }
tbody th { font-weight: 500; color: var(--ink); }
tbody td { color: var(--soft); }
tbody td:last-child { padding-right: 0; color: var(--deep); font-weight: 600; }
.none::before { content: ''; display: block; width: 14px; height: 2px; border-radius: 1px; background: #9db3a5; }
.seeds { display: flex; margin: 4px 0 6px; }
.seeds img { width: auto; height: 32px; margin-right: 2px; }
.days { display: flex; gap: 3px; margin: 6px 0 8px; }
.days i { width: 3px; height: 14px; border-radius: 1.5px; background: #d5e2da; }
.days .up { background: #0a9c41; }
.days.gold .up { background: #e0a21a; }
.covers { display: inline-flex; margin-right: 12px; vertical-align: middle; }
.covers img { width: 30px; height: 30px; border-radius: 3px; box-shadow: 0 0 0 2px #fff; }
.covers img + img { margin-left: -10px; }
.one { width: auto; height: 32px; margin-right: 12px; vertical-align: middle; }
.all { margin: 22px 0 0; font-size: 16px; line-height: 1.5; color: var(--soft); }
.sr { position: absolute; width: 1px; height: 1px; overflow: hidden; clip-path: inset(50%); }
@media (max-width: 620px) {
  thead td { width: 32%; }
  tbody th, tbody td { padding-right: 10px; font-size: 14px; }
  .days { gap: 1.5px; } .days i { width: 1.8px; }
  .seeds img { height: 24px; margin-right: -5px; }
  .covers, .one { display: flex; width: max-content; margin: 2px 0 6px; }
}
</style>
