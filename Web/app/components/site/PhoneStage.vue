<script setup lang="ts">
/**
 * One or more 3D phones that make an entrance the first time they are seen.
 *
 * Every phone starts in its `from` pose and springs to its `pose`. The spring
 * is slightly loose, so a phone that arrives from its back swings past and
 * settles, the way a hand would turn it. Changing a phone's `screen` later
 * turns it once round and swaps the picture while the back is to the viewer.
 *
 * Each display runs one of the loops in ~/site/screens. While the phones move
 * everything is drawn every frame; once they settle, only the displays change
 * and 30 frames a second is plenty. Nothing at all is drawn off screen. All stages
 * share one renderer (~/site/studio), and three.js is only fetched when the
 * first of them comes near the viewport. Reduced motion skips
 * straight to the final pose; without WebGL the `still` stays: a
 * picture of the first pose, in the page from the start, which the live phone
 * replaces in one frame. It must be fitWidth by fitHeight in shape to line up.
 */
import type * as THREE from 'three'
import { ALBUMS, type Album } from '~/site/albums'
import type { Phone } from '~/site/phone3d'
import { SCREENS, SCREEN_H, SCREEN_W, prepare, type ScreenName, type ScreenState } from '~/site/screens'

export interface Pose { x?: number; y?: number; z?: number; rx?: number; ry?: number; rz?: number }
export interface StagePhone { screen: ScreenName; pose: Pose; from: Pose; delay?: number }

const props = withDefaults(defineProps<{
  phones: StagePhone[]
  label: string
  /** The song on the player and in the map's story. */
  song?: Album
  /** Centimetres of scene that must fit in the stage. A phone is 7 by 15. */
  fitWidth?: number
  fitHeight?: number
  still?: string
  threshold?: number
  /** Hangs in the air while nobody is holding it, and swings when the song changes. */
  float?: boolean
}>(), { fitWidth: 10, fitHeight: 17, song: () => ALBUMS[0]!, still: undefined, threshold: 0.35, float: false })

const AXES = ['x', 'y', 'z', 'rx', 'ry', 'rz'] as const
type Axis = typeof AXES[number]
interface Actor {
  phone: Phone
  at: Record<Axis, number>
  speed: Record<Axis, number>
  to: Record<Axis, number>
  wait: number
  flip: { screen: ScreenName | '' } | null
  /** What the display is running, and how far into its loop it is. */
  screen: ScreenName
  clock: number
  ink: CanvasRenderingContext2D
  texture: THREE.CanvasTexture
}

const emit = defineEmits<{ ready: [] }>()
const root = ref<HTMLElement>()
const canvas = ref<HTMLCanvasElement>()
const ready = ref(false)
let dispose = () => {}

const pose = (p: Pose) => Object.fromEntries(AXES.map(a => [a, p[a] ?? 0])) as Record<Axis, number>

