// Original 20 s trailer cue, "utopian meadow". 96 BPM, 8 bars 4/4, D major. Pure synthesis.
const fs = require('fs');
const SR = 48000, DUR = 20.0, N = Math.round(SR * DUR);
const BEAT = 60 / 96, BAR = BEAT * 4, E8 = BEAT / 2, S16 = BEAT / 4;
const L = new Float64Array(N), R = new Float64Array(N);       // dry
const RL = new Float64Array(N), RR = new Float64Array(N);     // reverb send
const PL = new Float64Array(N), PR = new Float64Array(N);     // pad bus (ducked)
const mtof = m => 440 * Math.pow(2, (m - 69) / 12);
let seed = 12345; const rnd = () => ((seed = (seed * 1664525 + 1013904223) >>> 0) / 4294967296) * 2 - 1;
const add = (buf, i, v) => { if (i >= 0 && i < N) buf[i] += v; };

// Chords per bar (MIDI). D  A/C#  Bm  G | D  A  Bm  G->A ; bar 8 Dadd9
const chords = [
  [50, 57, 62, 66, 69], [49, 57, 61, 64, 69], [47, 54, 59, 62, 66], [43, 55, 59, 62, 67],
  [50, 57, 62, 66, 69], [45, 57, 61, 64, 69], [47, 54, 59, 62, 66], [43, 55, 59, 62, 67],
];
const finalChord = [38, 50, 57, 62, 64, 66, 69, 74];

