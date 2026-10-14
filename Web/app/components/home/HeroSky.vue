<script setup lang="ts">
import { HERO_SKIES, HERO_SKY_FALLBACK, type HeroSky } from '~/data/heroSkies'

/**
 * The hero's fisheye sky, drawn live in WebGL (see app/data/heroSkies.ts).
 *
 * First paint is the sky's still WebP, so the largest thing in the hero never
 * waits on a shader. After the page's load event the canvas takes over and
 * fades in once it has drawn a frame. It stays the still for reduced motion,
 * without WebGL, and while the hero is off screen the loop stops.
 *
 * The shader runs at 30 fps and at most 1.25x device pixels: the sky is soft
 * and nothing in it needs more, and it is the one thing on the page that
 * redraws continuously.
 */
const props = defineProps<{ paused?: boolean }>()
/*
 * Which sky this load shows: set on <html data-sky> by the head script in
 * pages/index.vue. A client-side visit to the home page from another page
 * never ran that script, so pick one here in that case.
 */
const skyId = ref<HeroSky['id']>(HERO_SKY_FALLBACK)
const current = computed(() => HERO_SKIES.find(s => s.id === skyId.value) ?? HERO_SKIES[0]!)

const FRAG = `
precision highp float;
uniform vec2 res; uniform float t;
uniform vec3 zen, hor, haze; uniform vec2 sunP;
uniform float rain, cover, warm, dbl, grass;
float h(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p){ vec2 i = floor(p), f = fract(p); f = f*f*(3.-2.*f);
  return mix(mix(h(i), h(i+vec2(1,0)), f.x), mix(h(i+vec2(0,1)), h(i+vec2(1,1)), f.x), f.y); }
float fbm(vec2 p){ float v = 0., a = .5; for (int i = 0; i < 6; i++) { v += a*n(p); p = p*2.03 + 7.1; a *= .5; } return v; }
vec3 hue(float x){ return clamp(abs(mod(x*6.+vec3(0,4,2),6.)-3.)-1., 0., 1.); }
void main(){
  vec2 uv = (gl_FragCoord.xy - .5*res) / res.y;
  vec2 p = uv * 1.02;
  float r = length(p);
  float th = clamp(r, 0., 1.15) * 1.5708;
  vec3 dir = vec3(sin(th) * p.x / max(r, 1e-4), cos(th), sin(th) * p.y / max(r, 1e-4));
  float elev = max(dir.y, 0.);
  vec3 col = mix(hor, zen, pow(elev, .55));
  col = mix(col, haze, smoothstep(.25, 0., elev) * .85);
  vec2 s = sunP * vec2(.95 * res.x / res.y, .55);
  float ds = length(uv - s * .5);
  col += vec3(1., .96, .86) * (exp(-ds * 9.) * .9 + exp(-ds * 40.) * 1.2) * (1. + warm * .4) * mix(vec3(1), vec3(1., .75, .5), warm);
  for (int k = 1; k < 4; k++) { vec2 g = -s * .5 * (.35 + .4 * float(k)); float dg = length(uv - g);
    col += hue(float(k) * .23 + .1) * .10 * smoothstep(.06 + .03 * float(k), 0., dg); }
  vec2 rc = vec2(0., -1.25); float rd = length(uv - rc);
  float band = (rd - 1.62) / .085;
  float ra = smoothstep(1., .35, abs(band)) * rain * smoothstep(-.2, .2, uv.y);
  col = mix(col, mix(hue(.78 - (band * .5 + .5) * .78), vec3(1.), .25), ra * .42);
  if (dbl > .5) { float b2 = (rd - 1.80) / .06; col = mix(col, mix(hue((b2 * .5 + .5) * .78), vec3(1.), .3), smoothstep(1., .5, abs(b2)) * rain * .22 * smoothstep(-.2, .2, uv.y)); }
  vec2 cp = dir.xz / max(dir.y, .22) * .55 + vec2(t * .012, t * .004);
  float c = fbm(cp * 2.2);
  float rim = smoothstep(.15, .95, r);
  float dens = smoothstep(cover, cover + .28, c + rim * .22) * smoothstep(.02, .3, elev);
  float lit = fbm(cp * 2.2 + normalize(s + 1e-3) * .12);
  vec3 cloud = mix(mix(vec3(.62, .70, .84), vec3(.86, .66, .66), warm * .6), mix(vec3(1.), vec3(1., .92, .82), warm), smoothstep(.35, .75, c - lit + .55));
  col = mix(col, cloud, dens * .92);
  // A thin ring of grass for the meadow sky, then white mist into the page.
  float gr = smoothstep(-.22, -.33, uv.y) * grass;
  col = mix(col, vec3(.30, .62, .26) * (.8 + .4 * fbm(uv * vec2(14., 4.) + 3.)), gr * .8);
  float mist = smoothstep(-.26, -.5, uv.y + .04 * (fbm(uv * vec2(5., 2.) + t * .02) - .5));
  col = mix(col, vec3(1.), mist);
  col *= 1. - .12 * smoothstep(.7, 1.3, length(uv * vec2(.9, 1.4))) * (1. - mist);
  gl_FragColor = vec4(pow(clamp(col, 0., 1.), vec3(.95)), 1.);
}`
const VERT = 'attribute vec2 a; void main(){ gl_Position = vec4(a, 0., 1.); }'