async function start(el: HTMLElement, surface: HTMLCanvasElement, reduced: boolean) {
  const [T, { createPhone }, { openStudio, quiet }] = await Promise.all([import('three'), import('~/site/phone3d'), import('~/site/studio')])
  let gone = false
  await quiet()
  const studio = openStudio()
  const ink = surface.getContext('2d')
  if (!studio || !ink) return () => {}
  const scene = new T.Scene()
  scene.environment = studio.light
  const key = new T.DirectionalLight(0xffffff, 1.6)
  key.position.set(-9, 14, 16)
  scene.add(key)
  const FOV = 22
  const camera = new T.PerspectiveCamera(FOV, 1, 10, 140)

  const state: ScreenState = { song: props.song, library: ALBUMS, fresh: 1 }
  let changed = -1e6

  function paint(a: Actor) {
    const loop = SCREENS[a.screen]
    a.ink.setTransform(a.ink.canvas.width / SCREEN_W, 0, 0, a.ink.canvas.height / SCREEN_H, 0, 0)
    loop.draw(a.ink, reduced ? loop.still : a.clock % loop.length, state)
    a.texture.needsUpdate = true
  }

  const small = window.innerWidth < 860
  const actors: Actor[] = []
  // One at a time, with a breath between, so no frame carries all of it.
  for (const p of props.phones) {
    await prepare(p.screen, state)
    await quiet()
    const phone = createPhone()
    const surface = document.createElement('canvas')
    surface.width = small ? 600 : 720
    surface.height = Math.round(surface.width * SCREEN_H / SCREEN_W)
    const texture = new T.CanvasTexture(surface)
    texture.colorSpace = T.SRGBColorSpace
    texture.anisotropy = studio.anisotropy
    phone.setScreen(texture)
    const actor: Actor = {
      phone, at: pose(reduced ? p.pose : p.from), speed: pose({}), to: pose(p.pose), wait: reduced ? 0 : p.delay ?? 0, flip: null,
      screen: p.screen, clock: 0, ink: surface.getContext('2d', { alpha: false })!, texture,
    }
    paint(actor)
    studio.load(texture)
    actors.push(actor)
    scene.add(phone.group)
  }

  // The page may have moved on to another screen or song during set-up.
  state.song = props.song
  for (const [i, a] of actors.entries()) {
    const now = props.phones[i]!.screen
    if (now !== a.screen) { await prepare(now, state); a.screen = now }
  }

  const lean = { x: 0, y: 0, tx: 0, ty: 0 }
  let grabbed: { actor: Actor; x: number } | null = null
  let visible = false
  let entered = reduced
  let raf = 0
  let last = 0
  let due = 0
  /** Time in the air, and how fully it is floating: none while held. */
  const air = { t: 0, amount: 0 }

  function draw() {
    for (const { phone, at } of actors) {
      const f = air.amount
      phone.group.position.set(at.x, at.y + Math.sin(air.t * 1.5) * 0.42 * f, at.z)
      phone.group.rotation.set(
        at.rx + lean.y + Math.cos(air.t * 1.1) * 0.05 * f,
        at.ry + lean.x + Math.sin(air.t * 0.8) * 0.2 * f,
        at.rz + Math.sin(air.t * 0.95 + 1) * 0.028 * f)
    }
    studio!.shoot(scene, camera, ink!)
  }

  function step(dt: number) {
    let moving = false
    if (props.float && !reduced) {
      air.t += dt
      const aloft = grabbed || actors.some(a => a.wait > 0) ? 0 : 1
      air.amount += (aloft - air.amount) * Math.min(1, dt * 1.6)
      moving = true
    }
    for (const a of actors) {
      if (a.wait > 0) { a.wait -= dt; moving = true; continue }
      for (const axis of AXES) {
        if (axis === 'ry' && grabbed?.actor === a) { moving = true; continue }
        // Looser on entrance, tighter for a full turn, or the turn overshoots.
        const stiffness = a.flip ? 26 : 15
        const damping = a.flip ? 8.6 : 4.3
        a.speed[axis] += ((a.to[axis] - a.at[axis]) * stiffness - a.speed[axis] * damping) * dt
        a.at[axis] += a.speed[axis] * dt
        if (Math.abs(a.speed[axis]) > 0.002 || Math.abs(a.to[axis] - a.at[axis]) > 0.0008) moving = true
      }
      if (a.flip) {
        if (a.flip.screen && Math.cos(a.at.ry) < -0.2) {
          const name = a.flip.screen
          a.flip.screen = ''
          a.screen = name
          a.clock = 0
        }
        if (Math.abs(a.to.ry - a.at.ry) < 0.01) a.flip = null
      }
    }
    lean.x += (lean.tx - lean.x) * Math.min(1, dt * 5)
    lean.y += (lean.ty - lean.y) * Math.min(1, dt * 5)
    return moving || Math.abs(lean.tx - lean.x) + Math.abs(lean.ty - lean.y) > 0.0008
  }

  function frame(now: number) {
    raf = 0
    // Fixed small steps keep the spring stable when a frame is late.
    let left = Math.min(0.05, last ? (now - last) / 1000 : 1 / 60)
    last = now
    const span = left
    let moving = false
    while (left > 0) { const dt = Math.min(left, 1 / 120); moving = step(dt) || moving; left -= dt }
    due += span
    const tick = !reduced && due >= 1 / 31
    if (tick) {
      state.fresh = Math.min(1, (now - changed) / 450)
      for (const a of actors) {
        // A loop waits for its phone to be facing the visitor.
        if (a.wait <= 0 && Math.cos(a.at.ry) > 0.5) a.clock += due
        if (Math.cos(a.at.ry) > 0) paint(a)
      }
      due = 0
    }
    if (moving || tick) draw()
    if (visible && (moving || !reduced)) raf = requestAnimationFrame(frame)
    else last = 0
  }
  function wake() { if (!raf && visible && entered) raf = requestAnimationFrame(frame) }

  function resize() {
    const { clientWidth: w, clientHeight: h } = el
    if (!w || !h) return
    // Sharp up to three million pixels; past that nobody sees the difference.
    const ratio = Math.min(window.devicePixelRatio, 2, Math.sqrt(3e6 / (w * h)))
    surface.width = Math.round(w * ratio)
    surface.height = Math.round(h * ratio)
    camera.aspect = w / h
    const tall = Math.max(props.fitHeight, props.fitWidth / camera.aspect)
    camera.position.z = tall / 2 / Math.tan((FOV / 2) * (Math.PI / 180))
    camera.updateProjectionMatrix()
    draw()
  }

  const sizer = new ResizeObserver(resize)
  sizer.observe(el)
  const watcher = new IntersectionObserver(([entry]) => {
    visible = !!entry?.isIntersecting
    if (entry && entry.intersectionRatio >= props.threshold) entered = true
    if (!visible) { cancelAnimationFrame(raf); raf = 0; last = 0 }
    wake()
  }, { threshold: [0, props.threshold] })
  watcher.observe(el)

  // Drag to turn. Letting go springs home, on to whichever turn is nearest.
  const nearest = (e: PointerEvent) => {
    const box = el.getBoundingClientRect()
    const cx = ((e.clientX - box.left) / box.width - 0.5) * 2 * Math.tan((FOV / 2) * (Math.PI / 180)) * camera.position.z * camera.aspect
    return actors.reduce((a, b) => Math.abs(b.at.x - cx) < Math.abs(a.at.x - cx) ? b : a)
  }
  const down = (e: PointerEvent) => {
    if (reduced && e.pointerType === 'mouse' && e.button) return
    grabbed = { actor: nearest(e), x: e.clientX }
    surface.setPointerCapture(e.pointerId)
    wake()
  }
  const move = (e: PointerEvent) => {
    if (grabbed) {
      const by = (e.clientX - grabbed.x) * 0.011
      grabbed.x = e.clientX
      grabbed.actor.at.ry += by
      grabbed.actor.speed.ry = by * 40
    }
    else if (!reduced && e.pointerType === 'mouse') {
      const box = el.getBoundingClientRect()
      lean.tx = ((e.clientX - box.left) / box.width - 0.5) * 0.16
      lean.ty = ((e.clientY - box.top) / box.height - 0.5) * 0.1
    }
    wake()
  }
  const up = () => {
    if (!grabbed) return
    const a = grabbed.actor
    const turn = Math.PI * 2
    a.to.ry += Math.round((a.at.ry - a.to.ry) / turn) * turn
    grabbed = null
    wake()
  }
  const leave = () => { lean.tx = 0; lean.ty = 0; wake() }
  surface.addEventListener('pointerdown', down)
  surface.addEventListener('pointermove', move)
  surface.addEventListener('pointerup', up)
  surface.addEventListener('pointercancel', up)
  surface.addEventListener('pointerleave', leave)

  const stop = watch(() => props.phones.map(p => p.screen), (now, before) => {
    now.forEach((name, i) => {
      const a = actors[i]
      if (!a || name === before[i]) return
      if (reduced) { prepare(name, state).then(() => { a.screen = name; paint(a); draw() }); return }
      prepare(name, state)
      // A tap during a turn just changes which screen that turn ends on.
      if (a.flip?.screen) a.flip.screen = name
      else { a.to.ry += Math.PI * 2; a.flip = { screen: name } }
      wake()
    })
  })

  const stopSong = watch(() => props.song, (song) => {
    state.song = song
    changed = performance.now()
    for (const a of actors) {
      a.clock = 0
      if (props.float && !grabbed && a.wait <= 0) a.speed.ry += 1.7
    }
    if (reduced) refresh()
  })
  // With no loop running, repaint a few times as the covers arrive.
  const refresh = () => { for (const ms of [0, 800, 2500, 6000]) setTimeout(() => { if (!gone) { actors.forEach(paint); draw() } }, ms) }
  if (reduced) refresh()
  const stopFit = watch(() => [props.fitWidth, props.fitHeight], resize)
  await studio.warm(scene, camera)
  resize()
  ready.value = true
  emit('ready')

  return () => {
    gone = true
    stop()
    stopFit()
    stopSong()
    cancelAnimationFrame(raf)
    sizer.disconnect()
    watcher.disconnect()
    for (const a of actors) a.texture.dispose()
  }
}

