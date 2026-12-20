<script setup lang="ts">
import { ArrowUpRight, Pause, Play } from '@lucide/vue'

// Canadian Apple Music catalogue. Only fetch audio after an explicit play request.
const records = [
  {
    title: "Passionfruit",
    artist: 'Drake',
    artwork: 'https://is1-ssl.mzstatic.com/image/thumb/Music124/v4/18/9d/b8/189db80b-bfa8-89d1-1514-5fcb7e5cf8f4/00602557611526.rgb.jpg/600x600bb.jpg',
    preview: 'https://audio-ssl.itunes.apple.com/itunes-assets/AudioPreview211/v4/3d/b7/73/3db773ac-bade-82c1-c570-4a699945d1f6/mzaf_13103071700695768982.plus.aac.p.m4a',
    link: 'https://music.apple.com/ca/album/passionfruit/1440891750?i=1440892167',
    finish: 'amber',
  },
  {
    title: "Autumn Leaves",
    artist: 'BTS',
    artwork: 'https://is1-ssl.mzstatic.com/image/thumb/Music116/v4/4c/97/6f/4c976f5c-5196-1221-8517-ddfcb0ba514c/8804775070341_Cover.jpg/600x600bb.jpg',
    preview: 'https://audio-ssl.itunes.apple.com/itunes-assets/AudioPreview221/v4/b4/ad/8f/b4ad8f7a-cc27-68ef-44b8-4793d424b766/mzaf_15082933470754784304.plus.aac.p.m4a',
    link: 'https://music.apple.com/ca/album/autumn-leaves/1598661880?i=1598661898',
    finish: 'rose',
  },
  {
    title: "Style (Taylor's Version)",
    artist: 'Taylor Swift',
    artwork: 'https://is1-ssl.mzstatic.com/image/thumb/Music211/v4/11/a6/80/11a680e6-2e48-08fa-5e87-3f18e838d31f/23UM1IM11868.rgb.jpg/600x600bb.jpg',
    preview: 'https://audio-ssl.itunes.apple.com/itunes-assets/AudioPreview221/v4/bd/5d/72/bd5d726f-f082-732a-bfac-102ab3739ec7/mzaf_13805328136345741566.plus.aac.p.m4a',
    link: 'https://music.apple.com/ca/album/style-taylors-version/1708308989?i=1708308996',
    finish: 'sky',
  },
]

const active = ref<number>()
const playing = ref(false)
const failed = ref(false)
const position = ref(0)
const duration = ref(0)
let audio: HTMLAudioElement | undefined

function clearPlayer() {
  const previous = audio
  audio = undefined
  previous?.pause()
  playing.value = false
  position.value = duration.value = 0
  failed.value = false
}

onBeforeUnmount(clearPlayer)

async function toggle(index: number) {
  const record = records[index]
  if (!record) return
  if (index !== active.value || !audio || failed.value) {
    clearPlayer()
    active.value = index
    const player = new Audio(record.preview)
    audio = player
    player.onloadedmetadata = () => {
      if (player === audio && Number.isFinite(player.duration)) duration.value = player.duration
    }
    player.ontimeupdate = () => {
      if (player === audio) position.value = player.currentTime
    }
    player.onplay = () => {
      if (player === audio) playing.value = true
    }
    player.onpause = () => {
      if (player === audio) playing.value = false
    }
    player.onended = () => {
      if (player === audio) {
        playing.value = false
        player.currentTime = 0
      }
    }
    player.onerror = () => {
      if (player === audio) {
        playing.value = false
        failed.value = true
      }
    }
  }
  const current = audio
  if (!current.paused) return current.pause()
  try {
    await current.play()
  } catch (error) {
    if (current !== audio || (error instanceof DOMException && error.name === 'AbortError')) return
    playing.value = false
    failed.value = true
  }
}

function seek(event: Event) {
  if (audio) audio.currentTime = (event.target as HTMLInputElement).valueAsNumber
}

function time(seconds: number) {
  return '0:' + String(Math.floor(seconds)).padStart(2, '0')
}
</script>

<template>
  <ul class="bin" aria-label="Song previews">
    <li v-for="(record, i) in records" :key="record.link" class="record"
      :class="[record.finish, { playing: active === i && playing }]">
      <button class="sleeve" type="button" :aria-label="(active === i && playing ? 'Pause ' : 'Preview ') + record.title"
        @click="toggle(i)">
        <span class="disc" />
        <img :src="record.artwork" :alt="record.title + ' by ' + record.artist"
          loading="lazy" decoding="async" width="600" height="600" draggable="false" />
      </button>
      <div class="shell">
        <div class="label">
          <strong>{{ record.title }}</strong>
          <span>{{ record.artist }}</span>
        </div>
        <div class="transport">
          <button type="button" :aria-label="(active === i && playing ? 'Pause ' : 'Play ') + record.title + ' preview'"
            @click="toggle(i)">
            <Pause v-if="active === i && playing" :size="17" fill="currentColor" />
            <Play v-else :size="17" fill="currentColor" />
          </button>
          <span v-if="active === i && failed" class="error" role="status">Preview unavailable</span>
          <template v-else>
            <input type="range" min="0" :max="active === i && duration || 30" step="0.1"
              :disabled="active !== i || !duration" :value="active === i ? position : 0"
              :aria-label="'Seek ' + record.title" @input="seek" />
            <span class="time">{{ active === i && duration ? time(duration - position) : '0:30' }}</span>
          </template>
          <a :href="record.link" target="_blank" rel="noopener noreferrer"
            :aria-label="'Open ' + record.title + ' in Apple Music'" title="Open in Apple Music">
            <ArrowUpRight :size="18" />
          </a>
        </div>
      </div>
    </li>
  </ul>