// ---- Pad: 3 detuned saws + sine per note, one-pole LP swell, stereo spread
function pad(notes, t0, t1, amp, cut0, cut1, rel = 0.8) {
  const i0 = Math.floor(t0 * SR), i1 = Math.min(N, Math.floor((t1 + rel) * SR));
  notes.forEach((m, k) => {
    const f = mtof(m), dets = [-0.12, 0, 0.11];
    const ph = dets.map(() => Math.random()); let sp = 0, lpL = 0, lpR = 0;
    const pan = 0.5 + 0.35 * (k % 2 ? 1 : -1) * ((k + 1) / notes.length);
    for (let i = i0; i < i1; i++) {
      const t = (i - i0) / SR, T = t1 - t0;
      let env = Math.min(1, t / 0.35); if (t > T) env *= Math.exp(-(t - T) / (rel / 4));
      let sl = 0, sr = 0;
      dets.forEach((d, j) => { const fr = f * Math.pow(2, d / 12); ph[j] = (ph[j] + fr / SR) % 1; const s = 2 * ph[j] - 1; if (j === 0) sl += s; else if (j === 2) sr += s; else { sl += s * .5; sr += s * .5; } });
      sp += 2 * Math.PI * f / SR; const sn = Math.sin(sp);
      const cut = cut0 + (cut1 - cut0) * Math.min(1, t / Math.max(T, 0.01)) + 150 * Math.sin(2 * Math.PI * 0.2 * (i / SR));
      const a = 1 - Math.exp(-2 * Math.PI * cut / SR);
      lpL += a * (sl - lpL); lpR += a * (sr - lpR);
      const g = amp * env / notes.length;
      add(PL, i, g * (lpL * 0.5 + sn * 0.6) * (1 - pan) * 2); add(PR, i, g * (lpR * 0.5 + sn * 0.6) * pan * 2);
    }
  });
}
// ---- FM kalimba pluck
function pluck(m, t, amp, pan = 0.5, dec = 0.9) {
  const f = mtof(m), i0 = Math.floor(t * SR), len = Math.floor(dec * 3 * SR);
  for (let n = 0; n < len; n++) {
    const tt = n / SR, env = Math.min(1, tt / 0.003) * Math.exp(-tt / (dec * 0.45));
    const idx = 2.2 * Math.exp(-tt / 0.08);
    const s = Math.sin(2 * Math.PI * f * tt + idx * Math.sin(2 * Math.PI * f * 3.5 * tt)) + 0.25 * Math.sin(2 * Math.PI * f * 2 * tt) * Math.exp(-tt / 0.15);
    const v = amp * env * s;
    add(L, i0 + n, v * (1 - pan) * 1.4); add(R, i0 + n, v * pan * 1.4);
    add(RL, i0 + n, v * 0.5); add(RR, i0 + n, v * 0.5);
  }
}
// ---- Bell/chime: inharmonic additive partials
function bell(m, t, amp) {
  const f = mtof(m), i0 = Math.floor(t * SR), len = Math.floor(3.5 * SR);
  const parts = [[1, 1, 2.2], [2.0, .5, 1.6], [2.76, .35, 1.0], [5.4, .18, .5], [8.93, .08, .25]];
  for (let n = 0; n < len; n++) {
    const tt = n / SR; let s = 0;
    for (const [r, a, d] of parts) s += a * Math.exp(-tt / d) * Math.sin(2 * Math.PI * f * r * tt + r);
    const v = amp * Math.min(1, tt / 0.002) * s * (1 - 0.15 * Math.sin(2 * Math.PI * 5 * tt));
    add(L, i0 + n, v * 0.8); add(R, i0 + n, v * 1.0); add(RL, i0 + n, v * .9); add(RR, i0 + n, v * .9);
  }
}
// ---- Kick (soft round) + sidechain envelope
const duck = new Float64Array(N).fill(1);
function kick(t, amp) {
  const i0 = Math.floor(t * SR), len = Math.floor(0.4 * SR); let ph = 0;
  for (let n = 0; n < len; n++) {
    const tt = n / SR, f = 45 + 80 * Math.exp(-tt / 0.035); ph += 2 * Math.PI * f / SR;
    const v = amp * Math.exp(-tt / 0.12) * Math.min(1, tt / 0.002) * Math.sin(ph); add(L, i0 + n, v); add(R, i0 + n, v);
  }
  const dl = Math.floor(0.35 * SR);
  for (let n = 0; n < dl && i0 + n < N; n++) duck[i0 + n] = Math.min(duck[i0 + n], 1 - 0.45 * Math.exp(-n / SR / 0.12));
}
// ---- Shaker: bandpassed noise burst
function shaker(t, amp, pan) {
  const i0 = Math.floor(t * SR), len = Math.floor(0.07 * SR); let hp = 0, prev = 0, lp = 0;
  for (let n = 0; n < len; n++) {
    const tt = n / SR, x = rnd(); hp = 0.9 * (hp + x - prev); prev = x; lp += 0.45 * (hp - lp);
    const v = amp * Math.min(1, tt / 0.004) * Math.exp(-tt / 0.018) * lp;
    add(L, i0 + n, v * (1 - pan) * 2); add(R, i0 + n, v * pan * 2); add(RL, i0 + n, v * .2); add(RR, i0 + n, v * .2);
  }
}

// ================= ARRANGEMENT =================
// Pad: bars 1-7 (bar 7 splits G | A), bar 8 final chord from 17.5 to fade
const padLvl = [0.30, 0.34, 0.37, 0.40, 0.44, 0.47, 0.52];
for (let b = 0; b < 7; b++) {
  const t0 = b * BAR, cut0 = 500 + b * 250, cut1 = 900 + b * 350;
  if (b === 6) { pad(chords[6], t0, t0 + BAR / 2, padLvl[b], cut0, cut1, 0.3); pad([45, 57, 61, 64, 67], t0 + BAR / 2, t0 + BAR, padLvl[b], cut1, cut1 + 600, 0.3); }
  else pad(chords[b], t0, t0 + BAR, padLvl[b], cut0, cut1, 0.5);
}
pad(finalChord, 17.5, 19.0, 0.62, 3200, 1400, 1.2);

