#!/usr/bin/env node
// Meadow trailer renderer: headless Chromium + Three.js -> PNG frames -> ffmpeg MP4.
// Usage:
//   node render/render.cjs                       full render (0..1199) + encode trailer_silent.mp4
//   node render/render.cjs --from 0 --to 1199 --step 10 --contact   preview every 10th frame + contact sheet
//   node render/render.cjs --times 0.5,1.5,3 --out preview           specific times into render/preview/
//   flags: --no-encode, --gl swiftshader, --headed
const http = require('http');
const fs = require('fs');
const path = require('path');
const { execFileSync } = require('child_process');

const ROOT = path.resolve(__dirname, '..'); // trailer/
const PW_PATH = '/Users/dnadarevic/personal/infinite-cassini/Web/node_modules/playwright';
const { chromium } = require(PW_PATH);
const ffmpeg = require(path.join(ROOT, 'node_modules/ffmpeg-static'));

const args = process.argv.slice(2);
const arg = (k, d) => { const i = args.indexOf('--' + k); return i >= 0 ? args[i + 1] : d; };
const flag = (k) => args.includes('--' + k);
const FROM = parseInt(arg('from', '0'), 10), TO = parseInt(arg('to', '1199'), 10), STEP = parseInt(arg('step', '1'), 10);
const TIMES = arg('times', null);
const OUT = path.join(__dirname, arg('out', TIMES ? 'preview' : 'frames'));
const GL = arg('gl', 'metal');
const full = !TIMES && FROM === 0 && TO === 1199 && STEP === 1;

const MIME = { '.html': 'text/html', '.js': 'text/javascript', '.svg': 'image/svg+xml', '.jpg': 'image/jpeg', '.png': 'image/png', '.json': 'application/json' };
function serve() {
  return new Promise((res) => {
    const srv = http.createServer((req, resp) => {
      const u = new URL(req.url, 'http://x');
      if (u.pathname === '/__count') {
        const dir = path.join(ROOT, 'clips', path.basename(u.searchParams.get('clip') || ''));
        let n = 0; try { n = fs.readdirSync(dir).filter((f) => /^frame_\d+\.jpg$/.test(f)).length; } catch {}
        resp.end(String(n)); return;
      }
      const p = path.join(ROOT, decodeURIComponent(u.pathname));
      if (!p.startsWith(ROOT)) { resp.statusCode = 403; resp.end(); return; }
      fs.readFile(p, (err, data) => {
        if (err) { resp.statusCode = 404; resp.end(); return; }
        resp.setHeader('Content-Type', MIME[path.extname(p)] || 'application/octet-stream');
        resp.end(data);
      });
    });
    srv.listen(0, '127.0.0.1', () => res(srv));
  });
}

async function launch(gl) {
  const flags = ['--ignore-gpu-blocklist', '--enable-gpu-rasterization', '--disable-background-timer-throttling', '--disable-renderer-backgrounding', '--force-color-profile=srgb', '--hide-scrollbars'];
  if (gl === 'metal') flags.push('--use-angle=metal', '--use-gl=angle', '--enable-gpu');
  else if (gl === 'swiftshader') flags.push('--use-angle=swiftshader', '--use-gl=angle', '--enable-unsafe-swiftshader');
  return chromium.launch({ headless: !flag('headed'), channel: 'chromium', args: flags });
}

(async () => {
  fs.mkdirSync(OUT, { recursive: true });
  const srv = await serve();
  const port = srv.address().port;
  let browser = await launch(GL), page, info;
  const open = async () => {
    page = await browser.newPage({ viewport: { width: 1920, height: 1080 }, deviceScaleFactor: 1 });
    page.on('console', (m) => { if (m.type() === 'error' || m.type() === 'warning') console.log('[page]', m.text()); });
    page.on('pageerror', (e) => console.log('[pageerror]', e.message));
    await page.goto(`http://127.0.0.1:${port}/render/index.html`);
    await page.waitForFunction(() => window.ready, null, { timeout: 60000 });
    await page.evaluate(() => window.ready);
    return page.evaluate(() => window.glInfo);
  };
  try { info = await open(); } catch (e) { info = null; console.log('launch failed:', e.message); }
  if (!info || /swiftshader/i.test(info) && GL === 'metal') {
    console.log('GPU WebGL unavailable (' + info + '), falling back to swiftshader');
    await browser.close();
    browser = await launch('swiftshader');
    info = await open();
  }
  console.log('WebGL renderer:', info);
  console.log('clips:', JSON.stringify(await page.evaluate(() => window.clipCount)));

  let frames = [];
  if (TIMES) frames = TIMES.split(',').map((s) => Math.min(1199, Math.round(parseFloat(s) * 60)));
  else for (let f = FROM; f <= TO; f += STEP) frames.push(f);

  const t0 = Date.now();
  const written = [];
  for (let k = 0; k < frames.length; k++) {
    const f = frames[k];
    await page.evaluate(async (i) => { await window.prepareFrame(i); window.renderFrame(i); }, f);
    const file = TIMES ? path.join(OUT, `t_${(f / 60).toFixed(2)}.png`) : path.join(OUT, `${String(f).padStart(4, '0')}.png`);
    await page.screenshot({ path: file, type: 'png' });
    written.push(file);
    if (k % 30 === 0 || k === frames.length - 1) {
      const el = (Date.now() - t0) / 1000;
      console.log(`frame ${f} (${k + 1}/${frames.length}) ${el.toFixed(1)}s, eta ${((el / (k + 1)) * (frames.length - k - 1)).toFixed(0)}s`);
    }
  }
  await browser.close();
  srv.close();

  if (flag('contact') || TIMES) {
    const listFile = path.join(OUT, '_contact.txt');
    fs.writeFileSync(listFile, written.map((f) => `file '${f}'`).join('\n'));
    const cols = 4, rows = Math.ceil(written.length / cols);
    execFileSync(ffmpeg, ['-y', '-loglevel', 'error', '-f', 'concat', '-safe', '0', '-i', listFile, '-vf', `scale=480:270,tile=${cols}x${rows}:padding=4:color=white`, '-frames:v', '1', path.join(OUT, 'contact.png')]);
    console.log('contact sheet:', path.join(OUT, 'contact.png'));
  }
  if (full && !flag('no-encode')) {
    const mp4 = path.join(__dirname, 'trailer_silent.mp4');
    execFileSync(ffmpeg, ['-y', '-loglevel', 'error', '-r', '60', '-start_number', '0', '-i', path.join(OUT, '%04d.png'), '-frames:v', '1200', '-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-crf', '16', '-preset', 'slow', '-movflags', '+faststart', mp4], { stdio: 'inherit' });
    console.log('wrote', mp4);
  }
})().catch((e) => { console.error(e); process.exit(1); });
