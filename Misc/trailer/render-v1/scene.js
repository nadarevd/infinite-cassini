// Meadow trailer: deterministic frame-by-frame Three.js scene.
// window.renderFrame(i) renders frame i (t = i/60) synchronously.
// window.prepareFrame(i) (async) preloads clip frames needed for frame i.
import * as THREE from 'three';
import { RoomEnvironment } from 'three/addons/environments/RoomEnvironment.js';
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js';

const W = 1920, H = 1080, FPS = 60, BEAT = 0.625;

// ---------------------------------------------------------------- utils
function mulberry32(a) {
  return function () {
    a |= 0; a = (a + 0x6D2B79F5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}
const clamp01 = (x) => Math.min(1, Math.max(0, x));
const lerp = (a, b, u) => a + (b - a) * u;
const prog = (t, a, b) => clamp01((t - a) / (b - a));
const smooth = (x) => { x = clamp01(x); return x * x * (3 - 2 * x); };
const easeOutExpo = (x) => (x >= 1 ? 1 : 1 - Math.pow(2, -10 * clamp01(x)));
const easeOutCubic = (x) => 1 - Math.pow(1 - clamp01(x), 3);
const easeInCubic = (x) => Math.pow(clamp01(x), 3);
const easeInOutCubic = (x) => { x = clamp01(x); return x < 0.5 ? 4 * x * x * x : 1 - Math.pow(-2 * x + 2, 3) / 2; };
const easeOutBack = (x, s = 1.9) => { x = clamp01(x); const c3 = s + 1; return 1 + c3 * Math.pow(x - 1, 3) + s * Math.pow(x - 1, 2); };
const spring = (x, k = 7, f = 11) => { if (x <= 0) return 0; return 1 - Math.exp(-k * x) * Math.cos(f * x); };
const C = (h) => new THREE.Color(h);

// ---------------------------------------------------------------- renderer
const canvas = document.getElementById('c');
const renderer = new THREE.WebGLRenderer({ canvas, antialias: true, preserveDrawingBuffer: true, powerPreference: 'high-performance' });
renderer.setPixelRatio(1);
renderer.setSize(W, H, false);
renderer.outputColorSpace = THREE.SRGBColorSpace;
renderer.toneMapping = THREE.NeutralToneMapping;
renderer.toneMappingExposure = 1.0;

const scene = new THREE.Scene();
const FOG_COLOR = C('#f1e2c0');
scene.fog = new THREE.FogExp2(FOG_COLOR, 0.0105);
const camera = new THREE.PerspectiveCamera(38, W / H, 0.03, 900);

const pmrem = new THREE.PMREMGenerator(renderer);
const envTex = pmrem.fromScene(new RoomEnvironment(), 0.04).texture;
scene.environment = envTex;

const SUN_DIR = new THREE.Vector3(-0.35, 0.16, -1).normalize();
const hemi = new THREE.HemisphereLight(C('#d8ecff'), C('#5f8a45'), 1.1);
scene.add(hemi);
const sun = new THREE.DirectionalLight(C('#fff1d6'), 2.4);
sun.position.copy(SUN_DIR).multiplyScalar(50);
scene.add(sun);
const fill = new THREE.DirectionalLight(C('#ffffff'), 0.9);
fill.position.set(3, 4, 6);
scene.add(fill);

// ---------------------------------------------------------------- terrain
function groundH(x, z) {
  const near = 0.16 * Math.sin(x * 0.33 + 1.0) * Math.cos(z * 0.29) + 0.07 * Math.sin(x * 0.8 + z * 0.55);
  const d = Math.hypot(x, z + 6);
  const w = smooth((d - 26) / 110);
  const far = 3.0 * Math.sin(x * 0.045 + 0.5) * Math.cos(z * 0.04) + 2.2 * Math.sin(x * 0.09 + z * 0.06 + 2.0)
            + 1.4 * Math.sin(x * 0.021 - z * 0.033) + 0.8 * Math.sin(x * 0.17 - z * 0.13);
  return near + w * (far * 1.7 + 5.5);
}
const P0 = groundH(0, 0);

{
  const g = new THREE.PlaneGeometry(900, 900, 360, 360);
  g.rotateX(-Math.PI / 2);
  const pos = g.attributes.position;
  const col = new Float32Array(pos.count * 3);
  const cA = C('#2a7a3e'), cB = C('#3f9f55'), cFar = C('#7fae62'), tmp = new THREE.Color();
  for (let i = 0; i < pos.count; i++) {
    const x = pos.getX(i), z = pos.getZ(i);
    const y = groundH(x, z);
    pos.setY(i, y);
    const n = 0.5 + 0.5 * Math.sin(x * 0.21 + z * 0.17) * Math.cos(x * 0.07 - z * 0.11);
    tmp.copy(cA).lerp(cB, n);
    const d = Math.hypot(x, z);
    tmp.lerp(cFar, smooth((d - 30) / 180) * 0.6);
    col[i * 3] = tmp.r; col[i * 3 + 1] = tmp.g; col[i * 3 + 2] = tmp.b;
  }
  g.setAttribute('color', new THREE.BufferAttribute(col, 3));
  g.computeVertexNormals();
  const m = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.95, metalness: 0, envMapIntensity: 0.25 });
  scene.add(new THREE.Mesh(g, m));
}

// ---------------------------------------------------------------- sky
const skyMat = new THREE.ShaderMaterial({
  side: THREE.BackSide, depthWrite: false, fog: false,
  uniforms: {
    uSun: { value: SUN_DIR }, uTime: { value: 0 },
    cHorizon: { value: C('#f6d58a') }, cMid: { value: C('#cfe3ee') }, cZenith: { value: C('#6aace2') }, cSun: { value: C('#fff4d8') }, cWarm: { value: C('#f0c86b') },
  },
  vertexShader: `varying vec3 vDir; void main(){ vDir = normalize(position); vec4 p = projectionMatrix * modelViewMatrix * vec4(position,1.0); gl_Position = p.xyww; }`,
  fragmentShader: `
    uniform vec3 uSun, cHorizon, cMid, cZenith, cSun, cWarm; uniform float uTime; varying vec3 vDir;
    float hash(vec2 p){ return fract(sin(dot(p, vec2(127.1,311.7)))*43758.5453); }
    float noise(vec2 p){ vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
      return mix(mix(hash(i),hash(i+vec2(1,0)),f.x), mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x), f.y); }
    float fbm(vec2 p){ float v=0.0, a=0.5; for(int i=0;i<5;i++){ v+=a*noise(p); p*=2.03; a*=0.5; } return v; }
    void main(){
      vec3 d = normalize(vDir);
      float h = clamp(d.y, -0.2, 1.0);
      vec3 col = mix(cHorizon, cMid, smoothstep(0.0, 0.22, h));
      col = mix(col, cZenith, smoothstep(0.18, 0.75, h));
      float s = max(dot(d, uSun), 0.0);
      col += cWarm * pow(s, 6.0) * 0.45;
      col += cSun * pow(s, 60.0) * 0.9;
      col += cSun * smoothstep(0.9985, 0.9995, s) * 1.2;
      // soft wispy clouds
      vec2 uv = d.xz / max(d.y + 0.08, 0.02) * 1.3 + vec2(uTime*0.01, 0.0);
      float cl = smoothstep(0.52, 0.85, fbm(uv * 0.7));
      col = mix(col, vec3(1.0, 0.98, 0.94), cl * 0.45 * smoothstep(0.03, 0.25, h));
      gl_FragColor = vec4(col, 1.0);
      #include <tonemapping_fragment>
      #include <colorspace_fragment>
    }`,
});
const sky = new THREE.Mesh(new THREE.SphereGeometry(800, 64, 32), skyMat);
sky.renderOrder = -1;
scene.add(sky);

// ---------------------------------------------------------------- grass
function makeBladeGeo() {
  const segs = 5, pos = [], idx = [];
  for (let i = 0; i <= segs; i++) {
    const y = i / segs;
    const w = 0.5 * Math.pow(1 - y, 0.9);
    if (i < segs) { pos.push(-w, y, 0, w, y, 0); } else { pos.push(0, 1, 0); }
  }
  for (let i = 0; i < segs - 1; i++) { const a = i * 2; idx.push(a, a + 1, a + 2, a + 1, a + 3, a + 2); }
  const a = (segs - 1) * 2; idx.push(a, a + 1, a + 2);
  const g = new THREE.InstancedBufferGeometry();
  g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  g.setIndex(idx);
  return g;
}
const WIND_GLSL = `
  uniform float uTime;
  vec2 wind(vec3 wp){
    float g = sin(uTime*0.9 + wp.x*0.12 + wp.z*0.08);
    float w = sin(uTime*1.8 + wp.x*0.45 + wp.z*0.3)*0.5 + sin(uTime*3.1 + wp.x*1.2 - wp.z*0.8)*0.22 + g*0.35;
    return vec2(w*0.13 + 0.05, w*0.05 + 0.02);
  }`;