let unmounted = false
onMounted(() => {
  const el = root.value
  const surface = canvas.value
  if (!el || !surface) return
  const reduced = window.matchMedia('(prefers-reduced-motion: reduce)').matches
  const near = new IntersectionObserver(async ([entry]) => {
    if (!entry?.isIntersecting) return
    near.disconnect()
    const end = await start(el, surface, reduced)
    if (unmounted) end()
    else dispose = end
  }, { rootMargin: '1400px 0px' })
  near.observe(el)
  dispose = () => near.disconnect()
})
onBeforeUnmount(() => { unmounted = true; dispose() })
</script>

<template>
  <div ref="root" class="stage" role="img" :aria-label="label">
    <img v-if="still" class="stage-still" :class="{ gone: ready }" :src="still" alt="" fetchpriority="high" decoding="sync">
    <canvas ref="canvas" class="stage-canvas" :class="{ ready, swap: still }" aria-hidden="true" />
  </div>
</template>

<style scoped>
.stage { position: relative; }
.stage-canvas { position: absolute; inset: 0; width: 100%; height: 100%; opacity: 0; cursor: grab; touch-action: pan-y; transition: opacity 200ms ease; }
.stage-canvas.ready { opacity: 1; }
/* Taking over from the still: a fade would let the green through. */
.stage-canvas.swap { transition: none; }
.stage-canvas:active { cursor: grabbing; }
.stage-still { position: absolute; inset: 0; width: 100%; height: 100%; object-fit: contain; }
.stage-still.gone { visibility: hidden; }
</style>