</template>

<style scoped>
.bin {
  display: grid;
  grid-template-columns: repeat(3, minmax(0, 1fr));
  gap: 24px;
  list-style: none;
  margin: 24px 0 0;
  padding: 24px 0;
}
.amber { --tint: #fff0de; --ink: #87471c; --tilt: -4deg; --label: #e8863c; }
.rose { --tint: #fce8ef; --ink: #943960; --tilt: -1deg; --label: #ffeac3; }
.sky { --tint: #e5f1fb; --ink: #335e84; --tilt: 3deg; --label: #a6d5ee; }
.sleeve, .transport button {
  appearance: none;
  padding: 0;
  border: 0;
  background: transparent;
}
.sleeve {
  position: relative;
  display: block;
  width: 100%;
  aspect-ratio: 1.32;
  cursor: pointer;
  margin-bottom: 20px;
}
.sleeve img, .disc {
  position: absolute;
  top: 5%;
  width: 68%;
  aspect-ratio: 1;
  box-shadow: 0 14px 24px -7px #18151b47;
  transition: transform .4s ease;
}
.sleeve img { left: 6%; height: auto; transform: rotate(var(--tilt)); }
.disc {
  right: 7%;
  /* Independent translate keeps the spindle fixed while rotate animates. */
  transition-property: translate;
  border-radius: 50%;
  background:
    radial-gradient(circle, var(--label) 24%, transparent 24.5%),
    repeating-radial-gradient(circle, #ffffff18 0 .55px, transparent .8px 3px),
    conic-gradient(#101016, #484854, #0b0b10, #202027, #101016, #484854, #0b0b10, #202027, #101016);
}
.rose .disc {
  background:
    radial-gradient(circle, var(--label) 24%, transparent 24.5%),
    repeating-radial-gradient(circle, #ffffff28 0 .55px, transparent .8px 3px),
    conic-gradient(#a34570, #ffb7a8, #9a426b, #e88da8, #a34570);
}
.record:is(:hover, :focus-within, .playing) img { transform: translateX(-4%) rotate(-5deg); }
.record:is(:hover, :focus-within, .playing) .disc { translate: 7% 0; }
.playing .disc { animation: turn 4s linear infinite; }
@keyframes turn { to { rotate: 360deg; } }
.shell {
  padding: 0 4px 4px;
  border-radius: 22px;
  background: var(--tint);
  color: var(--ink);
  box-shadow: inset 0 0 0 1px #1426190b, 0 4px 12px #14261908;
}
.label, .transport { display: flex; align-items: center; gap: 10px; }
.label { padding: 12px; justify-content: space-between; font-size: 14px; letter-spacing: -.02em; }
.label strong { color: #191d1a; font-weight: 600; }
.label span { white-space: nowrap; }
.transport {
  background: white;
  padding: 10px 6px 10px 12px;
  border: 1px solid #112e2110;
  border-radius: 18px;
}
.transport button, .transport a {
  display: grid;
  place-items: center;
  width: 42px;
  height: 42px;
  flex: none;
  border-radius: 50%;
  cursor: pointer;
}
.transport button { background: var(--ink); color: white; }
.transport a:hover { background: var(--tint); }
.transport input { flex: 1; min-width: 0; height: 32px; accent-color: var(--ink); cursor: pointer; }
.transport input:disabled {
  appearance: none;
  height: 4px;
  border-radius: 4px;
  background: var(--tint);
  cursor: default;
}
.transport input:disabled::-webkit-slider-thumb { appearance: none; }
.transport input:disabled::-moz-range-thumb { visibility: hidden; }
.time, .error { font-size: 13px; font-variant-numeric: tabular-nums; }
.error { flex: 1; }
.bin :focus-visible { outline: 2px solid var(--ink); outline-offset: 2px; }
@media (max-width: 1010px) {
  .bin {
    display: flex;
    gap: 16px;
    overflow-x: auto;
    padding-inline: 12px;
    scroll-snap-type: x mandatory;
    scroll-padding-inline: 12px;
    scrollbar-width: thin;
  }
  .record { flex: 0 0 min(84%, 342px); scroll-snap-align: center; }
}
@media (prefers-reduced-motion: reduce) {
  .sleeve img, .disc { transition: none; }
  .playing .disc { animation: none; }
}
</style>
