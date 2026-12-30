/**
 * Meadow's screens, moving. Each one is a short loop drawn on a 2D canvas that
 * the 3D phone wears as its display: real captures for the parts that hold
 * still, redrawn pieces for the parts that move. That keeps them sharp, a few
 * kilobytes each, and able to show whichever song the page asks for.
 *
 * Everything is laid out on a 446 × 969 screen. The rules and names (50 m,
 * XP, quests) are the app's own; people and counts are examples.
 */
import type { Album } from '~/site/albums'

export const SCREEN_W = 446
export const SCREEN_H = 969
export type ScreenName = 'map' | 'playing' | 'garden' | 'feed' | 'quests' | 'store' | 'welcome'

export interface ScreenState {
  song: Album
  library: Album[]
  /** 0 to 1 over the moment after the song changes. */
  fresh?: number
}
type Ctx = CanvasRenderingContext2D
export interface LiveScreen {
  /** Seconds in one loop. */
  length: number
  /** The moment that says the most, for visitors who asked for less motion. */
  still: number
  draw: (c: Ctx, t: number, state: ScreenState) => void
}

const FONT = '-apple-system, "SF Pro Text", Inter, "Inter Fallback", sans-serif'
const GREEN = '#40db69'

/* ---- small helpers ---- */
const clamp = (v: number, a = 0, b = 1) => Math.min(b, Math.max(a, v))
const ease = (v: number) => { const x = clamp(v); return x * x * (3 - 2 * x) }
const out = (v: number) => 1 - (1 - clamp(v)) ** 4
/** 0 to 1 between two moments, eased. */
const seg = (t: number, a: number, b: number, f = ease) => f((t - a) / (b - a))
const mix = (a: number, b: number, k: number) => a + (b - a) * k
/** Up then back down: for presses, pops and pulses. */
const pulse = (t: number, at: number, length: number) => t < at || t > at + length ? 0 : Math.sin(((t - at) / length) * Math.PI)

type Picture = HTMLImageElement | ImageBitmap
interface Fetched { picture: Picture | null; done: Promise<void> }
const images = new Map<string, Fetched>()
/** Fetched and unpacked off the page's own thread. An <img> is the way in for SVG, or if that fails. */
async function unpack(src: string): Promise<Picture> {
  if (!src.endsWith('.svg')) {
    try { return await createImageBitmap(await (await fetch(src)).blob()) }
    catch { /* fall through */ }
  }
  const el = new Image()
  el.crossOrigin = 'anonymous'
  el.src = src
  await el.decode()
  return el
}
/** Starts the download on first use; draws nothing until it has arrived. */
function image(src: string): Picture | null {
  let got = images.get(src)
  if (!got) {
    const item: Fetched = { picture: null, done: Promise.resolve() }
    item.done = unpack(src).then((p) => { item.picture = p }, () => {})
    images.set(src, got = item)
  }
  return got.picture
}
async function load(...sources: string[]) {
  await Promise.all(sources.map((src) => { image(src); return images.get(src)!.done }))
}
const shot = (name: string) => `/images/site/screens/${name}.webp`
export const cover = (a: Album, size = 600) => a.art.replaceAll('{s}', String(size))