// Hook motif (original), 8ths, degrees in D major. 2-bar phrase: question / answer
// bar A: F#5 A5 D6 A5 | B5 A5 F#5 E5    bar B: F#5 A5 E6 D6 | C#6 A5 E5 -
const motifA = [78, 81, 86, 81, 83, 81, 78, 76];
const motifB = [[78, 81, 88, 86, 85, 81, 76, null], [74, 78, 83, 81, 79, 78, 74, null]];
for (let b = 0; b < 7; b++) {
  let line;
  if (b % 2 === 0) line = motifA.map(m => m + (b === 2 || b === 6 ? -3 + (m % 12 === 6 ? 1 : 0) : 0)); // bar 3/7 shade to Bm colour
  else line = b === 3 || b === 7 ? motifB[1] : motifB[0];
  if (b === 2 || b === 6) line = [74, 78, 83, 78, 81, 78, 74, 73];
  line.forEach((m, k) => {
    if (m == null) return;
    const t = b * BAR + k * E8, vel = 0.13 + 0.015 * b + (k % 2 ? 0 : 0.03);
    pluck(m, t, vel, 0.35 + 0.3 * ((k * 3) % 5) / 4);
    if (b >= 4 && k % 2 === 0) pluck(m - 12, t + 0.01, vel * 0.45, 0.5, 0.7); // octave double builds
  });
}
// final hook statement: resolving figure on the big chord
[[74, 0], [78, .15], [81, .3], [86, .45]].forEach(([m, d]) => pluck(m, 17.5 + d, 0.16, 0.3 + d, 1.4));

// Bass pluck-ish sine (from bar 2) on root, adds warmth
const roots = [38, 37, 35, 31, 38, 33, 35, 31];
for (let b = 1; b < 7; b++) for (let q = 0; q < 4; q++) {
  let m = roots[b]; if (b === 6 && q >= 2) m = 33;
  const i0 = Math.floor((b * BAR + q * BEAT) * SR), len = Math.floor(BEAT * SR), f = mtof(m + 12);
  for (let n = 0; n < len; n++) { const tt = n / SR, v = 0.16 * Math.min(1, tt / 0.01) * Math.exp(-tt / 0.3) * Math.sin(2 * Math.PI * f * tt); add(L, i0 + n, v); add(R, i0 + n, v); }
}
{ const i0 = Math.floor(17.5 * SR), f = mtof(38); for (let n = 0; n < 2.5 * SR; n++) { const tt = n / SR, v = 0.2 * Math.min(1, tt / 0.01) * Math.exp(-tt / 0.9) * Math.sin(2 * Math.PI * f * tt); add(L, i0 + n, v); add(R, i0 + n, v); } }

// Kick on beats bars 2-7 (drop last beat of bar 7 for lift), one big kick on 17.5
for (let b = 1; b < 7; b++) for (let q = 0; q < 4; q++) { if (b === 6 && q === 3) continue; kick(b * BAR + q * BEAT, 0.5 + 0.03 * b); }
kick(17.5, 0.7);
// Shaker 16ths bars 2-7
for (let b = 1; b < 7; b++) for (let s = 0; s < 16; s++) { const acc = s % 4 === 2 ? 1 : s % 2 ? 0.45 : 0.7; shaker(b * BAR + s * S16, (0.05 + 0.01 * b) * acc, s % 2 ? 0.65 : 0.4); }

// Chimes at exact cue points
bell(93, 1.25, 0.10); bell(90, 4.4, 0.10); bell(93, 9.375, 0.11); bell(98, 18.125, 0.10);
bell(86, 17.5, 0.08);

// Riser 15.0 -> 17.5: filtered noise sweep + rising sine, then cut
{
  const i0 = Math.floor(15 * SR), len = Math.floor(2.5 * SR); let lp = 0, ph = 0, bp = 0;
  for (let n = 0; n < len; n++) {
    const x = n / len, env = Math.pow(x, 2.2) * (n > len - 200 ? (len - n) / 200 : 1);
    const cut = 300 + 7000 * x * x, a = 1 - Math.exp(-2 * Math.PI * cut / SR);
    lp += a * (rnd() - lp); bp = lp - (bp + 0.02 * (lp - bp));
    ph += 2 * Math.PI * (mtof(57) * Math.pow(2, x * 2)) / SR;
    const v = env * (0.22 * lp + 0.05 * Math.sin(ph) + 0.03 * Math.sin(ph * 1.5));
    add(L, i0 + n, v * (0.5 + 0.4 * Math.sin(n / SR * 9))); add(R, i0 + n, v * (0.5 - 0.4 * Math.sin(n / SR * 9)));
    add(RL, i0 + n, v * .6); add(RR, i0 + n, v * .6);
  }
}