const grassMat = new THREE.ShaderMaterial({
  side: THREE.DoubleSide, fog: true,
  uniforms: THREE.UniformsUtils.merge([THREE.UniformsLib.fog, {
    uTime: { value: 0 }, cBase: { value: C('#1a5938') }, cMid: { value: C('#389e4b') }, cTip: { value: C('#42c77a') }, cSun: { value: C('#f0c86b') },
  }]),
  vertexShader: `
    attribute vec3 iOffset; attribute vec4 iParams; // rotY, height, width, var
    varying float vY; varying float vVar;
    ${WIND_GLSL}
    #include <fog_pars_vertex>
    void main(){
      vec3 p = position; float y = p.y;
      p.x *= iParams.z; p.y *= iParams.y;
      float c = cos(iParams.x), s = sin(iParams.x);
      p = vec3(c*p.x, p.y, -s*p.x);
      vec3 wp = iOffset + p;
      vec2 w = wind(iOffset);
      float bend = y*y*iParams.y;
      wp.x += w.x*bend*1.6; wp.z += w.y*bend*1.6; wp.y -= abs(w.x)*bend*0.25;
      vY = y; vVar = iParams.w;
      vec4 mvPosition = viewMatrix * vec4(wp, 1.0);
      gl_Position = projectionMatrix * mvPosition;
      #include <fog_vertex>
    }`,
  fragmentShader: `
    uniform vec3 cBase, cMid, cTip, cSun; varying float vY; varying float vVar;
    #include <common>
    #include <fog_pars_fragment>
    void main(){
      vec3 col = mix(cBase, cMid, smoothstep(0.0, 0.55, vY));
      col = mix(col, cTip, smoothstep(0.45, 1.0, vY) * (0.55 + 0.45*vVar));
      col *= 0.82 + 0.36*vVar;
      col += cSun * pow(vY, 2.5) * 0.28;
      gl_FragColor = vec4(col * 1.05, 1.0);
      #include <tonemapping_fragment>
      #include <colorspace_fragment>
      #include <fog_fragment>
    }`,
});
function addGrass(count, seed, x0, x1, z0, z1, hMin, hMax, wMul) {
  const rnd = mulberry32(seed);
  const g = makeBladeGeo();
  const off = new Float32Array(count * 3), par = new Float32Array(count * 4);
  for (let i = 0; i < count; i++) {
    const x = lerp(x0, x1, rnd()), z = lerp(z0, z1, rnd());
    off[i * 3] = x; off[i * 3 + 1] = groundH(x, z) - 0.01; off[i * 3 + 2] = z;
    par[i * 4] = rnd() * Math.PI * 2;
    par[i * 4 + 1] = lerp(hMin, hMax, Math.pow(rnd(), 0.8));
    par[i * 4 + 2] = lerp(0.028, 0.05, rnd()) * wMul;
    par[i * 4 + 3] = rnd();
  }
  g.setAttribute('iOffset', new THREE.InstancedBufferAttribute(off, 3));
  g.setAttribute('iParams', new THREE.InstancedBufferAttribute(par, 4));
  g.instanceCount = count;
  const m = new THREE.Mesh(g, grassMat);
  m.frustumCulled = false;
  scene.add(m);
}
addGrass(90000, 11, -6, 6, -5, 11, 0.16, 0.42, 1.0);
addGrass(70000, 12, -22, 22, -24, -4, 0.2, 0.5, 1.6);
addGrass(60000, 15, -45, 45, -70, -24, 0.3, 0.7, 2.6);
addGrass(35000, 13, -16, -6, -5, 11, 0.2, 0.45, 1.3);
addGrass(35000, 14, 6, 16, -5, 11, 0.2, 0.45, 1.3);

// ---------------------------------------------------------------- flowers
const PETAL_COLORS = ['#ffffff', '#fff6d9', '#ffd84d', '#f7b8c9', '#f39bb6', '#ffffff', '#fbe38c'];
function makeFlowerGeo(withStem) {
  const pos = [], col = [], head = [], idx = [];
  const green = C('#2f8a44'), yellow = C('#f3b82c');
  const push = (x, y, z, c, h, p) => { pos.push(x, y, z); col.push(c.r, c.g, c.b); head.push(h, p); return pos.length / 3 - 1; };
  if (withStem) {
    for (let k = 0; k < 2; k++) {
      const a = k * Math.PI / 2, cx = Math.cos(a) * 0.012, cz = Math.sin(a) * 0.012;
      const i0 = push(-cx, 0, -cz, green, 0, 0), i1 = push(cx, 0, cz, green, 0, 0), i2 = push(-cx * 0.7, 1, -cz * 0.7, green, 0, 0), i3 = push(cx * 0.7, 1, cz * 0.7, green, 0, 0);
      idx.push(i0, i1, i2, i1, i3, i2);
    }
  }
  const tilt = new THREE.Matrix4().makeRotationX(0.75);
  const v = new THREE.Vector3();
  const addV = (x, y, z, c, p) => { v.set(x, y, z).applyMatrix4(tilt); return push(v.x, v.y + (withStem ? 1 : 0), v.z, c, 1, p); };
  const white = C('#ffffff');
  const nP = 6;
  for (let k = 0; k < nP; k++) {
    const a = (k / nP) * Math.PI * 2;
    const ca = Math.cos(a), sa = Math.sin(a);
    const c0 = addV(0, 0.004, 0, white, 1);
    const seg = 7, ids = [];
    for (let j = 0; j <= seg; j++) {
      const u = j / seg;
      const ang = (u - 0.5) * Math.PI;
      const r = 0.1 * (0.55 + 0.45 * Math.cos(ang));
      const lx = Math.sin(ang) * 0.034, ly = r;
      const x = ca * ly - sa * lx, z = sa * ly + ca * lx;
      ids.push(addV(x, 0.012 * (r / 0.1), z, white, 1));
    }
    for (let j = 0; j < seg; j++) idx.push(c0, ids[j], ids[j + 1]);
  }
  const cc = addV(0, 0.02, 0, yellow, 0), cr = [];
  for (let j = 0; j <= 10; j++) { const a = j / 10 * Math.PI * 2; cr.push(addV(Math.cos(a) * 0.028, 0.012, Math.sin(a) * 0.028, yellow, 0)); }
  for (let j = 0; j < 10; j++) idx.push(cc, cr[j], cr[j + 1]);
  const g = new THREE.InstancedBufferGeometry();
  g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  g.setAttribute('color', new THREE.Float32BufferAttribute(col, 3));
  g.setAttribute('aHead', new THREE.Float32BufferAttribute(head, 2));
  g.setIndex(idx);
  return g;
}
const flowerMat = new THREE.ShaderMaterial({
  side: THREE.DoubleSide, fog: true,
  uniforms: THREE.UniformsUtils.merge([THREE.UniformsLib.fog, { uTime: { value: 0 } }]),
  vertexShader: `
    attribute vec3 color; attribute vec2 aHead; attribute vec3 iOffset; attribute vec4 iParams; attribute vec3 iColor;
    varying vec3 vCol; varying float vShade;
    ${WIND_GLSL}
    #include <fog_pars_vertex>
    void main(){
      vec3 p = position;
      float hgt = iParams.y, hs = iParams.z;
      if (aHead.x > 0.5) { p.xz *= hs; p.y = hgt + (p.y - 1.0) * hs; } else { p.y *= hgt; }
      float c = cos(iParams.x), s = sin(iParams.x);
      p = vec3(c*p.x + s*p.z, p.y, -s*p.x + c*p.z);
      vec3 wp = iOffset + p;
      vec2 w = wind(iOffset);
      float yy = clamp(p.y / max(hgt, 0.01), 0.0, 1.2);
      float bend = yy*yy*hgt;
      wp.x += w.x*bend*1.3; wp.z += w.y*bend*1.3;
      vCol = aHead.y > 0.5 ? iColor : color;
      vShade = aHead.x > 0.5 ? 1.0 : 0.6 + 0.4*yy;
      vec4 mvPosition = viewMatrix * vec4(wp, 1.0);
      gl_Position = projectionMatrix * mvPosition;
      #include <fog_vertex>
    }`,
  fragmentShader: `
    varying vec3 vCol; varying float vShade;
    #include <common>
    #include <fog_pars_fragment>
    void main(){
      gl_FragColor = vec4(vCol * vShade, 1.0);
      #include <tonemapping_fragment>
      #include <colorspace_fragment>
      #include <fog_fragment>
    }`,
});
function addFlowers(count, seed, x0, x1, z0, z1, sMul) {
  const rnd = mulberry32(seed);
  const g = makeFlowerGeo(true);
  const off = new Float32Array(count * 3), par = new Float32Array(count * 4), ic = new Float32Array(count * 3);
  const tmp = new THREE.Color();
  for (let i = 0; i < count; i++) {
    // clustered distribution
    const cx = lerp(x0, x1, rnd()), cz = lerp(z0, z1, rnd());
    const x = cx + (rnd() - 0.5) * 0.6, z = cz + (rnd() - 0.5) * 0.6;
    off[i * 3] = x; off[i * 3 + 1] = groundH(x, z); off[i * 3 + 2] = z;
    par[i * 4] = (rnd() - 0.5) * 1.6;
    par[i * 4 + 1] = lerp(0.28, 0.55, rnd()) * sMul;
    par[i * 4 + 2] = lerp(0.6, 1.25, rnd()) * sMul;
    tmp.set(PETAL_COLORS[Math.floor(rnd() * PETAL_COLORS.length)]);
    ic[i * 3] = tmp.r; ic[i * 3 + 1] = tmp.g; ic[i * 3 + 2] = tmp.b;
  }
  g.setAttribute('iOffset', new THREE.InstancedBufferAttribute(off, 3));
  g.setAttribute('iParams', new THREE.InstancedBufferAttribute(par, 4));
  g.setAttribute('iColor', new THREE.InstancedBufferAttribute(ic, 3));
  g.instanceCount = count;
  const m = new THREE.Mesh(g, flowerMat);
  m.frustumCulled = false;
  scene.add(m);
}
addFlowers(750, 21, -7, 7, -5, 11, 0.78);
addFlowers(1100, 22, -24, 24, -26, -5, 1.2);