function full(c: Ctx, name: string) { const im = image(shot(name)); if (im) c.drawImage(im, 0, 0, SCREEN_W, SCREEN_H) }
/** Draws one rectangle of a capture, in screen units, somewhere else. */
function part(c: Ctx, name: string, x: number, y: number, w: number, h: number, dx = x, dy = y) {
  const im = image(shot(name))
  if (!im) return
  const k = im.width / SCREEN_W
  c.drawImage(im, x * k, y * k, w * k, h * k, dx, dy, w, h)
}
function rounded(c: Ctx, x: number, y: number, w: number, h: number, r: number) { c.beginPath(); c.roundRect(x, y, w, h, r) }
function picture(c: Ctx, src: string, x: number, y: number, s: number, r = 0) {
  const im = image(src)
  c.save()
  rounded(c, x, y, s, s, r)
  c.fillStyle = '#1b2a22'
  c.fill()
  if (im) { c.clip(); c.drawImage(im, x, y, s, s) }
  c.restore()
}
function text(c: Ctx, s: string, x: number, y: number, size: number, weight = 400, color = '#fff', align: CanvasTextAlign = 'left', max?: number) {
  c.font = `${weight} ${size}px ${FONT}`
  c.fillStyle = color
  c.textAlign = align
  c.textBaseline = 'alphabetic'
  let line = s
  if (max) while (line.length > 3 && c.measureText(line).width > max) line = `${line.slice(0, -2).trimEnd()}…`
  c.fillText(line, x, y)
}
function heart(c: Ctx, x: number, y: number, s: number, color: string) {
  c.save()
  c.translate(x, y)
  c.scale(s / 24, s / 24)
  c.beginPath()
  c.moveTo(0, 9.5)
  c.bezierCurveTo(-15, -1, -10, -11.5, -4.5, -10)
  c.bezierCurveTo(-2, -9.5, -0.6, -8, 0, -6.6)
  c.bezierCurveTo(0.6, -8, 2, -9.5, 4.5, -10)
  c.bezierCurveTo(10, -11.5, 15, -1, 0, 9.5)
  c.fillStyle = color
  c.fill()
  c.restore()
}
function tick(c: Ctx, x: number, y: number, s: number, color = '#fff') {
  c.beginPath()
  c.moveTo(x - s * 0.5, y)
  c.lineTo(x - s * 0.12, y + s * 0.38)
  c.lineTo(x + s * 0.55, y - s * 0.42)
  c.strokeStyle = color
  c.lineWidth = s * 0.22
  c.lineCap = c.lineJoin = 'round'
  c.stroke()
}
/** The visitor's finger: glides through stops, sinking a little at each tap. */
function finger(c: Ctx, t: number, from: number, to: number, stops: [at: number, x: number, y: number][]) {
  const shown = seg(t, from, from + 0.35) * (1 - seg(t, to - 0.35, to))
  if (shown <= 0) return
  let [, x, y] = stops[0]!
  for (let i = 1; i < stops.length; i++) {
    const k = seg(t, Math.max(stops[i - 1]![0] + 0.3, stops[i]![0] - 0.9), stops[i]![0])
    x = mix(x, stops[i]![1], k)
    y = mix(y, stops[i]![2], k)
  }
  const press = Math.max(...stops.map(([at]) => pulse(t, at - 0.12, 0.34)))
  for (const [at, px, py] of stops) {
    const k = clamp((t - at) / 0.6)
    if (k <= 0 || k >= 1) continue
    c.beginPath()
    c.arc(px, py, 16 + 30 * out(k), 0, 7)
    c.strokeStyle = `rgb(255 255 255 / ${0.8 * (1 - k)})`
    c.lineWidth = 3
    c.stroke()
  }
  c.save()
  c.globalAlpha = shown
  c.shadowColor = 'rgb(0 0 0 / 0.4)'
  c.shadowBlur = 14
  c.shadowOffsetY = 4
  c.beginPath()
  c.arc(x, y, 18 - 4 * press, 0, 7)
  c.fillStyle = `rgb(255 255 255 / ${0.72 + 0.2 * press})`
  c.fill()
  c.shadowColor = 'transparent'
  c.strokeStyle = 'rgb(0 0 0 / 0.3)'
  c.lineWidth = 1.5
  c.stroke()
  c.restore()
}

/* ---- Now playing: shared by its own loop and the map's sheet ---- */
function nowPlaying(c: Ctx, song: Album, played: number, liked: number, collected: number, fresh = 1) {
  full(c, 'playing-plate')
  c.save()
  c.shadowColor = 'rgb(0 0 0 / 0.45)'
  c.shadowBlur = 40
  c.shadowOffsetY = 14
  c.fillStyle = '#0a1f18'
  rounded(c, 112, 93, 224, 224, 6)
  c.fill()
  c.restore()
  const s0 = 224 * mix(0.9, 1, out(fresh))
  c.globalAlpha = ease(fresh)
  picture(c, cover(song), 224 - s0 / 2, 205 - s0 / 2, s0, 6)
  text(c, song.title, 223, 355, 22, 600, '#fff', 'center', 380)
  text(c, song.artist, 223, 381, 17, 400, 'rgb(255 255 255 / 0.62)', 'center', 360)
  c.globalAlpha = 1

  rounded(c, 24, 480, 398, 6, 3)
  c.fillStyle = 'rgb(255 255 255 / 0.22)'
  c.fill()
  rounded(c, 24, 480, Math.max(6, 398 * played), 6, 3)
  c.fillStyle = '#fff'
  c.fill()
  const s = Math.floor(played * 30)
  text(c, `0:${String(s).padStart(2, '0')}`, 24, 502, 12, 400, 'rgb(255 255 255 / 0.6)')
  text(c, `-0:${String(30 - s).padStart(2, '0')}`, 422, 502, 12, 400, 'rgb(255 255 255 / 0.6)', 'right')

  if (liked > 0) {
    rounded(c, 20, 513, 68, 34, 17)
    c.fillStyle = '#334c4d'
    c.fill()
    heart(c, 43, 531, 19 * (1 + 0.5 * Math.sin(clamp(liked) * Math.PI)), '#ff4d67')
    text(c, '58', 57, 536, 16)
  }
  if (collected > 0) {
    rounded(c, 209, 512, 100, 36, 18)
    c.fillStyle = '#12573a'
    c.fill()
    c.globalAlpha = clamp(collected)
    tick(c, 227, 530, 13, '#7af0a5')
    text(c, 'Collected', 240, 535.5, 14.5, 600, '#b9f8d0')
    c.globalAlpha = 1
  }
}

