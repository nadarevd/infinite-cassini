#!/usr/bin/env node
// Converts the prototype's nameplate art (generators.mjs, SVG + CSS motion)
// into declarative scene JSON (docs/nameplates/SCENE-FORMAT.md).
//
//   node scripts/nameplates/export-scenes.mjs
//
// Writes, deterministically:
//   Meadow/Meadow/Resources/Nameplates/<id>.json        bundled scene per plate
//   Meadow/Meadow/Resources/Nameplates/nameplate-catalog.json  bundled catalog
//   docs/nameplates/nameplate_art.sql                    for the server lane
//
// Node built-ins only. The SVG the generators emit is a small, regular subset
// (g, path, rect, circle, ellipse, line, linearGradient, radialGradient, stop),
// so it is parsed here by hand rather than with a library.

import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { T, rng } from './generators.mjs';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(HERE, '..', '..');
const OUT_SCENES = path.join(ROOT, 'Meadow/Meadow/Resources/Nameplates');
const OUT_SQL = path.join(ROOT, 'docs/nameplates/nameplate_art.sql');

export const FORMAT = 'meadow.nameplate.scene';
export const FORMAT_VERSION = 1;
// Bump when the art of any plate changes, so cached copies are replaced.
export const ART_VERSION = 1;

// Contract ids and order. The prototype calls Thunderstorm 'thunder'; its RNG
// seed comes from the prototype id, so the art is identical.
const ORDER = ['sunset', 'snowfall', 'thunderstorm', 'aurora', 'nightstars', 'golden', 'fog',
  'clouds', 'rain', 'meadow',
  'toronto', 'chicago', 'newyork', 'baltimore', 'montreal', 'vancouver', 'seattle',
  'sanfrancisco', 'boston', 'losangeles', 'miami', 'washingtondc',
  'sakura', 'ember', 'starfield'];
const PROTO_ID = { thunderstorm: 'thunder' };
const GROUP = { Weather: 'weather', Nature: 'nature', Cities: 'city', Fantasy: 'fantasy' };
const EARNED = new Set(['sakura', 'ember', 'starfield']);
// As the server's catalog has them (CONTRACT.md, lane S).
const EARN_HINT = {
  sakura: 'Reach level 10 in Quests.',
  ember: 'Claim the Plant 25 seeds milestone in Quests.',
  starfield: 'Claim the Walk 50 km milestone in Quests.',
};

// ---------------------------------------------------------------- numbers
const r3 = n => {
  const v = Math.round(n * 1000) / 1000;
  return Object.is(v, -0) ? 0 : v;
};
const num = s => (s == null ? undefined : parseFloat(s));