// ---------------------------------------------------------------- particles (petals & leaves)
function petalShape() {
  const s = new THREE.Shape();
  s.moveTo(0, -0.5);
  s.bezierCurveTo(0.45, -0.25, 0.4, 0.35, 0, 0.5);
  s.bezierCurveTo(-0.4, 0.35, -0.45, -0.25, 0, -0.5);
  const g = new THREE.ShapeGeometry(s, 10);
  // slight cup
  const p = g.attributes.position;
  for (let i = 0; i < p.count; i++) { const x = p.getX(i); p.setZ(i, x * x * 0.4); }
  g.computeVertexNormals();
  return g;
}
const N_AMB = 220, N_BURST = 420, N_SWIRL = 3200;
const N_P = N_AMB + N_BURST + N_SWIRL;
const petalMat = new THREE.MeshStandardMaterial({ side: THREE.DoubleSide, roughness: 0.6, metalness: 0, envMapIntensity: 0.6, emissive: C('#ffffff'), emissiveIntensity: 0.12 });
const petals = new THREE.InstancedMesh(petalShape(), petalMat, N_P);
petals.frustumCulled = false;
petals.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
const PART_COLORS = ['#ffffff', '#ffffff', '#fde7ef', '#f7b8c9', '#ffd84d', '#42c77a', '#389e4b', '#fff3cf', '#8fd694'];
const pSeeds = [];
{
  const rnd = mulberry32(99), tmp = new THREE.Color();
  for (let i = 0; i < N_P; i++) {
    const s = { a: rnd(), b: rnd(), c: rnd(), d: rnd(), e: rnd(), f: rnd(), g: rnd(), h: rnd() };
    pSeeds.push(s);
    tmp.set(PART_COLORS[Math.floor(rnd() * PART_COLORS.length)]);
    petals.setColorAt(i, tmp);
  }
}
scene.add(petals);

// burst flower heads
const N_BF = 46;
const burstFlowers = new THREE.InstancedMesh(
  (() => { const g = makeFlowerGeo(false); const bg = new THREE.BufferGeometry(); bg.setAttribute('position', g.attributes.position); bg.setAttribute('color', g.attributes.color); bg.setIndex(g.index); bg.computeVertexNormals(); return bg; })(),
  new THREE.MeshStandardMaterial({ vertexColors: true, side: THREE.DoubleSide, roughness: 0.55, emissive: C('#ffffff'), emissiveIntensity: 0.15 }), N_BF);
burstFlowers.frustumCulled = false;
{
  const rnd = mulberry32(7), tmp = new THREE.Color();
  for (let i = 0; i < N_BF; i++) { tmp.set(['#ffffff', '#f7b8c9', '#ffe27a', '#ffffff', '#f39bb6'][Math.floor(rnd() * 5)]); burstFlowers.setColorAt(i, tmp); }
}
scene.add(burstFlowers);

// bokeh sprites (camera space)
const bokehTex = (() => {
  const c = document.createElement('canvas'); c.width = c.height = 128; const x = c.getContext('2d');
  const g = x.createRadialGradient(64, 64, 0, 64, 64, 64);
  g.addColorStop(0, 'rgba(255,255,255,1)'); g.addColorStop(0.55, 'rgba(255,255,255,0.85)'); g.addColorStop(0.72, 'rgba(255,255,255,0.35)'); g.addColorStop(1, 'rgba(255,255,255,0)');
  x.fillStyle = g; x.fillRect(0, 0, 128, 128);
  const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; return t;
})();
const N_BOKEH = 26;
const bokeh = [];
{
  const rnd = mulberry32(55);
  for (let i = 0; i < N_BOKEH; i++) {
    const m = new THREE.SpriteMaterial({ map: bokehTex, color: C(rnd() < 0.6 ? '#fff1c9' : '#ffffff'), transparent: true, opacity: 0.0, depthWrite: false, depthTest: false, blending: THREE.AdditiveBlending, fog: false });
    const s = new THREE.Sprite(m);
    s.userData = { x: rnd() * 2 - 1, y: rnd() * 2 - 1, d: lerp(0.8, 2.2, rnd()), size: lerp(0.05, 0.16, rnd()), ph: rnd() * 6.28, op: lerp(0.08, 0.22, rnd()) };
    s.renderOrder = 10;
    camera.add(s);
    bokeh.push(s);
  }
  scene.add(camera);
}

// ---------------------------------------------------------------- phone
const PW = 0.78, PH = 1.63, PD = 0.083, PR = 0.115;
const SW = 0.722, SH = SW * 2868 / 1320, SR = 0.092;
function rrShape(w, h, r) {
  const s = new THREE.Shape(), x = -w / 2, y = -h / 2;
  s.moveTo(x + r, y); s.lineTo(x + w - r, y); s.quadraticCurveTo(x + w, y, x + w, y + r);
  s.lineTo(x + w, y + h - r); s.quadraticCurveTo(x + w, y + h, x + w - r, y + h);
  s.lineTo(x + r, y + h); s.quadraticCurveTo(x, y + h, x, y + h - r);
  s.lineTo(x, y + r); s.quadraticCurveTo(x, y, x + r, y);
  return s;
}
function rrShapeArc(w, h, r) {
  const s = new THREE.Shape(), x = -w / 2, y = -h / 2;
  s.moveTo(x + r, y); s.lineTo(x + w - r, y); s.absarc(x + w - r, y + r, r, -Math.PI / 2, 0, false);
  s.lineTo(x + w, y + h - r); s.absarc(x + w - r, y + h - r, r, 0, Math.PI / 2, false);
  s.lineTo(x + r, y + h); s.absarc(x + r, y + h - r, r, Math.PI / 2, Math.PI, false);
  s.lineTo(x, y + r); s.absarc(x + r, y + r, r, Math.PI, Math.PI * 1.5, false);
  return s;
}
// brushed titanium normal-ish roughness texture
const brushTex = (() => {
  const c = document.createElement('canvas'); c.width = 512; c.height = 64; const x = c.getContext('2d');
  const rnd = mulberry32(5);
  x.fillStyle = '#808080'; x.fillRect(0, 0, 512, 64);
  for (let i = 0; i < 1400; i++) { const v = Math.floor(100 + rnd() * 90); x.fillStyle = `rgba(${v},${v},${v},0.35)`; x.fillRect(rnd() * 512, rnd() * 64, 40 + rnd() * 200, 1); }
  const t = new THREE.CanvasTexture(c); t.wrapS = t.wrapT = THREE.RepeatWrapping; t.repeat.set(2, 8); return t;
})();
const titanium = new THREE.MeshPhysicalMaterial({ color: C('#c9c3b8'), metalness: 1.0, roughness: 0.35, roughnessMap: brushTex, envMapIntensity: 1.35, clearcoat: 0.25, clearcoatRoughness: 0.3 });
const titaniumDark = new THREE.MeshPhysicalMaterial({ color: C('#a7a196'), metalness: 1.0, roughness: 0.28, envMapIntensity: 1.3 });
const frontGlass = new THREE.MeshPhysicalMaterial({ color: C('#050606'), metalness: 0, roughness: 0.06, clearcoat: 1, clearcoatRoughness: 0.03, envMapIntensity: 1.0 });
const backGlass = new THREE.MeshPhysicalMaterial({ color: C('#bfb8aa'), metalness: 0.15, roughness: 0.45, envMapIntensity: 0.9, clearcoat: 0.6, clearcoatRoughness: 0.4 });
const plateauMat = new THREE.MeshPhysicalMaterial({ color: C('#cfc9bd'), metalness: 0.85, roughness: 0.32, envMapIntensity: 1.2 });
const lensGlass = new THREE.MeshPhysicalMaterial({ color: C('#0a0d12'), metalness: 0.2, roughness: 0.05, clearcoat: 1, clearcoatRoughness: 0.02, envMapIntensity: 1.6 });
const lensInner = new THREE.MeshPhysicalMaterial({ color: C('#1b2a44'), metalness: 0.6, roughness: 0.12, iridescence: 0.8, iridescenceIOR: 1.6, envMapIntensity: 1.8 });
const blackMat = new THREE.MeshBasicMaterial({ color: 0x000000 });