const playing: LiveScreen = {
  length: 30,
  still: 9,
  draw(c, t, { song, fresh }) {
    nowPlaying(c, song, t / 30, t > 4.8 ? clamp((t - 4.8) / 0.4) : 0, 0, fresh)
    finger(c, t, 3.7, 5.6, [[3.7, 150, 640], [4.8, 43, 530]])
  },
}

/* ---- Map: tap the song inside the 50 m ring, hear it, collect it ---- */
const PIN = { x: 273, y: 447 }
const map: LiveScreen = {
  length: 12,
  still: 0,
  draw(c, t, { song }) {
    full(c, 'map')
    // The location dot breathes.
    const beat = (t % 2.4) / 2.4
    c.beginPath()
    c.arc(223, 516, 8 + 34 * beat, 0, 7)
    c.fillStyle = `rgb(0 122 255 / ${0.22 * (1 - beat)})`
    c.fill()

    const collected = t > 6.1
    const hop = pulse(t, 1.75, 0.5) * 9
    const call = t < 1.7 ? (t % 1.1) / 1.1 : 0
    if (call) {
      c.beginPath()
      c.arc(PIN.x, PIN.y, 24 + 22 * call, 0, 7)
      c.strokeStyle = `rgb(14 110 70 / ${0.7 * (1 - call)})`
      c.lineWidth = 3
      c.stroke()
    }
    // Its marker, wearing the song that is about to play.
    c.save()
    c.translate(0, -hop)
    if (hop > 0.1) part(c, 'map', PIN.x - 26, PIN.y - 26, 52, 70)
    picture(c, cover(song, 300), PIN.x - 19, PIN.y - 19, 38, 19)
    if (collected) {
      const k = out((t - 8.7) / 0.4)
      if (k > 0) {
        c.beginPath()
        c.arc(PIN.x + 19, PIN.y - 17, 12 * k, 0, 7)
        c.fillStyle = '#34c759'
        c.fill()
        c.lineWidth = 2.5
        c.strokeStyle = '#fff'
        c.stroke()
        tick(c, PIN.x + 19, PIN.y - 17, 10 * k)
      }
    }
    c.restore()

    const up = seg(t, 2, 2.65, out) * (1 - seg(t, 8, 8.5))
    if (up > 0) {
      c.fillStyle = `rgb(0 0 0 / ${0.35 * up})`
      c.fillRect(0, 0, SCREEN_W, SCREEN_H)
      c.save()
      c.translate(0, (1 - up) * SCREEN_H)
      rounded(c, 0, 0, SCREEN_W, SCREEN_H + 60, 44 * (1 - up) + 1)
      c.clip()
      nowPlaying(c, song, clamp((t - 2.6) / 30), 0, collected ? (t - 6.1) / 0.25 : 0)
      c.restore()
    }
    if (collected && t < 8.4) {
      const k = clamp((t - 6.1) / 0.9)
      if (k < 1) text(c, '+1', 259, 500 - 34 * out(k), 26, 700, `rgb(122 240 165 / ${1 - k})`, 'center')
      const drop = seg(t, 6.3, 6.8, out) * (1 - seg(t, 7.8, 8.2))
      c.save()
      c.globalAlpha = drop
      c.translate(0, mix(-40, 0, drop))
      c.shadowColor = 'rgb(0 0 0 / 0.35)'
      c.shadowBlur = 24
      rounded(c, 74, 64, 298, 56, 28)
      c.fillStyle = '#f4fbf6'
      c.fill()
      c.shadowColor = 'transparent'
      picture(c, cover(song, 300), 82, 72, 40, 20)
      text(c, 'Yours to keep', 134, 88, 15, 600, '#0b2a17')
      text(c, 'Added to your Garden', 134, 107, 13.5, 400, '#4b6355')
      c.restore()
    }
    finger(c, t, 0.4, 2.1, [[0.4, 370, 660], [1.65, PIN.x, PIN.y]])
    finger(c, t, 4.6, 6.8, [[4.6, 340, 690], [6, 259, 530]])
  },
}