// ---------------------------------------------------------------- XML
function parseXML(src) {
  const root = { tag: '#root', attrs: {}, children: [] };
  const stack = [root];
  const re = /<\s*(\/?)([a-zA-Z][\w:-]*)((?:\s+[\w:-]+\s*=\s*"[^"]*")*)\s*(\/?)>/g;
  let m;
  while ((m = re.exec(src))) {
    const [, close, tag, attrSrc, selfClose] = m;
    if (close) {
      const top = stack.pop();
      if (top.tag !== tag) throw new Error(`mismatched </${tag}> (open <${top.tag}>)`);
      continue;
    }
    const attrs = {};
    for (const a of attrSrc.matchAll(/([\w:-]+)\s*=\s*"([^"]*)"/g)) attrs[a[1]] = a[2];
    const node = { tag, attrs, children: [] };
    stack[stack.length - 1].children.push(node);
    if (!selfClose) stack.push(node);
  }
  if (stack.length !== 1) throw new Error('unclosed element');
  return root;
}

// ---------------------------------------------------------------- matrices
// [a b c d e f] as in SVG: x' = a x + c y + e, y' = b x + d y + f
const I = [1, 0, 0, 1, 0, 0];
const mul = (m, n) => [m[0] * n[0] + m[2] * n[1], m[1] * n[0] + m[3] * n[1],
  m[0] * n[2] + m[2] * n[3], m[1] * n[2] + m[3] * n[3],
  m[0] * n[4] + m[2] * n[5] + m[4], m[1] * n[4] + m[3] * n[5] + m[5]];
const apply = (m, [x, y]) => [m[0] * x + m[2] * y + m[4], m[1] * x + m[3] * y + m[5]];
function parseTransform(s) {
  let m = I;
  for (const [, fn, args] of s.matchAll(/(\w+)\s*\(([^)]*)\)/g)) {
    const a = args.trim().split(/[\s,]+/).map(Number);
    let t;
    if (fn === 'translate') t = [1, 0, 0, 1, a[0], a[1] || 0];
    else if (fn === 'scale') t = [a[0], 0, 0, a[1] ?? a[0], 0, 0];
    else if (fn === 'rotate') {
      const r = a[0] * Math.PI / 180, c = Math.cos(r), sn = Math.sin(r);
      t = [c, sn, -sn, c, 0, 0];
      if (a.length >= 3) t = mul(mul([1, 0, 0, 1, a[1], a[2]], t), [1, 0, 0, 1, -a[1], -a[2]]);
    } else if (fn === 'matrix') t = a;
    else throw new Error(`transform ${fn}`);
    m = mul(m, t);
  }
  return m;
}