const screenVert = `varying vec2 vUv; void main(){ vUv = uv; gl_Position = projectionMatrix * modelViewMatrix * vec4(position,1.0); }`;
const screenFrag = `
  uniform sampler2D map; uniform vec2 uSize; uniform float uR; uniform float uSheen; uniform float uGlow; varying vec2 vUv;
  float sdRR(vec2 p, vec2 b, float r){ vec2 q = abs(p) - b + r; return length(max(q,0.0)) + min(max(q.x,q.y),0.0) - r; }
  void main(){
    vec2 p = (vUv - 0.5) * uSize;
    float d = sdRR(p, uSize*0.5, uR);
    float a = 1.0 - smoothstep(-0.0015, 0.0005, d);
    vec3 col = texture2D(map, vUv).rgb;
    col = col * (1.0 + uGlow);
    // glass reflection sheen
    float band = (vUv.x * 0.6 + vUv.y) - uSheen;
    col += vec3(1.0) * exp(-band*band*60.0) * 0.10;
    col += vec3(1.0) * smoothstep(0.55, 1.0, vUv.y) * 0.025;
    gl_FragColor = vec4(col, a);
    #include <colorspace_fragment>
  }`;

function makePhoneScreenCanvas() {
  const c = document.createElement('canvas'); c.width = 660; c.height = 1434;
  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace; tex.anisotropy = 8; tex.minFilter = THREE.LinearMipmapLinearFilter; tex.generateMipmaps = true;
  return { c, ctx: c.getContext('2d'), tex };
}

function buildPhone() {
  const g = new THREE.Group();
  const bev = 0.011;
  const bodyGeo = new THREE.ExtrudeGeometry(rrShapeArc(PW - 2 * bev, PH - 2 * bev, PR - bev), { depth: PD - 2 * bev, bevelEnabled: true, bevelThickness: bev, bevelSize: bev, bevelSegments: 5, curveSegments: 28 });
  bodyGeo.translate(0, 0, -(PD - 2 * bev) / 2);
  const body = new THREE.Mesh(bodyGeo, titanium); g.add(body);
  // front glass (slightly inset)
  const fg = new THREE.Mesh(new THREE.ShapeGeometry(rrShapeArc(PW - 0.016, PH - 0.016, PR - 0.008), 28), frontGlass);
  fg.position.z = PD / 2 + 0.0012; g.add(fg);
  // screen
  const sc = makePhoneScreenCanvas();
  const smat = new THREE.ShaderMaterial({ transparent: true, toneMapped: false,
    uniforms: { map: { value: sc.tex }, uSize: { value: new THREE.Vector2(SW, SH) }, uR: { value: SR }, uSheen: { value: -1 }, uGlow: { value: 0 } },
    vertexShader: screenVert, fragmentShader: screenFrag });
  const screen = new THREE.Mesh(new THREE.PlaneGeometry(SW, SH), smat);
  screen.position.z = PD / 2 + 0.0025; g.add(screen);
  // dynamic island
  const island = new THREE.Mesh(new THREE.ShapeGeometry(rrShapeArc(0.2, 0.058, 0.029), 16), blackMat);
  island.position.set(0, SH / 2 - 0.05, PD / 2 + 0.0035); g.add(island);
  // back glass
  const bg = new THREE.Mesh(new THREE.ShapeGeometry(rrShapeArc(PW - 0.016, PH - 0.016, PR - 0.008), 28), backGlass);
  bg.rotation.y = Math.PI; bg.position.z = -PD / 2 - 0.0012; g.add(bg);
  // camera plateau spanning the width
  const plW = PW - 0.05, plH = 0.36, plD = 0.016;
  const plGeo = new THREE.ExtrudeGeometry(rrShapeArc(plW - 0.012, plH - 0.012, 0.09), { depth: plD, bevelEnabled: true, bevelThickness: 0.006, bevelSize: 0.006, bevelSegments: 4, curveSegments: 24 });
  const plateau = new THREE.Mesh(plGeo, plateauMat);
  plateau.rotation.y = Math.PI; plateau.position.set(0, PH / 2 - 0.025 - plH / 2, -PD / 2 - 0.001); g.add(plateau);
  const backZ = -PD / 2 - 0.001 - plD - 0.006;
  const lensPos = [[0.2, 0.08], [0.2, -0.08], [0.06, 0.0]]; // x measured in back-view coords (mirrored)
  const ringGeo = new THREE.CylinderGeometry(0.068, 0.07, 0.022, 48);
  const glassGeo = new THREE.CylinderGeometry(0.056, 0.056, 0.024, 48);
  const innerGeo = new THREE.SphereGeometry(0.036, 32, 16, 0, Math.PI * 2, 0, Math.PI / 2);
  const cy = PH / 2 - 0.025 - plH / 2;
  for (const [lx, ly] of lensPos) {
    const x = lx, y = cy + ly * 1.25;
    const ring = new THREE.Mesh(ringGeo, titaniumDark); ring.rotation.x = Math.PI / 2; ring.position.set(x, y, backZ - 0.011); g.add(ring);
    const gl = new THREE.Mesh(glassGeo, lensGlass); gl.rotation.x = Math.PI / 2; gl.position.set(x, y, backZ - 0.0115); g.add(gl);
    const inn = new THREE.Mesh(innerGeo, lensInner); inn.rotation.x = -Math.PI / 2; inn.scale.set(1, 0.25, 1); inn.position.set(x, y, backZ - 0.0237); g.add(inn);
  }
  // flash + lidar (on the other side of plateau)
  const flash = new THREE.Mesh(new THREE.CylinderGeometry(0.026, 0.026, 0.004, 32), new THREE.MeshStandardMaterial({ color: C('#f4ecd6'), roughness: 0.3, emissive: C('#fff2d0'), emissiveIntensity: 0.25 }));
  flash.rotation.x = Math.PI / 2; flash.position.set(-0.2, cy + 0.08, backZ - 0.001); g.add(flash);
  const lidar = new THREE.Mesh(new THREE.CylinderGeometry(0.022, 0.022, 0.004, 32), lensGlass);
  lidar.rotation.x = Math.PI / 2; lidar.position.set(-0.2, cy - 0.08, backZ - 0.001); g.add(lidar);
  // side buttons
  const btn = (h, y, side) => {
    const b = new THREE.Mesh(new RoundedBoxGeometry(0.014, h, 0.03, 3, 0.006), titanium);
    b.position.set(side * (PW / 2 + 0.003), y, 0); g.add(b);
  };
  btn(0.07, 0.5, -1); btn(0.14, 0.32, -1); btn(0.14, 0.14, -1); // action, vol+, vol-
  btn(0.2, 0.26, 1); // power
  btn(0.11, -0.2, 1); // camera control
  g.userData = { screen, smat, sc };
  return g;
}
const phones = [buildPhone(), buildPhone(), buildPhone()];
phones.forEach((p) => scene.add(p));

// ---------------------------------------------------------------- clips
const CLIPS = ['explore', 'seed', 'plant', 'garden', 'profile', 'feed'];
const clipCount = {};
const frameCache = new Map();
async function loadClipFrame(name, n) {
  const key = name + ':' + n;
  if (frameCache.has(key)) return frameCache.get(key);
  const url = `/clips/${name}/frame_${String(n).padStart(4, '0')}.jpg`;
  const res = await fetch(url);
  const blob = await res.blob();
  const bmp = await createImageBitmap(blob, { resizeWidth: 660, resizeHeight: 1434, resizeQuality: 'high' });
  frameCache.set(key, bmp);
  return bmp;
}
function clipFrameIndex(name, localT) {
  const n = clipCount[name] || 0;
  if (!n) return 0;
  let f = Math.floor(Math.max(0, localT) * FPS) + 1;
  if (f > n) f = ((f - 1) % n) + 1; // loop
  return f;
}