/* ---- Garden: a new find lands at the front, then a look through the rest ---- */
const garden: LiveScreen = {
  length: 11,
  still: 2.4,
  draw(c, t, { library, song }) {
    c.fillStyle = '#000'
    c.fillRect(0, 0, SCREEN_W, SCREEN_H)
    const size = SCREEN_W / 3
    const all = [song, ...library.filter(a => a !== song)]
    const landed = seg(t, 0.9, 1.6, out) * (1 - seg(t, 10.5, 11))
    const reach = Math.ceil(all.length / 3) * size - 500
    const scroll = Math.max(0, reach) * seg(t, 2.8, 6.6) * (1 - seg(t, 7.8, 10.2))
    c.save()
    c.beginPath()
    c.rect(0, 276, SCREEN_W, SCREEN_H)
    c.clip()
    all.forEach((album, i) => {
      // Everything shifts along one place to make room for the new cover.
      const at = i === 0 ? 0 : i - 1 + landed
      const row = Math.floor(at), k = at - row
      const cell = (n: number) => [n % 3 * size, 277 + Math.floor(n / 3) * size] as const
      const [ax, ay] = cell(row), [bx, by] = cell(row + 1)
      const y = (by === ay ? ay : mix(ay, by, k)) - scroll
      if (y > SCREEN_H || y < 277 - size) return
      const grow = i === 0 ? landed : 1
      if (grow <= 0.02) return
      const s = (size - 1) * (i === 0 ? mix(1.5, 1, landed) : 1)
      c.globalAlpha = grow
      picture(c, cover(album, 300), mix(ax, bx, k) + (size - s) / 2, y + (size - s) / 2, s)
      c.globalAlpha = 1
    })
    const fade = c.createLinearGradient(0, 860, 0, SCREEN_H)
    fade.addColorStop(0, 'rgb(0 0 0 / 0)')
    fade.addColorStop(1, 'rgb(0 0 0 / 0.75)')
    c.fillStyle = fade
    c.fillRect(0, 860, SCREEN_W, 120)
    c.restore()
    part(c, 'garden', 0, 0, SCREEN_W, 276)
    for (const [x, w] of [[20, 333], [361, 64]] as const) {
      c.save()
      rounded(c, x, 884, w, 63, 31.5)
      c.clip()
      part(c, 'garden', x, 884, w, 63)
      c.restore()
    }
  },
}

