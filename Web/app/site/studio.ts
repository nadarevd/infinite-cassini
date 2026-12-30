/**
 * One 3D studio for every phone on the site.
 *
 * Starting WebGL is the expensive part: a context, the lighting, the shaders.
 * Done once per stage, it froze the page as each one scrolled into view. So a
 * single renderer draws off screen for all of them, and each stage copies its
 * picture onto an ordinary 2D canvas. It outlives the page that made it, so
 * the next page's phones start warm.
 */
import * as THREE from 'three'
import { createStudio } from '~/site/phone3d'

export interface Studio {
  light: THREE.Texture
  anisotropy: number
  /** Draws a scene and copies it to fill `to`. */
  shoot: (scene: THREE.Scene, camera: THREE.Camera, to: CanvasRenderingContext2D) => void
  /** Prepares a scene's shaders without holding up the page. */
  warm: (scene: THREE.Scene, camera: THREE.Camera) => Promise<unknown>
  /** Sends one texture to the graphics card ahead of its first frame. */
  load: (texture: THREE.Texture) => void
}

let studio: Studio | null | undefined

/** Null when the browser has no WebGL. */
export function openStudio(): Studio | null {
  if (studio !== undefined) return studio
  let renderer: THREE.WebGLRenderer
  try {
    renderer = new THREE.WebGLRenderer({ alpha: true, antialias: true, powerPreference: 'high-performance' })
  }
  catch { return studio = null }
  renderer.toneMapping = THREE.ACESFilmicToneMapping
  // Asking for errors makes the browser finish each shader on the spot.
  renderer.debug.checkShaderErrors = import.meta.dev
  const canvas = renderer.domElement
  const size = { w: 0, h: 0 }
  return studio = {
    light: createStudio(renderer),
    anisotropy: Math.min(8, renderer.capabilities.getMaxAnisotropy()),
    shoot(scene, camera, to) {
      const { width: w, height: h } = to.canvas
      if (w > size.w || h > size.h) {
        size.w = Math.max(w, size.w)
        size.h = Math.max(h, size.h)
        renderer.setSize(size.w, size.h, false)
      }
      renderer.setViewport(0, 0, w, h)
      renderer.setScissor(0, 0, w, h)
      renderer.setScissorTest(true)
      renderer.render(scene, camera)
      to.globalCompositeOperation = 'copy'
      // WebGL counts up from the bottom, so a smaller picture sits at the foot.
      to.drawImage(canvas, 0, size.h - h, w, h, 0, 0, w, h)
    },
    warm: (scene, camera) => renderer.compileAsync(scene, camera),
    load: texture => renderer.initTexture(texture),
  }
}

/** Waits for a quiet moment, so set-up is spread out instead of landing in one frame. */
export function quiet(): Promise<void> {
  return new Promise((done) => {
    if ('requestIdleCallback' in window) requestIdleCallback(() => done(), { timeout: 300 })
    else setTimeout(done, 24)
  })
}