// placeholder UI mockups
function rr(ctx, x, y, w, h, r) { ctx.beginPath(); ctx.roundRect(x, y, w, h, r); }
function drawPlaceholder(ctx, name, lt) {
  const Wc = 660, Hc = 1434;
  const rnd = mulberry32(name.length * 131 + name.charCodeAt(0));
  const pal = {
    explore: ['#e9f3e3', '#cfe8cf'], seed: ['#e9f3e3', '#cfe8cf'], plant: ['#dff3e6', '#a8e0bb'],
    garden: ['#fbf7ee', '#eef6ec'], profile: ['#fbf7ee', '#e5f2e7'], feed: ['#fdfcf8', '#f1f5ef'],
  }[name];
  const g = ctx.createLinearGradient(0, 0, 0, Hc); g.addColorStop(0, pal[0]); g.addColorStop(1, pal[1]);
  ctx.fillStyle = g; ctx.fillRect(0, 0, Wc, Hc);
  const font = (s, w = 600) => `${w} ${s}px "SF Pro Display", -apple-system, system-ui`;
  if (name === 'explore' || name === 'seed') {
    // map: roads + parks
    ctx.save(); ctx.translate(-lt * 12, -lt * 8);
    ctx.fillStyle = '#bfe3c1'; for (let i = 0; i < 7; i++) { rr(ctx, rnd() * 700 - 60, rnd() * 1500, 120 + rnd() * 200, 90 + rnd() * 180, 30); ctx.fill(); }
    ctx.fillStyle = '#b9dcf2'; ctx.beginPath(); ctx.ellipse(520, 1150, 260, 120, -0.4, 0, 7); ctx.fill();
    ctx.strokeStyle = '#ffffff'; ctx.lineCap = 'round';
    for (let i = 0; i < 12; i++) { ctx.lineWidth = 10 + rnd() * 16; ctx.beginPath(); const y = rnd() * 1600; ctx.moveTo(-100, y); ctx.bezierCurveTo(200, y + rnd() * 300 - 150, 450, y + rnd() * 300 - 150, 800, y + rnd() * 200 - 100); ctx.stroke(); }
    for (let i = 0; i < 8; i++) { ctx.lineWidth = 8 + rnd() * 10; ctx.beginPath(); const x = rnd() * 700; ctx.moveTo(x, -100); ctx.lineTo(x + rnd() * 200 - 100, 1600); ctx.stroke(); }
    ctx.restore();
    // song seed pins
    for (let i = 0; i < 9; i++) {
      const x = 80 + rnd() * 500, y = 260 + rnd() * 900, pop = easeOutBack(prog(lt, 0.1 + i * 0.08, 0.5 + i * 0.08));
      if (pop <= 0) continue;
      ctx.save(); ctx.translate(x, y); ctx.scale(pop, pop);
      ctx.fillStyle = 'rgba(56,158,75,0.18)'; ctx.beginPath(); ctx.arc(0, 0, 48 + 8 * Math.sin(lt * 4 + i), 0, 7); ctx.fill();
      ctx.fillStyle = '#389e4b'; ctx.beginPath(); ctx.arc(0, 0, 26, 0, 7); ctx.fill();
      ctx.fillStyle = '#fff'; ctx.font = font(26, 700); ctx.textAlign = 'center'; ctx.textBaseline = 'middle'; ctx.fillText('♪', 0, 2);
      ctx.restore();
    }
    // user dot
    ctx.fillStyle = '#fff'; ctx.beginPath(); ctx.arc(330, 760, 22, 0, 7); ctx.fill(); ctx.fillStyle = '#2f7de1'; ctx.beginPath(); ctx.arc(330, 760, 15, 0, 7); ctx.fill();
    if (name === 'seed') {
      const up = easeOutExpo(prog(lt, 0.25, 1.0));
      const y = Hc - up * 720;
      ctx.fillStyle = 'rgba(0,0,0,0.12)'; ctx.fillRect(0, 0, Wc, Hc * up * 0.4);
      ctx.fillStyle = '#fefefd'; rr(ctx, 0, y, Wc, 900, 54); ctx.fill();
      ctx.fillStyle = '#d8dcd9'; rr(ctx, 290, y + 18, 80, 10, 5); ctx.fill();
      const ag = ctx.createLinearGradient(40, y + 60, 240, y + 260); ag.addColorStop(0, '#42c77a'); ag.addColorStop(1, '#1a5938');
      ctx.fillStyle = ag; rr(ctx, 40, y + 60, 200, 200, 30); ctx.fill();
      ctx.fillStyle = '#1d2c23'; ctx.textAlign = 'left'; ctx.textBaseline = 'alphabetic';
      ctx.font = font(40, 700); ctx.fillText('Golden Hour', 268, y + 130);
      ctx.fillStyle = '#737a75'; ctx.font = font(30, 500); ctx.fillText('Planted by Maya', 268, y + 178);
      ctx.fillStyle = '#389e4b'; ctx.font = font(28, 600); ctx.fillText('200 m away', 268, y + 228);
      ctx.fillStyle = '#eef6ef'; rr(ctx, 40, y + 300, 580, 150, 28); ctx.fill();
      ctx.fillStyle = '#1d2c23'; ctx.font = font(28, 500); ctx.fillText('"Found this spot on my morning', 70, y + 360); ctx.fillText('walk. Play it by the fountain."', 70, y + 404);
      ctx.fillStyle = '#389e4b'; rr(ctx, 40, y + 490, 580, 100, 50); ctx.fill();
      ctx.fillStyle = '#fff'; ctx.font = font(34, 600); ctx.textAlign = 'center'; ctx.fillText('Walk to unlock', 330, y + 552);
    }
  } else if (name === 'plant') {
    ctx.fillStyle = '#1d2c23'; ctx.textAlign = 'center'; ctx.font = font(52, 700); ctx.fillText('Plant a song', 330, 300);
    ctx.fillStyle = '#737a75'; ctx.font = font(30, 500); ctx.fillText('Leave it right here for someone to find', 330, 355);
    const pulse = 1 + 0.06 * Math.sin(lt * Math.PI * 2 / BEAT * 0.5);
    for (let k = 3; k >= 1; k--) { ctx.fillStyle = `rgba(56,158,75,${0.08 * k})`; ctx.beginPath(); ctx.arc(330, 760, (120 + k * 60) * pulse, 0, 7); ctx.fill(); }
    const bg = ctx.createLinearGradient(210, 640, 450, 880); bg.addColorStop(0, '#42c77a'); bg.addColorStop(1, '#389e4b');
    ctx.fillStyle = bg; ctx.beginPath(); ctx.arc(330, 760, 130, 0, 7); ctx.fill();
    ctx.fillStyle = '#fff'; ctx.font = font(120, 700); ctx.textBaseline = 'middle'; ctx.fillText('♪', 330, 770); ctx.textBaseline = 'alphabetic';
    ctx.fillStyle = '#fefefd'; rr(ctx, 40, 1080, 580, 130, 30); ctx.fill();
    ctx.fillStyle = '#e0a93a'; rr(ctx, 64, 1100, 90, 90, 18); ctx.fill();
    ctx.fillStyle = '#1d2c23'; ctx.textAlign = 'left'; ctx.font = font(32, 600); ctx.fillText('Sunday Morning', 178, 1140);
    ctx.fillStyle = '#737a75'; ctx.font = font(26, 500); ctx.fillText('Add a note for the finder…', 178, 1180);
  } else if (name === 'garden' || name === 'feed' || name === 'profile') {
    ctx.fillStyle = '#1d2c23'; ctx.textAlign = 'left'; ctx.font = font(60, 700);
    ctx.fillText(name === 'garden' ? 'Garden' : name === 'feed' ? 'Nearby' : 'Profile', 40, 220);
    let y0 = 270;
    if (name === 'profile') {
      const ag = ctx.createLinearGradient(230, 280, 430, 480); ag.addColorStop(0, '#f0c86b'); ag.addColorStop(1, '#42c77a');
      ctx.fillStyle = ag; ctx.beginPath(); ctx.arc(330, 380, 100, 0, 7); ctx.fill();
      ctx.fillStyle = '#1d2c23'; ctx.textAlign = 'center'; ctx.font = font(40, 700); ctx.fillText('Maya', 330, 540);
      ctx.fillStyle = '#737a75'; ctx.font = font(28, 500); ctx.fillText('128 found · 34 planted', 330, 585);
      y0 = 640; ctx.textAlign = 'left';
    }
    const cols = ['#42c77a', '#f0c86b', '#6aace2', '#f39bb6', '#389e4b', '#e8935a', '#1a5938', '#9b8ae0'];
    const scroll = lt * 40;
    for (let i = 0; i < 8; i++) {
      const pop = easeOutBack(prog(lt, i * 0.07, 0.4 + i * 0.07));
      if (name === 'feed') {
        const y = y0 + i * 330 - scroll; if (y > Hc) break;
        ctx.save(); ctx.globalAlpha = clamp01(pop);
        ctx.fillStyle = '#fff'; rr(ctx, 30, y, 600, 300, 34); ctx.fill();
        const pg = ctx.createLinearGradient(30, y, 630, y + 200); pg.addColorStop(0, cols[i % 8]); pg.addColorStop(1, cols[(i + 3) % 8]);
        ctx.fillStyle = pg; rr(ctx, 30, y, 600, 200, 34); ctx.fill();
        ctx.fillStyle = cols[(i + 5) % 8]; ctx.beginPath(); ctx.arc(80, y + 250, 26, 0, 7); ctx.fill();
        ctx.fillStyle = '#1d2c23'; ctx.font = font(28, 600); ctx.fillText(['Maya planted a song', 'Leo found "Clair"', 'Ana planted by the river', 'Sam found 3 songs'][i % 4], 122, y + 260);
        ctx.restore();
      } else {
        const cx = 40 + (i % 2) * 300, y = y0 + Math.floor(i / 2) * 330 - scroll;
        ctx.save(); ctx.translate(cx + 140, y + 140); ctx.scale(pop, pop); ctx.translate(-(cx + 140), -(y + 140));
        const pg = ctx.createLinearGradient(cx, y, cx + 280, y + 280); pg.addColorStop(0, cols[i % 8]); pg.addColorStop(1, cols[(i + 2) % 8]);
        ctx.fillStyle = pg; rr(ctx, cx, y, 280, 280, 36); ctx.fill();
        ctx.fillStyle = 'rgba(255,255,255,0.9)'; ctx.font = font(26, 600); ctx.fillText(['Golden Hour', 'Clair', 'River Song', 'Sunday', 'Bloom', 'Aurora', 'Fields', 'Hymn'][i], cx + 22, y + 250);
        ctx.restore();
      }
    }
  }
  // status bar + tab bar
  ctx.fillStyle = '#1d2c23'; ctx.font = font(30, 600); ctx.textAlign = 'left'; ctx.textBaseline = 'alphabetic'; ctx.fillText('9:41', 70, 78);
  ctx.fillStyle = '#1d2c23'; rr(ctx, 540, 56, 60, 26, 8); ctx.fill();
  if (name !== 'seed') {
    ctx.fillStyle = 'rgba(255,255,255,0.75)'; rr(ctx, 90, Hc - 150, 480, 100, 50); ctx.fill();
    ctx.strokeStyle = 'rgba(255,255,255,0.95)'; ctx.lineWidth = 2; ctx.stroke();
    const tabs = ['explore', 'garden', 'feed', 'profile'];
    for (let i = 0; i < 4; i++) { ctx.fillStyle = tabs[i] === name || (name === 'plant' && i === 0) ? '#389e4b' : '#9aa19c'; ctx.beginPath(); ctx.arc(160 + i * 113, Hc - 100, 16, 0, 7); ctx.fill(); }
  }
  ctx.fillStyle = '#1d2c23'; rr(ctx, 215, Hc - 26, 230, 10, 5); ctx.fill();
}
function paintScreen(phone, name, lt) {
  const { sc } = phone.userData;
  const n = clipFrameIndex(name, lt);
  const bmp = n ? frameCache.get(name + ':' + n) : null;
  if (bmp) sc.ctx.drawImage(bmp, 0, 0, 660, 1434);
  else drawPlaceholder(sc.ctx, name, lt);
  sc.tex.needsUpdate = true;
}