/* ---- Feed: what people nearby are planting ---- */
interface Post { who: string; at: string; ago: string; face: [number, number]; lines: string[]; likes: number; song?: number; place?: string; photo?: boolean }
const POSTS: Post[] = [
  { who: 'Riya', at: '@torontomusiclover', ago: '1 hr ago', face: [16, 160], lines: ['Tonight\'s busker lineup by the water.', 'Go early, it fills up fast.'], likes: 37 },
  { who: 'Marcus', at: '@northyorkbeats', ago: '3 hrs ago', face: [16, 272], lines: ['left a song on the bench by the water', 'first person to find it pls tell me if it slaps'], likes: 45, photo: true },
  { who: 'Dee', at: '@scarboroughsounds', ago: '4 hrs ago', face: [16, 656], lines: ['this one got me through finals'], likes: 28, song: 3, place: 'planted a seed in Kensington Market' },
  { who: 'Riya', at: '@torontomusiclover', ago: '6 hrs ago', face: [16, 160], lines: ['for whoever is waiting on the 504 rn'], likes: 61, song: 9, place: 'planted a seed on King St W' },
  { who: 'Marcus', at: '@northyorkbeats', ago: '8 hrs ago', face: [16, 272], lines: ['walked 3 hrs today and collected 2 songs', 'and a sunburn. no regrets'], likes: 52 },
  { who: 'Dee', at: '@scarboroughsounds', ago: '9 hrs ago', face: [16, 656], lines: ['skip to the second verse. trust me'], likes: 33, song: 15, place: 'planted a seed in Trinity Bellwoods' },
  { who: 'Riya', at: '@torontomusiclover', ago: '1 day ago', face: [16, 160], lines: ['my dad used to play this every Sunday'], likes: 88, song: 27, place: 'planted a seed in High Park' },
]
const INK = '#0e130f', SOFT = '#7c857f'
function height(p: Post) { return 76 + p.lines.length * 20.5 + (p.place ? 20 : 0) + (p.song === undefined ? 0 : 64) + (p.photo ? 256 : 0) }
const feed: LiveScreen = {
  length: 14,
  still: 0,
  draw(c, t, { library }) {
    c.fillStyle = '#fff'
    c.fillRect(0, 0, SCREEN_W, SCREEN_H)
    const total = POSTS.reduce((s, p) => s + height(p), 0)
    // Flicks and rests, the way a thumb reads.
    const end = total - 740
    const scroll = end * (0.3 * seg(t, 1.2, 2.1, out) + 0.32 * seg(t, 5, 5.9, out) + 0.38 * seg(t, 8, 8.9, out)) * (1 - seg(t, 12, 13.4))
    let y = 151 - scroll
    POSTS.forEach((p, i) => {
      const h = height(p)
      if (y < SCREEN_H && y + h > 140) {
        c.save()
        c.beginPath()
        c.arc(36, y + 29, 20, 0, 7)
        c.clip()
        part(c, 'feed', p.face[0], p.face[1], 41, 41, 16, y + 9)
        c.restore()
        text(c, p.who, 67, y + 24, 16.5, 600, INK)
        const w = c.measureText(p.who).width
        text(c, `${p.at} · ${p.ago}`, 67 + w + 8, y + 24, 15.5, 400, SOFT, 'left', 290 - w)
        let line = y + 45
        if (p.place) { text(c, p.place, 67, line, 13.5, 400, SOFT); line += 20 }
        for (const s of p.lines) { text(c, s, 67, line, 15.5, 400, INK); line += 20.5 }
        if (p.photo) { part(c, 'feed', 66, 361, 366, 243, 66, line - 4); line += 256 }
        const album = p.song === undefined ? undefined : library[p.song % library.length]
        if (album) {
          rounded(c, 67, line - 6, 350, 54, 27)
          c.fillStyle = album.tint
          c.fill()
          picture(c, cover(album, 300), 74, line + 1, 40, 9)
          text(c, album.title, 125, line + 17, 15, 600, '#fff', 'left', 225)
          text(c, album.artist, 125, line + 35, 13.5, 400, 'rgb(255 255 255 / 0.75)', 'left', 225)
          c.beginPath()
          c.arc(391, line + 21, 17, 0, 7)
          c.fillStyle = 'rgb(255 255 255 / 0.22)'
          c.fill()
          c.beginPath()
          c.moveTo(386, line + 13)
          c.lineTo(399, line + 21)
          c.lineTo(386, line + 29)
          c.fillStyle = '#fff'
          c.fill()
          line += 64
        }
        part(c, 'feed', 60, 230, 340, 24, 60, line - 8)
        const liked = i === 2 && t > 3.9 && t < 13.2
        c.fillStyle = '#fff'
        c.fillRect(272, line - 8, 48, 24)
        if (liked) heart(c, 283, line + 4, 18 * (1 + 0.6 * pulse(t, 3.9, 0.4)), '#ff3b5c')
        else part(c, 'feed', 274, 230, 19, 24, 274, line - 8)
        text(c, String(p.likes + (liked ? 1 : 0)), 300, line + 9, 14, 400, liked ? '#ff3b5c' : SOFT)
        if (i === 2) likeAt = line + 4
        c.fillStyle = '#e6eae7'
        c.fillRect(0, y + h - 1, SCREEN_W, 1)
      }
      y += h
    })
    finger(c, t, 2.7, 4.6, [[2.7, 330, likeAt + 130], [3.85, 283, likeAt]])
    part(c, 'feed', 0, 0, SCREEN_W, 151)
    for (const [x, w] of [[20, 333], [361, 64]] as const) {
      c.save()
      c.shadowColor = 'rgb(0 0 0 / 0.18)'
      c.shadowBlur = 22
      rounded(c, x, 884, w, 63, 31.5)
      c.fillStyle = 'rgb(248 250 249 / 0.96)'
      c.fill()
      c.restore()
    }
    tabs(c)
  },
}
let likeAt = 700

/** The light tab bar, redrawn: the capture's has a photo baked in behind it. */
function tabs(c: Ctx) {
  const im = image(shot('feed'))
  if (!im) return
  const items = [['Explore', 68], ['Garden', 148], ['Feed', 227], ['Profile', 307]] as const
  rounded(c, 188, 888, 78, 55, 27)
  c.fillStyle = '#e4ebe6'
  c.fill()
  c.save()
  c.globalCompositeOperation = 'multiply'
  for (const [name, x] of items) {
    if (name === 'Feed') continue
    // Icons are black on near-white, so multiply leaves only the ink.
    c.filter = 'grayscale(1) contrast(3.2) brightness(1.5)'
    part(c, name === 'Explore' ? 'feed' : 'map', x - 15, 896, 30, 26)
    c.filter = 'none'
  }
  c.restore()
  c.save()
  rounded(c, 216, 898, 22, 17, 4)
  c.fillStyle = '#1f9d4d'
  c.fill()
  rounded(c, 221, 903, 12, 2.4, 1)
  c.fillStyle = '#e4ebe6'
  c.fill()
  rounded(c, 221, 908, 12, 2.4, 1)
  c.fill()
  c.restore()
  for (const [name, x] of items) text(c, name, x, 934.5, 10.5, 600, name === 'Feed' ? '#1f9d4d' : INK, 'center')
  c.strokeStyle = INK
  c.lineWidth = 2.6
  c.lineCap = 'round'
  c.beginPath()
  c.moveTo(393, 905.5); c.lineTo(393, 925.5)
  c.moveTo(383, 915.5); c.lineTo(403, 915.5)
  c.stroke()
}

