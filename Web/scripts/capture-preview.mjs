import { chromium } from 'playwright'
import { mkdir, rm, readdir, rename } from 'node:fs/promises'
import path from 'node:path'
import { fileURLToPath } from 'node:url'

/**
 * Marketing captures of the home page: section stills, tile detail shots, and
 * one continuous scroll recorded as video, at desktop and phone width.
 *
 * Point it at a built preview server rather than `nuxt dev`, so the shots are
 * of production output with no dev overlay:
 *
 *   npm run build && (PORT=3130 node .output/server/index.mjs &)
 *   node scripts/capture-preview.mjs
 *
 * Output lands in Web/preview, which is gitignored. The videos come out as VP8
 * .webm because that is all Playwright can record; transcode to H.264 for
 * anywhere that will not take webm (Dribbble, Keynote, iMessage).
 */
const BASE = process.env.BASE ?? 'http://localhost:3130'
const OUT = process.env.OUT ?? fileURLToPath(new URL('../preview', import.meta.url))

const DESKTOP = { width: 1440, height: 900 }
const PHONE = { width: 390, height: 844 }

/** Let the hero still, the webfonts and the first tiles settle before a shot. */
async function settle(page, ms = 2500) {
  await page.waitForLoadState('networkidle').catch(() => {})
  await page.evaluate(() => document.fonts?.ready)
  await page.waitForTimeout(ms)
}

/**
 * Scroll driven frame by frame in the page.
 *
 * `scrollIntoView` and `window.scrollTo({behavior:'smooth'})` both hand the
 * pacing to the browser, which uses a duration of its own and cannot be held
 * still at the end of a leg. This eases between two absolute offsets over a
 * duration we choose, on rAF, so the camera move reads as deliberate.
 */
const SCROLL = `(to, ms) => new Promise((done) => {
  const from = window.scrollY
  const start = performance.now()
  const step = (now) => {
    const t = Math.min(1, (now - start) / ms)
    const eased = t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2
    window.scrollTo(0, from + (to - from) * eased)
    t < 1 ? requestAnimationFrame(step) : done()
  }
  requestAnimationFrame(step)
})`

async function offsetOf(page, selector, nudge = 0) {
  return page.$eval(selector, (el, n) => window.scrollY + el.getBoundingClientRect().top + n, nudge)
}

/**
 * A section shot, in document coordinates.
 *
 * `clip` on a viewport screenshot is clamped to the viewport, so anything
 * taller than 900px came back sliced. With `fullPage` the clip is measured
 * against the document instead, so a section is captured whole however tall it
 * is. The page is parked at the top first, because the fixed header would
 * otherwise be composited into the middle of the shot.
 */
async function shoot(page, file, selector, padding = 24) {
  if (!selector) return page.screenshot({ path: path.join(OUT, file), fullPage: true })

  const target = page.locator(selector).first()
  await target.scrollIntoViewIfNeeded()
  await page.waitForTimeout(1400)

  const rect = await target.evaluate((el) => {
    const box = el.getBoundingClientRect()
    return { x: box.x + window.scrollX, y: box.y + window.scrollY, width: box.width, height: box.height }
  })
  const full = await page.evaluate(() => document.documentElement.scrollWidth)

  await page.screenshot({
    path: path.join(OUT, file),
    fullPage: true,
    clip: {
      x: Math.max(0, rect.x - padding),
      y: Math.max(0, rect.y - padding),
      width: Math.min(rect.width + padding * 2, full),
      height: rect.height + padding * 2,
    },
  })
}

async function stills(browser) {
  const context = await browser.newContext({ viewport: DESKTOP, deviceScaleFactor: 2 })
  const page = await context.newPage()
  await page.goto(BASE, { waitUntil: 'domcontentloaded' })
  await settle(page, 4000)

  // The whole page in one strip, then the sections a post would actually show.
  await shoot(page, '01-home-full.png')
  await page.evaluate(() => window.scrollTo(0, 0))
  await page.waitForTimeout(1200)
  await page.screenshot({ path: path.join(OUT, '02-hero.png') })

  await shoot(page, '03-app-tour.png', '#inside-meadow')
  await shoot(page, '04-song-showcase.png', '.song-showcase')
  await shoot(page, '05-discord-band.png', '.community-band')
  await shoot(page, '06-faq.png', '.faq-section')
  await shoot(page, '07-closing.png', '.footer-invitation')
  await shoot(page, '08-footer.png', '.meadow-footer')

  // Detail shots: the four animated tiles, mid-loop.
  const cards = page.locator('.tour-slot .card-inner')
  const count = await cards.count()
  for (let index = 0; index < count; index += 1) {
    const card = cards.nth(index)
    await card.scrollIntoViewIfNeeded()
    await page.waitForTimeout(1600)
    await card.screenshot({ path: path.join(OUT, `09-tile-${index + 1}.png`) })
  }

  await context.close()

  const phone = await browser.newContext({
    viewport: PHONE,
    deviceScaleFactor: 3,
    isMobile: true,
    hasTouch: true,
  })
  const small = await phone.newPage()
  await small.goto(BASE, { waitUntil: 'domcontentloaded' })
  await settle(small, 4000)
  await small.screenshot({ path: path.join(OUT, '10-mobile-hero.png') })
  await small.screenshot({ path: path.join(OUT, '11-mobile-full.png'), fullPage: true })
  await phone.close()
}

/** One continuous pass down the page: hold, travel, hold. No cuts. */
async function film(browser, { viewport, file, isMobile = false }) {
  const dir = path.join(OUT, '.video-tmp')
  await rm(dir, { recursive: true, force: true })
  const context = await browser.newContext({
    viewport,
    deviceScaleFactor: 1,
    isMobile,
    hasTouch: isMobile,
    recordVideo: { dir, size: viewport },
  })
  const page = await context.newPage()
  await page.goto(BASE, { waitUntil: 'domcontentloaded' })
  // The site sets `scroll-behavior: smooth`, which would fight a scroll driven
  // per frame: every `scrollTo` would start its own easing on top of ours.
  await page.addStyleTag({ content: 'html { scroll-behavior: auto !important; }' })
  await settle(page, 4500)
  await page.evaluate(() => window.scrollTo(0, 0))
  await page.waitForTimeout(2600)

  const beats = [
    ['#inside-meadow', -90, 2600, 7600],
    ['.song-showcase', -70, 2200, 4200],
    ['.community-band', -120, 1800, 2600],
    ['.faq-section', -90, 1800, 3000],
    ['.footer-invitation', -60, 1800, 3000],
  ]

  for (const [selector, nudge, travel, hold] of beats) {
    const to = await offsetOf(page, selector, nudge)
    await page.evaluate(`(${SCROLL})(${to}, ${travel})`)
    await page.waitForTimeout(hold)
  }

  await page.evaluate(`(${SCROLL})(0, 2400)`)
  await page.waitForTimeout(1600)

  await context.close()
  const [made] = await readdir(dir)
  await rename(path.join(dir, made), path.join(OUT, file))
  await rm(dir, { recursive: true, force: true })
}

const browser = await chromium.launch()
await mkdir(OUT, { recursive: true })
await stills(browser)
await film(browser, { viewport: DESKTOP, file: 'meadow-home-desktop.webm' })
await film(browser, { viewport: PHONE, file: 'meadow-home-mobile.webm', isMobile: true })
await browser.close()
console.log('captured ->', OUT)