// ---------------------------------------------------------------- DOM overlays
const $ = (id) => document.getElementById(id);
const logoSvgText = await (await fetch('./logo.svg')).text();
function logoSvg() {
  // recolour: note mark green, wordmark ink
  let i = 0;
  return logoSvgText.replace(/fill="white"/g, () => (i++ < 2 ? 'fill="#389e4b"' : 'fill="#1d2c23"'));
}
$('logoPill').innerHTML = logoSvg();
$('endPill').innerHTML = logoSvg();

const TITLES = [
  { s: 2.5, e: 5.0, text: 'Songs, planted in places.', cls: 'left stack' },
  { s: 5.0, e: 7.5, text: 'Walk to discover.', cls: 'left stack' },
  { s: 7.5, e: 10.0, text: 'Leave one behind.', cls: 'left stack' },
  { s: 10.0, e: 12.5, text: 'Keep every song you find.', cls: 'top' },
  { s: 12.5, e: 15.0, text: 'See what your city is planting.', cls: 'top' },
];
for (const T of TITLES) {
  const el = document.createElement('div');
  el.className = 'title ' + T.cls;
  el.innerHTML = T.text.split(' ').map((w) => `<span class="w">${w}</span>`).join(' ');
  $('titles').appendChild(el);
  T.el = el; T.words = [...el.querySelectorAll('.w')];
}
const ICON = {
  pin: '<svg viewBox="0 0 24 24"><path fill="#fff" d="M12 2a7 7 0 0 0-7 7c0 5.2 7 13 7 13s7-7.8 7-13a7 7 0 0 0-7-7zm0 9.5A2.5 2.5 0 1 1 12 6.5a2.5 2.5 0 0 1 0 5z"/></svg>',
  heart: '<svg viewBox="0 0 24 24"><path fill="#fff" d="M12 21s-7.5-4.6-9.6-9.1C.9 8.6 3 5 6.5 5c2 0 3.5 1.1 4.3 2.4h2.4C14 6.1 15.5 5 17.5 5 21 5 23.1 8.6 21.6 11.9 19.5 16.4 12 21 12 21z"/></svg>',
  note: '<svg viewBox="0 0 24 24"><path fill="#fff" d="M4 4h16a1 1 0 0 1 1 1v11a1 1 0 0 1-1 1H9l-5 4v-4a1 1 0 0 1-1-1V5a1 1 0 0 1 1-1z"/></svg>',
};
const CHIPS = [
  { at: 5.625, text: '200 m away', icon: 'pin', anchor: [0.36, 0.42] },
  { at: 6.25, text: '248 likes', icon: 'heart', anchor: [0.38, -0.02], heart: true },
  { at: 6.875, text: 'Note from the planter', icon: 'note', anchor: [-0.3, -0.5] },
];
for (const ch of CHIPS) {
  const el = document.createElement('div');
  el.className = 'glass chip';
  el.innerHTML = `<div class="ic">${ICON[ch.icon]}</div><span>${ch.heart ? '♥ ' : ''}${ch.text}</span>`;
  $('chips').appendChild(el);
  ch.el = el;
}
// DOM flowers around the logo pill
function flowerSvg(color) {
  let p = '';
  for (let k = 0; k < 6; k++) p += `<ellipse cx="30" cy="15" rx="8" ry="14" fill="${color}" transform="rotate(${k * 60} 30 30)"/>`;
  return `<svg viewBox="0 0 60 60" width="60" height="60" style="filter: drop-shadow(0 6px 10px rgba(29,44,35,0.18))">${p}<circle cx="30" cy="30" r="8" fill="#f3b82c"/></svg>`;
}
const DOM_FLOWERS = [];
{
  const rnd = mulberry32(3);
  const cols = ['#ffffff', '#f7b8c9', '#ffe27a', '#ffffff', '#f39bb6', '#ffffff'];
  for (let i = 0; i < 12; i++) {
    const a = (i / 12) * Math.PI * 2 + (rnd() - 0.5) * 0.3;
    const rx = 380 + rnd() * 90, ry = 150 + rnd() * 60;
    const el = document.createElement('div'); el.className = 'flower';
    el.innerHTML = flowerSvg(cols[i % cols.length]);
    $('flowers').appendChild(el);
    DOM_FLOWERS.push({ el, x: 960 + Math.cos(a) * rx, y: 540 + Math.sin(a) * ry, s: lerp(0.6, 1.25, rnd()), rot: rnd() * 60, d: rnd() * 0.25 });
  }
}

function wordAnim(T, t) {
  const n = T.words.length;
  const exitU = prog(t, T.e - 0.32, T.e - 0.05);
  const visible = t >= T.s - 0.01 && t < T.e;
  T.el.style.display = visible ? 'block' : 'none';
  if (!visible) return;
  T.words.forEach((w, i) => {
    const at = T.s + 0.18 + i * (BEAT / 2) * (n > 4 ? 0.8 : 1);
    const u = prog(t, at, at + 0.55);
    const e = easeOutExpo(u);
    const y = (1 - e) * 46 - exitU * 30;
    const blur = (1 - e) * 16 + exitU * 12;
    const op = clamp01(u * 2.2) * (1 - exitU);
    w.style.opacity = op.toFixed(3);
    w.style.transform = `translateY(${y.toFixed(2)}px) scale(${(0.96 + 0.04 * e).toFixed(4)})`;
    w.style.filter = `blur(${blur.toFixed(2)}px)`;
  });
}

// ---------------------------------------------------------------- shot logic
const tmpV = new THREE.Vector3(), tmpV2 = new THREE.Vector3(), tmpQ = new THREE.Quaternion(), tmpE = new THREE.Euler(), tmpM = new THREE.Matrix4(), tmpS = new THREE.Vector3();
function drift(t, amp = 1) {
  return new THREE.Vector3(
    (Math.sin(t * 0.83) * 0.012 + Math.sin(t * 2.1 + 1.3) * 0.004) * amp,
    (Math.sin(t * 1.17 + 2.0) * 0.009 + Math.sin(t * 2.7 + 0.4) * 0.003) * amp,
    Math.sin(t * 0.61 + 0.7) * 0.01 * amp);
}
const V = (x, y, z) => new THREE.Vector3(x, y, z);