// Mix pad through duck, send to reverb
for (let i = 0; i < N; i++) { const d = duck[i]; L[i] += PL[i] * d; R[i] += PR[i] * d; RL[i] += PL[i] * d * 0.7; RR[i] += PR[i] * d * 0.7; }

// ---- Freeverb-style reverb (8 LP-comb + 4 allpass per channel)
function reverb(inp, spread) {
  const out = new Float64Array(N), combs = [1557, 1617, 1491, 1422, 1277, 1356, 1188, 1116].map(c => Math.round((c + spread) * SR / 44100));
  const aps = [556, 441, 341, 225].map(c => Math.round((c + spread) * SR / 44100));
  const pre = Math.round(0.025 * SR);
  for (const len of combs) {
    const buf = new Float64Array(len); let idx = 0, st = 0;
    for (let i = 0; i < N; i++) { const y = buf[idx]; st = y * 0.7 + st * 0.3; buf[idx] = (i >= pre ? inp[i - pre] : 0) * 0.015 + st * 0.86; out[i] += y; idx = (idx + 1) % len; }
  }
  for (const len of aps) {
    const buf = new Float64Array(len); let idx = 0;
    for (let i = 0; i < N; i++) { const b = buf[idx], x = out[i]; out[i] = -x + b; buf[idx] = x + b * 0.5; idx = (idx + 1) % len; }
  }
  return out;
}
const WL = reverb(RL, 0), WR = reverb(RR, 23);
// gentle high-shelf-ish tame (one-pole LP blend) + master fade (natural tail, silent at 20.0)
let tl = 0, tr = 0; const out = new Float64Array(N * 2);
for (let i = 0; i < N; i++) {
  const t = i / SR; let l = L[i] + WL[i] * 1.1, r = R[i] + WR[i] * 1.1;
  const a = 0.55; tl += a * (l - tl); tr += a * (r - tr); l = 0.6 * tl + 0.4 * l; r = 0.6 * tr + 0.4 * r;
  const fi = Math.min(1, t / 0.05);
  const fo = t < 18.6 ? 1 : Math.pow(Math.cos(Math.min(1, (t - 18.6) / 1.38) * Math.PI / 2), 1.5);
  out[2 * i] = Math.tanh(l * fi * fo * 0.9); out[2 * i + 1] = Math.tanh(r * fi * fo * 0.9);
}
// write raw float WAV-less 16-bit (pre-normalization)
function writeWav(path, data) {
  const b = Buffer.alloc(44 + data.length * 2);
  b.write('RIFF', 0); b.writeUInt32LE(36 + data.length * 2, 4); b.write('WAVEfmt ', 8); b.writeUInt32LE(16, 16);
  b.writeUInt16LE(1, 20); b.writeUInt16LE(2, 22); b.writeUInt32LE(SR, 24); b.writeUInt32LE(SR * 4, 28); b.writeUInt16LE(4, 32); b.writeUInt16LE(16, 34);
  b.write('data', 36); b.writeUInt32LE(data.length * 2, 40);
  let pk = 0; for (const v of data) pk = Math.max(pk, Math.abs(v));
  const g = pk > 0.89 ? 0.89 / pk : 1;
  for (let i = 0; i < data.length; i++) b.writeInt16LE(Math.round(Math.max(-1, Math.min(1, data[i] * g)) * 32767), 44 + i * 2);
  fs.writeFileSync(path, b);
}
writeWav(process.argv[2] || 'raw.wav', out);
console.log('wrote');