const canvas = ref<HTMLCanvasElement>()
const live = ref(false)
let gl: WebGLRenderingContext | null = null
let uniforms: Record<string, WebGLUniformLocation | null> = {}
let frame = 0
let last = 0
let elapsed = 0
let visible = true
let observer: IntersectionObserver | undefined

function setSky() {
  if (!gl) return
  const s = current.value
  gl.uniform3fv(uniforms.zen!, s.zenith); gl.uniform3fv(uniforms.hor!, s.horizon); gl.uniform3fv(uniforms.haze!, s.haze)
  gl.uniform2fv(uniforms.sunP!, s.sun); gl.uniform1f(uniforms.rain!, s.rainbow); gl.uniform1f(uniforms.cover!, s.cover)
  gl.uniform1f(uniforms.warm!, s.warm); gl.uniform1f(uniforms.dbl!, s.doubleRainbow); gl.uniform1f(uniforms.grass!, s.grass)
}

function draw() {
  if (!gl || !canvas.value) return
  const scale = Math.min(window.devicePixelRatio || 1, 1.25)
  const w = Math.round(canvas.value.clientWidth * scale), h = Math.round(canvas.value.clientHeight * scale)
  if (canvas.value.width !== w || canvas.value.height !== h) { canvas.value.width = w; canvas.value.height = h; gl.viewport(0, 0, w, h) }
  gl.uniform2f(uniforms.res!, w, h); gl.uniform1f(uniforms.t!, elapsed)
  gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4)
}

function tick(now: number) {
  frame = requestAnimationFrame(tick)
  if (!visible || props.paused || now - last < 1000 / 30) { if (props.paused) last = now; return }
  elapsed += Math.min(now - last, 100) / 1000
  last = now
  draw()
  live.value = true
}

function start() {
  if (!canvas.value || window.matchMedia('(prefers-reduced-motion: reduce)').matches) return
  gl = canvas.value.getContext('webgl', { antialias: false, alpha: false, powerPreference: 'low-power' })
  if (!gl) return
  const compile = (type: number, src: string) => { const s = gl!.createShader(type)!; gl!.shaderSource(s, src); gl!.compileShader(s); return s }
  const program = gl.createProgram()!
  gl.attachShader(program, compile(gl.VERTEX_SHADER, VERT)); gl.attachShader(program, compile(gl.FRAGMENT_SHADER, FRAG))
  gl.linkProgram(program)
  if (!gl.getProgramParameter(program, gl.LINK_STATUS)) { gl = null; return }
  gl.useProgram(program)
  gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer())
  gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 1, -1, -1, 1, 1, 1]), gl.STATIC_DRAW)
  const loc = gl.getAttribLocation(program, 'a'); gl.enableVertexAttribArray(loc); gl.vertexAttribPointer(loc, 2, gl.FLOAT, false, 0, 0)
  for (const name of ['res', 't', 'zen', 'hor', 'haze', 'sunP', 'rain', 'cover', 'warm', 'dbl', 'grass']) uniforms[name] = gl.getUniformLocation(program, name)
  setSky()
  observer = new IntersectionObserver(([entry]) => { visible = entry?.isIntersecting ?? true })
  observer.observe(canvas.value)
  frame = requestAnimationFrame(tick)
}

onMounted(() => {
  const root = document.documentElement
  if (root.dataset.sky !== 'noon' && root.dataset.sky !== 'golden') root.dataset.sky = Math.random() < 0.5 ? 'noon' : 'golden'
  skyId.value = root.dataset.sky as HeroSky['id']
  if (document.readyState === 'complete') start()
  else window.addEventListener('load', start, { once: true })
})
onBeforeUnmount(() => { cancelAnimationFrame(frame); observer?.disconnect(); window.removeEventListener('load', start) })
</script>

<template>
  <div class="hero-sky" aria-hidden="true">
    <!-- The still is a CSS background chosen by <html data-sky>, so only the
         picked sky is downloaded and it is right from the first paint. -->
    <div class="sky-still" />
    <canvas ref="canvas" class="sky-live" :class="{ live }" />
  </div>
</template>

<style scoped>
.hero-sky { position: absolute; inset: 0; background: #2f7fe0; }
.sky-still, .sky-live { position: absolute; inset: 0; width: 100%; height: 100%; display: block; }

.sky-live { opacity: 0; transition: opacity 600ms ease; }
.sky-live.live { opacity: 1; }
</style>

<style>
/* Unscoped: these key off <html data-sky>, which scoped CSS cannot reach. */
.hero-sky .sky-still { background: center bottom / cover no-repeat url('/images/sky/noon-1920.webp'); }
html[data-sky='golden'] .hero-sky .sky-still { background-image: url('/images/sky/golden-1920.webp'); }
@media (max-width: 600px) {
  .hero-sky .sky-still { background-image: url('/images/sky/noon-800.webp'); }
  html[data-sky='golden'] .hero-sky .sky-still { background-image: url('/images/sky/golden-800.webp'); }
}
</style>
