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
 * `HERO_SKY_DEFAULT` is what visitors see. The others stay switchable in
 * development only (the switcher in DiscoveryHero.vue).
 */
export interface HeroSky {
  id: 'noon' | 'electric' | 'golden' | 'meadow'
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
  { id: 'electric', name: 'Electric blue', zenith: [0.0, 0.18, 0.92], horizon: [0.30, 0.74, 1.0], haze: [0.92, 0.97, 1.0], sun: [-0.8, 0.85], rainbow: 0.75, cover: 0.48, warm: 0, doubleRainbow: 1, grass: 0 },
  { id: 'golden', name: 'Golden hour', zenith: [0.06, 0.20, 0.62], horizon: [1.0, 0.70, 0.55], haze: [1.0, 0.86, 0.70], sun: [-0.95, 0.15], rainbow: 0.28, cover: 0.55, warm: 1, doubleRainbow: 0, grass: 0 },
  { id: 'meadow', name: 'Meadow green', zenith: [0.02, 0.36, 0.90], horizon: [0.66, 0.90, 1.0], haze: [1.0, 1.0, 0.96], sun: [0.2, 0.95], rainbow: 0.40, cover: 0.58, warm: 0, doubleRainbow: 0, grass: 1 },
]

export const HERO_SKY_DEFAULT: HeroSky['id'] = 'electric'