/* ---- Quests: claim two, watch the bar fill, reach level 24 ---- */
const PANEL = '#131215'
const quests: LiveScreen = {
  length: 11,
  still: 7,
  draw(c, t) {
    full(c, 'quests')
    const first = seg(t, 1.7, 2.4), second = seg(t, 4.1, 4.9)
    const xp = 600 + 20 * first + 40 * second
    const up = xp >= 650
    const into = up ? xp - 650 : xp
    const need = up ? 675 : 650
    const k = into / need

    c.fillStyle = PANEL
    c.fillRect(16, 272, 414, 64)
    text(c, `${Math.round(into)} / ${need} XP`, 22.5, 299, 19, 600)
    text(c, `${Math.round(need - into)} XP to Level ${up ? 25 : 24}`, 423, 299, 14, 400, '#8b8b90', 'right')
    rounded(c, 22, 313, 401, 18, 9)
    c.fillStyle = '#2c2c2e'
    c.fill()
    rounded(c, 22, 313, Math.max(18, 401 * k), 18, 9)
    c.fillStyle = GREEN
    c.fill()
    rounded(c, 28, 316, Math.max(6, 401 * k - 12), 4, 2)
    c.fillStyle = 'rgb(255 255 255 / 0.35)'
    c.fill()
    if (up) {
      c.fillStyle = PANEL
      c.fillRect(170, 164, 100, 66)
      text(c, '24', 173, 222, 68, 700)
    }
    // Claimed rows trade their button for a tick.
    const claim = (y: number, at: number, reward: string) => {
      if (t < at) {
        const p = pulse(t, at - 0.15, 0.3)
        if (p > 0) { rounded(c, 347, y - 18.5, 76, 37, 18.5); c.fillStyle = `rgb(0 0 0 / ${0.3 * p})`; c.fill() }
        return
      }
      c.fillStyle = PANEL
      c.fillRect(340, y - 22, 92, 44)
      c.fillRect(84, y + 1, 180, 24)
      text(c, 'Claimed', 86.5, y + 18, 14, 400, '#8b8b90')
      const pop = out((t - at) / 0.35)
      c.beginPath()
      c.arc(405, y, 15 * pop, 0, 7)
      c.fillStyle = 'rgb(64 219 105 / 0.18)'
      c.fill()
      tick(c, 405, y, 14 * pop, GREEN)
      const f = clamp((t - at) / 1)
      if (f < 1) text(c, reward, 385, y - 18 - 46 * out(f), 22, 700, `rgb(64 219 105 / ${1 - f})`, 'center')
    }
    claim(504, 1.6, '+20 XP')
    claim(933, 4, '+40 XP')

    const show = seg(t, 5.1, 5.6, out) * (1 - seg(t, 9.4, 9.9))
    if (show > 0) {
      c.fillStyle = `rgb(4 18 10 / ${0.9 * show})`
      c.fillRect(0, 0, SCREEN_W, SCREEN_H)
      c.save()
      c.globalAlpha = show
      const glow = c.createRadialGradient(223, 410, 10, 223, 410, 300)
      glow.addColorStop(0, 'rgb(77 219 128 / 0.55)')
      glow.addColorStop(1, 'rgb(77 219 128 / 0)')
      c.fillStyle = glow
      c.fillRect(0, 100, SCREEN_W, 640)
      // Petals drift down from the badge.
      for (let i = 0; i < 34; i++) {
        const a = i * 2.399, life = clamp((t - 5.3 - (i % 5) * 0.05) / 3.2)
        if (life <= 0 || life >= 1) continue
        const d = 60 + (150 + (i * 37) % 110) * out(life)
        c.save()
        c.translate(223 + Math.cos(a) * d, 400 + Math.sin(a) * d + 170 * life * life)
        c.rotate(a + t * 2)
        c.globalAlpha = show * (1 - life)
        c.fillStyle = ['#4ddb80', '#ffc94d', '#ff9ec4', '#fff'][i % 4]!
        rounded(c, -5, -3, 10, 6, 3)
        c.fill()
        c.restore()
      }
      const badge = image('/images/app/badges/bloom.svg')
      const s = 210 * mix(0.4, 1, seg(t, 5.2, 5.75, out)) * (1 + 0.05 * pulse(t, 5.75, 0.4))
      if (badge) c.drawImage(badge, 223 - s / 2, 400 - s / 2, s, s)
      text(c, 'LEVEL UP', 223, 566, 16, 700, '#7af0a5', 'center')
      text(c, 'Level 24', 223, 622, 52, 700, '#fff', 'center')
      text(c, 'Bloom · next badge at level 30', 223, 656, 16, 400, 'rgb(255 255 255 / 0.7)', 'center')
      c.restore()
    }
    finger(c, t, 0.5, 2.4, [[0.5, 300, 700], [1.55, 385, 504]])
    finger(c, t, 2.8, 4.8, [[2.8, 300, 720], [3.95, 385, 933]])
  },
}