// returns camera {pos, look, fov} and phone states
function shotState(t) {
  const st = { pos: V(0, 0, 0), look: V(0, 0, 0), fov: 38, phones: [null, null, null], screens: [] };
  const ph = (i, x, y, z, rx, ry, rz, s = 1) => { st.phones[i] = { p: V(x, y, z), r: V(rx, ry, rz), s }; };
  if (t < 2.5) {
    const u = t / 2.5;
    const e = easeInOutCubic(u);
    st.pos.set(0.25 - 0.25 * e, P0 + lerp(0.2, 1.35, easeInOutCubic(prog(t, 0.2, 2.5))), lerp(9.5, 4.6, easeOutCubic(u)));
    st.look.set(0, P0 + lerp(0.3, 1.55, e), -8);
    st.fov = 40;
  } else if (t < 5.0) {
    const lt = t - 2.5;
    const rise = easeOutExpo(prog(lt, 0.0, 0.9));
    const y = P0 + lerp(-1.1, 1.08, rise);
    const spinU = prog(t, 2.62, 4.4);
    const spin = Math.PI * 2 * easeInOutCubic(spinU);
    const settle = t > 4.4 ? Math.sin((t - 4.4) * 14) * Math.exp(-(t - 4.4) * 6) * 0.06 : 0;
    ph(0, 0, y + 0.03 * Math.sin(lt * 2.0), 0, -0.06 * Math.sin(spinU * Math.PI), spin + settle, 0.04 * Math.sin(spinU * Math.PI * 2));
    st.screens.push([0, 'explore', lt]);
    st.pos.set(-0.55, P0 + 1.25, lerp(3.55, 3.25, easeOutCubic(lt / 2.5)));
    st.look.set(-0.62, P0 + 1.08, 0);
    st.fov = 36;
  } else if (t < 7.5) {
    const lt = t - 5.0;
    const e = easeInOutCubic(lt / 2.5);
    ph(0, 0, P0 + 1.08, 0, 0, 0.0 + 0.04 * Math.sin(lt * 1.3), 0);
    st.screens.push([0, 'seed', lt]);
    const z = lerp(3.2, 2.5, easeOutExpo(prog(lt, 0, 2.4)) * 0.8 + e * 0.2);
    const off = -0.62 * z / 3.3;
    st.pos.set(off * 0.9, P0 + 1.14, z);
    st.look.set(off, P0 + 1.1, 0);
    st.fov = 36;
  } else if (t < 10.0) {
    const lt = t - 7.5;
    const e = easeOutCubic(lt / 2.5);
    ph(0, 0, P0 + 1.1, 0, -0.06, lerp(-0.38, -0.62, easeOutExpo(prog(lt, 0, 1.6))), 0.05);
    st.screens.push([0, 'plant', lt]);
    st.pos.set(lerp(-0.25, -0.4, e), P0 + lerp(1.3, 1.2, e), lerp(3.45, 3.15, e));
    st.look.set(-0.6, P0 + 1.08, 0);
    st.fov = 36;
  } else if (t < 12.5) {
    const lt = t - 10.0;
    const a = easeOutExpo(prog(lt, 0.0, 1.1)), b = easeOutExpo(prog(lt, 0.12, 1.3));
    ph(1, lerp(-3.6, -0.5, a), P0 + 0.92, 0.15, 0, lerp(0.8, 0.16, a), 0);
    ph(2, lerp(4.2, 0.5, b), P0 + 0.92, -0.2, 0, lerp(-0.8, -0.16, b), 0);
    st.screens.push([1, 'garden', lt], [2, 'profile', lt]);
    st.pos.set(lerp(0.12, -0.12, easeInOutCubic(lt / 2.5)), P0 + 1.2, lerp(3.35, 3.1, lt / 2.5));
    st.look.set(0, P0 + 1.15, 0);
    st.fov = 37;
  } else {
    const lt = t - 12.5;
    const fly = easeInCubic(prog(t, 15.0, 16.3));
    const fan = easeOutExpo(prog(lt, 0.0, 1.0));
    const arr = [[0, 0.1, 0], [-1, -0.28, 1], [1, -0.28, -1]];
    for (let i = 0; i < 3; i++) {
      const [sx, z, sgn] = arr[i];
      const x = sx * lerp(0.4, 0.98, fan);
      const up = fly * (7 + i * 1.5) + easeInCubic(prog(t, 15.0 + i * 0.08, 16.2)) * 1.5;
      ph(i, x + sx * fly * 3.0, P0 + 0.86 + (i ? -0.04 : 0) + up, z - fly * 1.5, -fly * 0.6, -sgn * lerp(0.1, 0.36, fan) + fly * (i - 1) * 2.0, sx * 0.05 * fan + fly * sx * 0.6);
    }
    st.screens.push([0, 'feed', lt], [1, 'explore', lt], [2, 'garden', lt]);
    const orb = lerp(-0.16, 0.16, easeInOutCubic(prog(t, 12.5, 15.2)));
    const R = 3.75;
    st.pos.set(Math.sin(orb) * R, P0 + 1.2 + fly * 1.5, Math.cos(orb) * R);
    st.look.set(0, P0 + 1.13, 0);
    // tilt up into the sky during swirl
    const tilt = easeInOutCubic(prog(t, 15.1, 17.5));
    st.look.lerp(V(0, P0 + 5.5, -6), tilt);
    st.fov = 37 + tilt * 6;
    if (t >= 17.5) {
      const u = prog(t, 17.5, 20);
      st.pos.set(0, P0 + 1.5 + u * 0.12, 5.2 - u * 0.25);
      st.look.set(0, P0 + 6.2 + u * 0.1, -20);
      st.fov = 40;
      for (let i = 0; i < 3; i++) st.phones[i] = null;
      st.screens.length = 0;
    }
  }
  return st;
}

function placePhone(phone, s) {
  if (!s) { phone.visible = false; return; }
  phone.visible = true;
  phone.position.copy(s.p);
  phone.rotation.set(s.r.x, s.r.y, s.r.z, 'YXZ');
  phone.scale.setScalar(s.s);
}

function setInst(mesh, i, p, q, s) { tmpS.setScalar(s); tmpM.compose(p, q, tmpS); mesh.setMatrixAt(i, tmpM); }
const ZERO_Q = new THREE.Quaternion();

function updateParticles(t) {
  // ambient drift
  const BOX = { x0: -7, x1: 7, y0: 0.1, y1: 3.2, z0: -7, z1: 10 };
  for (let i = 0; i < N_AMB; i++) {
    const s = pSeeds[i];
    const sp = 0.25 + s.d * 0.35;
    let x = BOX.x0 + ((s.a * (BOX.x1 - BOX.x0) + t * sp) % (BOX.x1 - BOX.x0));
    let z = BOX.z0 + s.b * (BOX.z1 - BOX.z0) + Math.sin(t * 0.7 + s.e * 6) * 0.3;
    let y = P0 + BOX.y0 + ((s.c * (BOX.y1 - BOX.y0) - t * (0.05 + s.f * 0.1)) % (BOX.y1 - BOX.y0) + (BOX.y1 - BOX.y0)) % (BOX.y1 - BOX.y0);
    y += Math.sin(t * (1.5 + s.g) + s.h * 6) * 0.08;
    tmpV.set(x, y, z);
    const nearCam = smooth((tmpV.distanceTo(camera.position) - 0.5) / 1.0);
    tmpE.set(t * (1.2 + s.e * 2) + s.a * 6, t * (0.8 + s.f) + s.b * 6, s.c * 6);
    tmpQ.setFromEuler(tmpE);
    setInst(petals, i, tmpV, tmpQ, (0.035 + s.g * 0.035) * nearCam);
  }
  // burst from screen at 9.375
  const bt = t - 9.375;
  const ph0 = phones[0];
  ph0.updateMatrixWorld(true);
  for (let j = 0; j < N_BURST; j++) {
    const i = N_AMB + j, s = pSeeds[i];
    if (bt < 0 || t >= 10.0 || !ph0.visible) { setInst(petals, i, tmpV.set(0, -100, 0), ZERO_Q, 0); continue; }
    const tau = bt - s.h * 0.08;
    if (tau < 0) { setInst(petals, i, tmpV.set(0, -100, 0), ZERO_Q, 0); continue; }
    const ox = (s.a - 0.5) * SW * 0.9, oy = (s.b - 0.5) * SH * 0.8;
    const k = 2.2, dr = (1 - Math.exp(-k * tau)) / k;
    const vx = ox * 4.5 + (s.c - 0.5) * 2.6, vy = oy * 1.8 + (s.d - 0.3) * 2.4, vz = 2.2 + s.e * 4.0;
    tmpV.set(ox + vx * dr, oy + vy * dr - 0.9 * tau * tau, 0.06 + vz * dr);
    tmpV.applyMatrix4(ph0.matrixWorld);
    tmpE.set(tau * (4 + s.f * 6) + s.a * 6, tau * (3 + s.g * 5) + s.b * 6, s.c * 6);
    tmpQ.setFromEuler(tmpE);
    const sc = (0.035 + s.g * 0.04) * easeOutBack(clamp01(tau / 0.22), 2.2);
    setInst(petals, i, tmpV, tmpQ, sc);
  }
  for (let j = 0; j < N_BF; j++) {
    const s = pSeeds[j * 7 % N_P];
    const tau = bt - (j / N_BF) * 0.12;
    if (bt < 0 || t >= 10.0 || tau < 0) { setInst(burstFlowers, j, tmpV.set(0, -100, 0), ZERO_Q, 0); continue; }
    const ox = (s.b - 0.5) * SW * 0.8, oy = (s.c - 0.5) * SH * 0.7;
    const k = 2.6, dr = (1 - Math.exp(-k * tau)) / k;
    tmpV.set(ox + (ox * 3 + (s.d - 0.5)) * dr, oy + (oy * 1.2 + s.e * 1.4) * dr - 0.6 * tau * tau, 0.05 + (1.2 + s.f * 2.2) * dr);
    tmpV.applyMatrix4(ph0.matrixWorld);
    tmpE.set(-1.2 + tau * 2 + (s.a - 0.5), tau * 2 * (s.g - 0.5) + s.h * 6, (s.a - 0.5) * 1.2);
    tmpQ.setFromEuler(tmpE).premultiply(ph0.quaternion);
    const sc = (0.45 + s.h * 0.45) * easeOutBack(clamp01(tau / 0.28), 2.6);
    setInst(burstFlowers, j, tmpV, tmpQ, sc);
  }
  // swirl vortex (camera space)
  const ramp = smooth(prog(t, 15.2, 16.6)) * (1 - smooth(prog(t, 17.6, 18.6)));
  const swirlOn = t > 15.1 && t < 18.7;
  camera.updateMatrixWorld(true);
  for (let j = 0; j < N_SWIRL; j++) {
    const i = N_AMB + N_BURST + j, s = pSeeds[i];
    if (!swirlOn || s.a > ramp) { setInst(petals, i, tmpV.set(0, -100, 0), ZERO_Q, 0); continue; }
    const lt = t - 15.1;
    const depth = 0.4 + ((s.b * 10 - lt * (2.6 + s.c * 2.5)) % 10 + 10) % 10;
    const arm = Math.floor(s.e * 4) / 4 * Math.PI * 2 + (s.h - 0.5) * 0.9;
    const r = (0.08 + Math.pow(s.d, 0.7) * 0.9) * (0.35 + depth * 0.42);
    const th = arm + depth * 0.55 + lt * (2.4 + 0.9 / (0.25 + s.d));
    tmpV.set(Math.cos(th) * r * 1.4, Math.sin(th) * r, -depth);
    tmpV.applyMatrix4(camera.matrixWorld);
    tmpE.set(lt * (3 + s.f * 5) + s.g * 6, lt * (2 + s.h * 4) + s.a * 6, th);
    tmpQ.setFromEuler(tmpE);
    setInst(petals, i, tmpV, tmpQ, (0.03 + s.f * 0.04) * smooth((depth - 0.35) / 0.8));
  }
  petals.instanceMatrix.needsUpdate = true;
  burstFlowers.instanceMatrix.needsUpdate = true;
}

