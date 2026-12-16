/**
 * The hero's fisheye skies, after the SpeakSilq hero: zenith in the middle,
 * horizon wrapping the edges, a rainbow arc, sun flare, cumulus banked at the
 * rim. Drawn by HeroSky.vue's shader; each has a still render in
 * public/images/sky/ for first paint and for anyone who gets no WebGL or asked
 * for less motion.
 *
 * Every sky ends in white mist at the bottom, because the section under the
 * hero is white: a green or blue ground band read as a stripe there.
 *
 * Rainbow noon and Golden hour, one picked at random per load (below).
 */
export interface HeroSky {
  id: 'noon' | 'golden'
  name: string
  zenith: [number, number, number]
  horizon: [number, number, number]
  haze: [number, number, number]
  /** Sun position, -1 to 1 across and 0 to 1 up the frame. */
  sun: [number, number]
  rainbow: number
  /** Cloud threshold: higher is fewer clouds. */
  cover: number
  /** 0 cool light, 1 warm golden-hour light. */
  warm: number
  doubleRainbow: number
  /** A thin ring of grass above the white mist; 0 for none. */
  grass: number
}

export const HERO_SKIES: HeroSky[] = [
  { id: 'noon', name: 'Rainbow noon', zenith: [0.03, 0.30, 0.86], horizon: [0.62, 0.86, 1.0], haze: [1.0, 0.98, 0.94], sun: [0.78, 0.82], rainbow: 0.55, cover: 0.52, warm: 0, doubleRainbow: 0, grass: 0 },
  { id: 'golden', name: 'Golden hour', zenith: [0.06, 0.20, 0.62], horizon: [1.0, 0.70, 0.55], haze: [1.0, 0.86, 0.70], sun: [-0.95, 0.15], rainbow: 0.28, cover: 0.55, warm: 1, doubleRainbow: 0, grass: 0 },
]

/**
 * Every page load shows the noon sky (it used to be a random pick of the
 * two; golden stays defined in case it returns). The choice is made by an
 * inline script in the page head (pages/index.vue) before first paint and
 * stored as <html data-sky>, so the still that CSS shows and the live shader
 * agree and nothing swaps after load. Without JavaScript it is noon.
 */
export const HERO_SKY_FALLBACK: HeroSky['id'] = 'noon'
// Owner's choice (2026-12-16): always the bright blue noon sky, no random pick.
export const HERO_SKY_PICK_SCRIPT = "document.documentElement.dataset.sky='noon'"