/* ---- App Store: Meadow's page, one tap on Get ---- */
const BLUE = '#007aff'
/** The light status bar and the Dynamic Island, for screens with no capture under them. */
function statusBar(c: Ctx) {
  text(c, '9:41', 62, 41, 18.5, 600, '#000', 'center')
  c.fillStyle = '#000'
  rounded(c, 154, 13, 138, 40, 20)
  c.fill()
  for (let i = 0; i < 4; i++) { rounded(c, 330 + i * 5.6, 37 - i * 2.8, 3.8, 4 + i * 2.8, 1); c.fill() }
  c.strokeStyle = '#000'
  c.lineCap = 'butt'
  c.lineWidth = 3
  for (const r of [5.5, 10.5]) { c.beginPath(); c.arc(367, 41, r + 1.5, -Math.PI * 0.75, -Math.PI * 0.25); c.stroke() }
  c.beginPath(); c.moveTo(367, 42); c.arc(367, 42, 3.6, -Math.PI * 0.75, -Math.PI * 0.25); c.fill()
  rounded(c, 384.5, 28.5, 27, 13, 4)
  c.lineWidth = 1.2
  c.strokeStyle = 'rgb(0 0 0 / 0.4)'
  c.stroke()
  rounded(c, 386.5, 30.5, 23, 9, 2.4)
  c.fill()
  rounded(c, 413, 33, 1.8, 4.5, 0.9)
  c.fill()
}
const store: LiveScreen = {
  length: 9,
  still: 0,
  draw(c, t) {
    c.fillStyle = '#fff'
    c.fillRect(0, 0, SCREEN_W, SCREEN_H)
    statusBar(c)
    c.strokeStyle = BLUE
    c.lineWidth = 3.2
    c.lineCap = c.lineJoin = 'round'
    c.beginPath()
    c.moveTo(32, 88); c.lineTo(23, 98); c.lineTo(32, 108)
    c.stroke()
    text(c, 'Search', 42, 104, 19, 400, BLUE)

    const icon = image('/images/site/screens/icon.png')
    c.save()
    rounded(c, 22, 138, 132, 132, 30)
    c.fillStyle = '#eef3ef'
    c.fill()
    if (icon) { c.clip(); c.drawImage(icon, 22, 138, 132, 132) }
    c.restore()
    text(c, 'Meadow', 174, 170, 27, 700, '#000')
    text(c, 'Free on iPhone', 174, 196, 17, 400, '#8a8a8e')

    // Get, a ring that fills, then Open.
    const wait = seg(t, 2, 2.25), done = seg(t, 5, 5.25)
    const ring = wait * (1 - done)
    const w = mix(mix(86, 34, wait), 98, done)
    if (ring > 0.5) {
      c.beginPath()
      c.arc(191, 249, 15, 0, 7)
      c.strokeStyle = '#dfe3e0'
      c.lineWidth = 3.5
      c.stroke()
      c.beginPath()
      c.arc(191, 249, 15, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * seg(t, 2.4, 4.9))
      c.strokeStyle = BLUE
      c.stroke()
    }
    else {
      const p = Math.max(pulse(t, 1.7, 0.3), pulse(t, 6.5, 0.3))
      rounded(c, 174, 232, w, 34, 17)
      c.fillStyle = BLUE
      c.globalAlpha = 1 - 0.35 * p
      c.fill()
      c.globalAlpha = 1
      text(c, done > 0 ? 'Open' : 'Get', 174 + w / 2, 255, 17, 700, '#fff', 'center')
    }

    c.fillStyle = '#e5e5ea'
    c.fillRect(22, 298, 402, 1)
    text(c, 'Preview', 22, 342, 23, 700, '#000')
    const slide = 150 * seg(t, 3, 4.2) * (1 - seg(t, 7.8, 8.8))
    ;([['Plant songs', 'in real places', 'map'], ['Hear what', 'locals left', 'feed'], ['Keep what', 'you find', 'garden']] as const).forEach(([a, b, name], i) => {
      const x = 22 + i * 262 - slide
      c.save()
      rounded(c, x, 366, 248, 538, 26)
      c.clip()
      const g = c.createLinearGradient(0, 366, 0, 904)
      g.addColorStop(0, '#4ddb80')
      g.addColorStop(0.55, '#0f9e45')
      g.addColorStop(1, '#054d21')
      c.fillStyle = g
      c.fillRect(x, 366, 248, 538)
      text(c, a, x + 124, 412, 25, 800, '#00421d', 'center')
      text(c, b, x + 124, 442, 25, 800, '#fff', 'center')
      rounded(c, x + 25, 470, 198, 460, 28)
      c.fillStyle = '#111'
      c.fill()
      rounded(c, x + 30, 475, 188, 460, 24)
      c.clip()
      const im = image(shot(name))
      if (im) c.drawImage(im, x + 30, 475, 188, 188 * SCREEN_H / SCREEN_W)
      c.restore()
    })
    finger(c, t, 0.7, 2.3, [[0.7, 330, 560], [1.8, 217, 249]])
    finger(c, t, 5.4, 7.1, [[5.4, 330, 520], [6.6, 223, 249]])
  },
}