function updateBokeh(t) {
  const amt = t < 2.5 ? 1.0 : t > 17.5 ? 0.9 : 0.55;
  for (const s of bokeh) {
    const u = s.userData;
    const x = u.x * 1.1 + Math.sin(t * 0.3 + u.ph) * 0.08, y = u.y * 0.55 + Math.cos(t * 0.25 + u.ph) * 0.05;
    s.position.set(x * u.d * 0.75, y * u.d * 0.75, -u.d);
    s.scale.setScalar(u.size * u.d * 0.6);
    s.material.opacity = u.op * amt * (0.7 + 0.3 * Math.sin(t * 1.3 + u.ph));
  }
}

function project(obj, local) {
  tmpV.set(local[0], local[1], local[2] || 0.05).applyMatrix4(obj.matrixWorld).project(camera);
  return [(tmpV.x * 0.5 + 0.5) * W, (-tmpV.y * 0.5 + 0.5) * H];
}

function updateDOM(t) {
  // logo pill (shot 1)
  const lp = $('logoPill');
  const la = prog(t, 1.25, 1.95), lout = prog(t, 2.2, 2.5);
  if (t >= 1.2 && t < 2.5) {
    const s = lerp(0.55, 1, easeOutBack(la, 1.6)) * (1 + lout * 0.08);
    lp.style.display = 'flex';
    lp.style.opacity = (clamp01(la * 3) * (1 - lout)).toFixed(3);
    lp.style.transform = `translateY(${(-40 * easeOutCubic(prog(t, 1.25, 2.5))).toFixed(1)}px) scale(${s.toFixed(4)})`;
    lp.style.filter = `blur(${((1 - easeOutExpo(la)) * 14 + lout * 10).toFixed(2)}px)`;
    lp.style.setProperty('--sheen', `${lerp(-150, 260, easeInOutCubic(prog(t, 1.45, 2.3)))}%`);
  } else lp.style.display = 'none';
  for (let i = 0; i < DOM_FLOWERS.length; i++) {
    const f = DOM_FLOWERS[i];
    const at = 1.25 + 0.05 + f.d + i * 0.02;
    const u = prog(t, at, at + 0.45);
    if (t < at || t >= 2.5) { f.el.style.display = 'none'; continue; }
    f.el.style.display = 'block';
    const s = easeOutBack(u, 2.4) * f.s * (1 - lout * 0.6);
    const yy = -40 * easeOutCubic(prog(t, 1.25, 2.5));
    f.el.style.transform = `translate(${f.x.toFixed(1)}px, ${(f.y + yy).toFixed(1)}px) rotate(${(f.rot + t * 30).toFixed(1)}deg) scale(${s.toFixed(4)})`;
    f.el.style.opacity = (1 - lout).toFixed(3);
  }
  // titles
  for (const T of TITLES) wordAnim(T, t);
  // chips
  for (const ch of CHIPS) {
    const vis = t >= ch.at && t < 7.5 && phones[0].visible;
    ch.el.style.display = vis ? 'flex' : 'none';
    if (!vis) continue;
    const u = prog(t, ch.at, ch.at + 0.5);
    const [x, y] = project(phones[0], [ch.anchor[0], ch.anchor[1], 0.06]);
    const out = prog(t, 7.2, 7.45);
    const s = easeOutBack(u, 2.2) * (1 - out * 0.3);
    const flip = ch.anchor[0] < 0;
    ch.el.style.left = x.toFixed(1) + 'px'; ch.el.style.top = (y - 38).toFixed(1) + 'px';
    ch.el.style.transformOrigin = flip ? '100% 50%' : '0% 50%';
    ch.el.style.transform = `${flip ? 'translateX(-100%) ' : ''}translateY(${((1 - easeOutExpo(u)) * 30 - out * 20).toFixed(1)}px) scale(${Math.max(0.001, s).toFixed(4)})`;
    ch.el.style.opacity = (clamp01(u * 3) * (1 - out)).toFixed(3);
    ch.el.style.filter = `blur(${((1 - easeOutExpo(u)) * 8 + out * 8).toFixed(2)}px)`;
    ch.el.style.setProperty('--sheen', `${lerp(-150, 260, easeInOutCubic(prog(t, ch.at + 0.2, ch.at + 1.0)))}%`);
  }
  // end card
  const ep = $('endPill'), es = $('endSub');
  if (t >= 17.5) {
    const u = prog(t, 17.55, 18.3);
    ep.style.display = 'flex';
    ep.style.opacity = clamp01(u * 2.5).toFixed(3);
    ep.style.transform = `translateY(${((1 - easeOutExpo(u)) * 30).toFixed(1)}px) scale(${lerp(0.8, 1, easeOutBack(u, 1.4)).toFixed(4)})`;
    ep.style.filter = `blur(${((1 - easeOutExpo(u)) * 14).toFixed(2)}px)`;
    ep.style.setProperty('--sheen', `${lerp(-150, 260, easeInOutCubic(prog(t, 18.4, 19.4)))}%`);
    const v = prog(t, 18.125, 18.8);
    es.style.display = 'block';
    es.style.opacity = clamp01(v * 1.6).toFixed(3);
    es.style.transform = `translateY(${((1 - easeOutExpo(v)) * 28).toFixed(1)}px)`;
    es.style.filter = `blur(${((1 - easeOutExpo(v)) * 10).toFixed(2)}px)`;
  } else { ep.style.display = 'none'; es.style.display = 'none'; }
  // flash on key hits + final fade
  const hit = (a) => Math.exp(-Math.max(0, t - a) * 7) * (t >= a ? 1 : 0);
  $('flash').style.opacity = (0.55 * hit(9.375) + 0.25 * hit(4.4) + 0.3 * hit(17.5)).toFixed(3);
  $('fade').style.opacity = smooth(prog(t, 19.7, 20.0)).toFixed(3);
}

// ---------------------------------------------------------------- frame API
function renderFrame(frame) {
  const t = frame / FPS;
  const st = shotState(t);
  const d = drift(t, t < 2.5 ? 1.6 : 1.0);
  camera.position.copy(st.pos).add(d);
  camera.fov = st.fov; camera.updateProjectionMatrix();
  tmpV2.copy(st.look).addScaledVector(d, 0.5);
  camera.lookAt(tmpV2);
  camera.updateMatrixWorld(true);
  for (let i = 0; i < 3; i++) { placePhone(phones[i], st.phones[i]); phones[i].updateMatrixWorld(true); }
  for (const [pi, name, lt] of st.screens) {
    paintScreen(phones[pi], name, lt);
    const u = phones[pi].userData.smat.uniforms;
    u.uSheen.value = -0.6 + ((phones[pi].rotation.y * 0.35 + t * 0.12) % 3.0);
    u.uGlow.value = t > 9.3 && t < 10 ? 0.35 * Math.exp(-Math.max(0, t - 9.375) * 5) : 0;
  }
  grassMat.uniforms.uTime.value = t;
  flowerMat.uniforms.uTime.value = t;
  skyMat.uniforms.uTime.value = t;
  updateParticles(t);
  updateBokeh(t);
  updateDOM(t);
  renderer.render(scene, camera);
  return t;
}

async function prepareFrame(frame) {
  const t = frame / FPS;
  const st = shotState(t);
  const need = new Set();
  const jobs = [];
  for (const [, name, lt] of st.screens) {
    const n = clipFrameIndex(name, lt);
    if (n) { need.add(name + ':' + n); jobs.push(loadClipFrame(name, n)); }
  }
  await Promise.all(jobs);
  if (frameCache.size > 24) for (const [k, b] of frameCache) if (!need.has(k)) { b.close && b.close(); frameCache.delete(k); }
}

async function init() {
  await Promise.all(CLIPS.map(async (c) => {
    try { const r = await fetch(`/__count?clip=${c}`); clipCount[c] = parseInt(await r.text(), 10) || 0; } catch { clipCount[c] = 0; }
  }));
  await document.fonts.ready;
  renderFrame(0);
  const gl = renderer.getContext();
  const dbg = gl.getExtension('WEBGL_debug_renderer_info');
  window.glInfo = dbg ? gl.getParameter(dbg.UNMASKED_RENDERER_WEBGL) : gl.getParameter(gl.RENDERER);
  window.clipCount = clipCount;
}
window.renderFrame = renderFrame;
window.prepareFrame = prepareFrame;
window.ready = init();