// ---------------------------------------------------------------- path data
// Same grammar the Swift parser accepts (NameplatePathParser.swift).
export function parsePath(d) {
  const toks = d.match(/[MmLlHhVvCcSsQqTtAaZz]|[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?/g) || [];
  let i = 0, cmd = null;
  const segs = [];
  let x = 0, y = 0, sx = 0, sy = 0, lc = null, lq = null;
  const n = () => parseFloat(toks[i++]);
  const flag = () => {
    // arc flags may be packed ("011") by some writers; split them.
    const t = toks[i];
    if (t.length > 1 && /^[01]/.test(t)) { toks[i] = t.slice(1); return +t[0]; }
    i++; return +t;
  };
  while (i < toks.length) {
    if (/[a-zA-Z]/.test(toks[i])) cmd = toks[i++];
    else if (cmd == null) throw new Error('path must start with a command');
    const rel = cmd === cmd.toLowerCase();
    const C = cmd.toUpperCase();
    const ox = rel ? x : 0, oy = rel ? y : 0;
    if (C === 'Z') { segs.push(['Z']); x = sx; y = sy; lc = lq = null; continue; }
    if (C === 'M') { x = ox + n(); y = oy + n(); sx = x; sy = y; segs.push(['M', x, y]); cmd = rel ? 'l' : 'L'; lc = lq = null; continue; }
    if (C === 'L') { x = ox + n(); y = oy + n(); segs.push(['L', x, y]); lc = lq = null; continue; }
    if (C === 'H') { x = ox + n(); segs.push(['L', x, y]); lc = lq = null; continue; }
    if (C === 'V') { y = oy + n(); segs.push(['L', x, y]); lc = lq = null; continue; }
    if (C === 'C' || C === 'S') {
      let x1, y1;
      if (C === 'C') { x1 = ox + n(); y1 = oy + n(); } else if (lc) { x1 = 2 * x - lc[0]; y1 = 2 * y - lc[1]; } else { x1 = x; y1 = y; }
      const x2 = ox + n(), y2 = oy + n(), ex = ox + n(), ey = oy + n();
      segs.push(['C', x, y, x1, y1, x2, y2, ex, ey]); lc = [x2, y2]; lq = null; x = ex; y = ey; continue;
    }
    if (C === 'Q' || C === 'T') {
      let x1, y1;
      if (C === 'Q') { x1 = ox + n(); y1 = oy + n(); } else if (lq) { x1 = 2 * x - lq[0]; y1 = 2 * y - lq[1]; } else { x1 = x; y1 = y; }
      const ex = ox + n(), ey = oy + n();
      segs.push(['Q', x, y, x1, y1, ex, ey]); lq = [x1, y1]; lc = null; x = ex; y = ey; continue;
    }
    if (C === 'A') {
      const rx = n(), ry = n(), rot = n(), large = flag(), sweep = flag(), ex = ox + n(), ey = oy + n();
      segs.push(['A', x, y, rx, ry, rot, large, sweep, ex, ey]); x = ex; y = ey; lc = lq = null; continue;
    }
    throw new Error(`path command ${cmd}`);
  }
  return segs;
}

// Points along the outline, for a tight bounding box (fill-box).
function pathPoints(d) {
  const pts = [];
  for (const s of parsePath(d)) {
    if (s[0] === 'M' || s[0] === 'L') pts.push([s[1], s[2]]);
    else if (s[0] === 'C') {
      const [, x0, y0, x1, y1, x2, y2, x3, y3] = s;
      for (let k = 1; k <= 24; k++) {
        const t = k / 24, u = 1 - t;
        pts.push([u * u * u * x0 + 3 * u * u * t * x1 + 3 * u * t * t * x2 + t * t * t * x3,
          u * u * u * y0 + 3 * u * u * t * y1 + 3 * u * t * t * y2 + t * t * t * y3]);
      }
    } else if (s[0] === 'Q') {
      const [, x0, y0, x1, y1, x2, y2] = s;
      for (let k = 1; k <= 24; k++) {
        const t = k / 24, u = 1 - t;
        pts.push([u * u * x0 + 2 * u * t * x1 + t * t * x2, u * u * y0 + 2 * u * t * y1 + t * t * y2]);
      }
    } else if (s[0] === 'A') {
      for (const p of arcPoints(...s.slice(1))) pts.push(p);
    }
  }
  return pts;
}

// SVG arc (endpoint form) sampled through its centre form.
function arcPoints(x1, y1, rx, ry, rotDeg, large, sweep, x2, y2) {
  if (rx === 0 || ry === 0) return [[x2, y2]];
  rx = Math.abs(rx); ry = Math.abs(ry);
  const phi = rotDeg * Math.PI / 180, cp = Math.cos(phi), sp = Math.sin(phi);
  const dx = (x1 - x2) / 2, dy = (y1 - y2) / 2;
  const x1p = cp * dx + sp * dy, y1p = -sp * dx + cp * dy;
  const lam = (x1p * x1p) / (rx * rx) + (y1p * y1p) / (ry * ry);
  if (lam > 1) { rx *= Math.sqrt(lam); ry *= Math.sqrt(lam); }
  let num = rx * rx * ry * ry - rx * rx * y1p * y1p - ry * ry * x1p * x1p;
  num = Math.max(0, num);
  let co = Math.sqrt(num / (rx * rx * y1p * y1p + ry * ry * x1p * x1p));
  if (large === sweep) co = -co;
  const cxp = co * rx * y1p / ry, cyp = -co * ry * x1p / rx;
  const cx = cp * cxp - sp * cyp + (x1 + x2) / 2, cy = sp * cxp + cp * cyp + (y1 + y2) / 2;
  const ang = (ux, uy, vx, vy) => Math.atan2(ux * vy - uy * vx, ux * vx + uy * vy);
  const th1 = ang(1, 0, (x1p - cxp) / rx, (y1p - cyp) / ry);
  let dth = ang((x1p - cxp) / rx, (y1p - cyp) / ry, (-x1p - cxp) / rx, (-y1p - cyp) / ry);
  if (!sweep && dth > 0) dth -= 2 * Math.PI;
  if (sweep && dth < 0) dth += 2 * Math.PI;
  const pts = [];
  for (let k = 1; k <= 32; k++) {
    const th = th1 + dth * k / 32;
    const px = rx * Math.cos(th), py = ry * Math.sin(th);
    pts.push([cp * px - sp * py + cx, sp * px + cp * py + cy]);
  }
  return pts;
}

// ---------------------------------------------------------------- styles
const INHERITED = ['fill', 'stroke', 'strokeWidth', 'lineCap', 'lineJoin'];
function paint(v) {
  if (v == null) return undefined;
  const m = /^url\(#([\w-]+)\)$/.exec(v);
  if (m) return { gradient: m[1] };
  if (v === 'none') return 'none';
  if (/^#[0-9a-fA-F]{3,8}$/.test(v)) return v.toLowerCase();
  throw new Error(`paint ${v}`);
}
function styleOf(attrs) {
  const s = {};
  if (attrs.fill != null) s.fill = paint(attrs.fill);
  if (attrs.stroke != null) s.stroke = paint(attrs.stroke);
  if (attrs['stroke-width'] != null) s.strokeWidth = r3(num(attrs['stroke-width']));
  if (attrs['stroke-linecap'] != null) s.lineCap = attrs['stroke-linecap'];
  if (attrs['stroke-linejoin'] != null) s.lineJoin = attrs['stroke-linejoin'];
  if (attrs.opacity != null) s.opacity = r3(num(attrs.opacity));
  if (attrs['fill-opacity'] != null) s.fillOpacity = r3(num(attrs['fill-opacity']));
  if (attrs['stroke-opacity'] != null) s.strokeOpacity = r3(num(attrs['stroke-opacity']));
  return s;
}

// ---------------------------------------------------------------- animations
// Defaults and timing exactly as the prototype's CSS (KEYFRAMES_CSS).
const KINDS = {
  drift: { ease: 'linear', params: { w: 200 } },
  fall: { ease: 'linear', params: { dx: 0, dy: 70, r: 0 } },
  twinkle: { ease: 'linear', params: {} },
  sway: { ease: 'ease-in-out', params: { s: 3 } },
  bob: { ease: 'ease-in-out', params: { b: 2 } },
  ripple: { ease: 'linear', params: {} },
  rise: { ease: 'linear', params: { dx: 0, dy: -24 } },
  flash: { ease: 'linear', params: {} },
  blink: { ease: 'linear', params: {} },
  pulse: { ease: 'ease-in-out', params: { lo: 0.5 } },
  fly: { ease: 'linear', params: { w: 240 } },
  shimmer: { ease: 'linear', params: {} },
  curtain: { ease: 'ease-in-out', params: { x: 6, k: 6 } },
  flame: { ease: 'linear', params: {} },
  rays: { ease: 'linear', params: {} },
  cyc: { ease: 'ease-in-out', params: {} },
  cycs: { ease: 'ease-in-out', params: {} },
  slide: { ease: 'linear', params: {} },
  gust: { ease: 'linear', params: {} },
  shoot: { ease: 'linear', params: {} },
};
const secs = v => parseFloat(v); // "6s", "-2.5s"
const degs = v => (v === '' || v == null ? 0 : parseFloat(v));

function animationOf(attrs, bbox) {
  const cls = (attrs.class || '').split(/\s+/);
  if (!cls.includes('a')) return undefined;
  const style = {};
  for (const decl of (attrs.style || '').split(';')) {
    const k = decl.indexOf(':');
    if (k > 0) style[decl.slice(0, k).trim()] = decl.slice(k + 1).trim();
  }
  const kind = style['animation-name'];
  const spec = KINDS[kind];
  if (!spec) throw new Error(`animation ${kind}`);
  const v = name => style[`--${name}`];
  const anim = { kind, dur: secs(v('d') ?? '6s'), delay: secs(v('dl') ?? '0s'), ease: spec.ease };
  const params = {};
  for (const [p, def] of Object.entries(spec.params)) {
    const raw = v(p);
    params[p] = raw == null ? def : (p === 'r' || p === 's') ? degs(raw) : parseFloat(raw);
  }
  if (kind === 'cyc' || kind === 'cycs') anim.colors = ['c1', 'c2', 'c3', 'c4'].map(c => v(c).toLowerCase());
  if (Object.keys(params).length) anim.params = params;
  // transform-origin: explicit (view-box, local units) or the fill-box
  // centre, or its bottom centre for `.ob`.
  const to = style['transform-origin'];
  if (to) {
    const [ox, oy] = to.split(/\s+/).map(parseFloat);
    anim.origin = [r3(ox), r3(oy)];
  } else if (bbox) {
    const ob = cls.includes('ob');
    anim.origin = [r3((bbox[0] + bbox[2]) / 2), r3(ob ? bbox[3] : (bbox[1] + bbox[3]) / 2)];
  } else anim.origin = [0, 0];
  return anim;
}

// ---------------------------------------------------------------- nodes
function shapeGeometry(el) {
  const a = el.attrs;
  switch (el.tag) {
    case 'path': return { t: 'path', d: a.d.replace(/\s+/g, ' ').trim() };
    case 'line': return { t: 'path', d: `M${a.x1} ${a.y1}L${a.x2} ${a.y2}` };
    case 'rect': {
      const g = { t: 'rect', x: r3(num(a.x) || 0), y: r3(num(a.y) || 0), w: r3(num(a.width)), h: r3(num(a.height)) };
      const rx = num(a.rx), ry = num(a.ry);
      if (rx || ry) { g.rx = r3(rx ?? ry); g.ry = r3(ry ?? rx); }
      return g;
    }
    case 'circle': return { t: 'circle', cx: r3(num(a.cx) || 0), cy: r3(num(a.cy) || 0), r: r3(num(a.r)) };
    case 'ellipse': return { t: 'ellipse', cx: r3(num(a.cx) || 0), cy: r3(num(a.cy) || 0), rx: r3(num(a.rx)), ry: r3(num(a.ry)) };
    default: return null;
  }
}
function localPoints(geo) {
  switch (geo.t) {
    case 'path': return pathPoints(geo.d);
    case 'rect': return [[geo.x, geo.y], [geo.x + geo.w, geo.y + geo.h]];
    case 'circle': return [[geo.cx - geo.r, geo.cy - geo.r], [geo.cx + geo.r, geo.cy + geo.r]];
    case 'ellipse': {
      const pts = [];
      for (let k = 0; k < 64; k++) { const t = k / 64 * 2 * Math.PI; pts.push([geo.cx + geo.rx * Math.cos(t), geo.cy + geo.ry * Math.sin(t)]); }
      return pts;
    }
  }
}
const grow = (b, [x, y]) => { b[0] = Math.min(b[0], x); b[1] = Math.min(b[1], y); b[2] = Math.max(b[2], x); b[3] = Math.max(b[3], y); };

// Returns { node, points } where points are in the parent's coordinates.
function convert(el) {
  const transform = el.attrs.transform ? parseTransform(el.attrs.transform) : null;
  let node, pts = [];
  if (el.tag === 'g') {
    const children = [];
    for (const c of el.children) {
      const r = convert(c);
      if (!r) continue;
      children.push(r.node);
      pts.push(...r.points);
    }
    node = { t: 'g', children };
  } else {
    node = shapeGeometry(el);
    if (!node) throw new Error(`element <${el.tag}>`);
    pts = localPoints(node);
  }
  Object.assign(node, styleOf(el.attrs));
  if (transform) node.transform = transform.map(r3);
  let bbox = null;
  if (pts.length) { bbox = [Infinity, Infinity, -Infinity, -Infinity]; pts.forEach(p => grow(bbox, p)); }
  const anim = animationOf(el.attrs, bbox);
  if (anim) node.anim = anim;
  return { node, points: transform ? pts.map(p => apply(transform, p)) : pts };
}

function gradientOf(el) {
  const a = el.attrs;
  const stops = el.children.filter(c => c.tag === 'stop').map(s => {
    const st = { o: r3(num(s.attrs.offset)), c: s.attrs['stop-color'].toLowerCase() };
    if (s.attrs['stop-opacity'] != null) st.a = r3(num(s.attrs['stop-opacity']));
    return st;
  });
  const units = a.gradientUnits === 'userSpaceOnUse' ? 'user' : 'bbox';
  if (el.tag === 'linearGradient') {
    return { type: 'linear', units, x1: num(a.x1) ?? 0, y1: num(a.y1) ?? 0, x2: num(a.x2) ?? 1, y2: num(a.y2) ?? 0, stops };
  }
  return { type: 'radial', units, cx: num(a.cx) ?? 0.5, cy: num(a.cy) ?? 0.5, r: num(a.r) ?? 0.5, stops };
}

export function sceneFor(theme, id) {
  const seed = [...theme.id].reduce((a, c) => a * 31 + c.charCodeAt(0), 7);
  const art = theme.art(rng(seed));
  const defs = parseXML(art.defs);
  const gradients = {};
  for (const g of defs.children) gradients[g.attrs.id] = gradientOf(g);
  const body = parseXML(`<g>${art.body}</g>`).children[0];
  const root = convert(body).node;
  // every referenced gradient must exist
  const walk = n => {
    for (const k of ['fill', 'stroke']) if (n[k]?.gradient && !gradients[n[k].gradient]) throw new Error(`${id}: missing gradient ${n[k].gradient}`);
    (n.children || []).forEach(walk);
  };
  walk(root);
  return {
    format: FORMAT, version: FORMAT_VERSION, id, name: theme.name,
    base: theme.base.toLowerCase(), loop: theme.loop, size: [200, 56],
    gradients, root,
  };
}

// ---------------------------------------------------------------- main
function main() {
  fs.mkdirSync(OUT_SCENES, { recursive: true });
  const catalog = [];
  const sql = [
    '-- Nameplate art: declarative scene data (docs/nameplates/SCENE-FORMAT.md).',
    '-- Generated by scripts/nameplates/export-scenes.mjs in infinite-cassini. Do not edit by hand.',
    `-- Scene format ${FORMAT} v${FORMAT_VERSION}, art_version ${ART_VERSION}.`,
    'BEGIN;',
  ];
  ORDER.forEach((id, i) => {
    const theme = T.find(t => t.id === (PROTO_ID[id] || id));
    if (!theme) throw new Error(`no theme for ${id}`);
    const scene = sceneFor(theme, id);
    const json = JSON.stringify(scene);
    fs.writeFileSync(path.join(OUT_SCENES, `${id}.json`), json + '\n');
    catalog.push({
      id, name: theme.name, grp: GROUP[theme.group],
      availability: EARNED.has(id) ? 'earned' : 'free',
      earn_hint: EARN_HINT[id] ?? null,
      sort: (i + 1) * 10, art_version: ART_VERSION,
    });
    sql.push(`UPDATE nameplate_catalog SET art = '${json.replace(/'/g, "''")}'::jsonb, art_version = ${ART_VERSION} WHERE id = '${id}';`);
  });
  sql.push('COMMIT;', '');
  fs.writeFileSync(path.join(OUT_SCENES, 'nameplate-catalog.json'), JSON.stringify(catalog, null, 1) + '\n');
  fs.mkdirSync(path.dirname(OUT_SQL), { recursive: true });
  fs.writeFileSync(OUT_SQL, sql.join('\n'));
  const sizes = ORDER.map(id => fs.statSync(path.join(OUT_SCENES, `${id}.json`)).size);
  console.log(`wrote ${ORDER.length} scenes (${(sizes.reduce((a, b) => a + b) / 1024).toFixed(0)} KB, largest ${(Math.max(...sizes) / 1024).toFixed(0)} KB), catalog, SQL`);
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) main();