/* ---- Welcome: the app's own first screen (OnboardingHeroView.swift) ----
 * Shown at "Make your account" on /download. It must match the released app, so
 * when the app's welcome screen changes, redraw this loop and replace
 * public/images/site/screens/welcome.jpg. Nothing else depends on either. */
const welcome: LiveScreen = {
  length: 7,
  still: 0,
  draw(c, t) {
    const back = image('/images/site/screens/welcome.jpg')
    c.fillStyle = '#0b8a2c'
    c.fillRect(0, 0, SCREEN_W, SCREEN_H)
    if (back) c.drawImage(back, 0, 0, SCREEN_W, SCREEN_H)
    statusBar(c)
    c.save()
    c.shadowColor = 'rgb(0 0 0 / 0.28)'
    c.shadowBlur = 30
    text(c, 'Every song', 223, 392, 61, 700, '#fff', 'center')
    text(c, 'has a place.', 223, 460, 61, 700, '#fff', 'center')
    text(c, 'Real people plant songs across the', 223, 502, 19, 400, '#fff', 'center')
    text(c, 'city. You have to walk to them.', 223, 527, 19, 400, '#fff', 'center')
    text(c, 'That\'s it.', 223, 552, 19, 400, '#fff', 'center')
    c.restore()

    const row = (y: number, label: string, dark: boolean, press: number) => {
      c.save()
      c.translate(223, y + 31)
      c.scale(1 - 0.03 * press, 1 - 0.03 * press)
      rounded(c, -192, -31, 384, 62, 22)
      c.fillStyle = dark ? '#000' : '#fff'
      c.fill()
      text(c, label, dark ? 0 : 13, 6.5, 19, 600, dark ? '#fff' : '#000', 'center')
      if (!dark) {
        c.beginPath()
        c.moveTo(-92, -8); c.lineTo(-78, 0); c.lineTo(-92, 8)
        c.fillStyle = '#000'
        c.fill()
      }
      c.restore()
    }
    row(706, 'Take a quick tour', false, 0)
    row(781, 'Continue with Apple', true, pulse(t, 1.9, 0.35))
    text(c, 'By continuing, you agree to the Terms', 223, 868, 13, 400, 'rgb(255 255 255 / 0.8)', 'center')
    text(c, 'Already have an account?', 189, 917, 18, 400, 'rgb(255 255 255 / 0.92)', 'center')
    text(c, 'Log in', 333, 917, 18, 700, '#fff', 'center')

    // Signed in: a tick over the field, then round again.
    const up = seg(t, 2.6, 3.1, out) * (1 - seg(t, 5.9, 6.5))
    if (up > 0) {
      c.save()
      c.globalAlpha = up
      if (back) c.drawImage(back, 0, 0, SCREEN_W, SCREEN_H)
      else c.fillRect(0, 0, SCREEN_W, SCREEN_H)
      const pop = out((t - 2.8) / 0.5)
      c.beginPath()
      c.arc(223, 430, 58 * pop, 0, 7)
      c.fillStyle = '#fff'
      c.fill()
      tick(c, 223, 430, 50 * pop, '#0a9c41')
      text(c, 'You\'re in', 223, 548, 44, 700, '#fff', 'center')
      c.restore()
      statusBar(c)
    }
    finger(c, t, 0.7, 2.5, [[0.7, 330, 620], [2, 250, 812]])
  },
}

export const SCREENS: Record<ScreenName, LiveScreen> = { map, playing, garden, feed, quests, store, welcome }

/** Everything a screen needs before its first frame. Covers may arrive later. */
export async function prepare(name: ScreenName, state: ScreenState) {
  const need: Record<ScreenName, string[]> = {
    map: [shot('map'), shot('playing-plate'), cover(state.song), cover(state.song, 300)],
    playing: [shot('playing-plate'), cover(state.song)],
    garden: [shot('garden')],
    feed: [shot('feed'), shot('map')],
    quests: [shot('quests'), '/images/app/badges/bloom.svg'],
    store: ['/images/site/screens/icon.png', shot('map'), shot('feed'), shot('garden')],
    welcome: ['/images/site/screens/welcome.jpg'],
  }
  if (name === 'garden' || name === 'feed') for (const a of state.library) image(cover(a, 300))
  await load(...need[name])
}
