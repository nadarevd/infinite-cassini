/**
 * An iPhone drawn in code, in burgundy, so the site can turn it, light it and
 * run Meadow on its screen without shipping a video per scene.
 *
 * Built at one unit per centimetre from the size of a 6.3in Pro. Solid parts
 * are lofts: an outline swept through a list of (inset, height) steps, which
 * gives smooth normals all the way round, and that is what makes the metal
 * catch light like metal. The mark on the back is Meadow's, not Apple's.
 */
import * as THREE from 'three'
import { SVGLoader } from 'three/examples/jsm/loaders/SVGLoader.js'

export const PHONE_W = 7.15
export const PHONE_H = 14.96
const DEPTH = 0.85
const EDGE = 0.15
const SCREEN_W = 6.6
const SCREEN_H = SCREEN_W * (2868 / 1320)
/** Air between stacked flat layers, so they never fight for the same depth. */
const GAP = 0.006

const NOTE = 'M541.956 163.36C638.664 198.688 720.1 249.913 762.516 324.101C801.538 392.99 799.841 474.245 752.337 544.899C743.854 465.411 704.83 405.353 645.451 368.26C618.304 350.597 591.159 339.998 565.71 334.699V663.245C565.71 749.799 513.114 818.686 435.071 843.418C355.329 869.914 278.982 834.584 262.016 769.229C245.05 703.873 294.251 640.285 372.296 613.789C428.284 594.356 482.576 603.19 514.811 633.219V209.286C514.811 182.791 528.386 159.828 541.956 163.36Z'
const LEAF = 'M515 498C484.555 438.903 450.366 410.449 394.516 391.111C328.844 368.085 284.097 299.919 265 204C335.194 218.042 399.426 252.852 445.612 309.234C485.925 357.656 507.079 422.712 515 498Z'

/** Rounded rectangle with Apple-style continuous corners, counter-clockwise. */
function outline(w: number, h: number, r: number, steps = 20): THREE.Vector2[] {
  const e = Math.min(r * 1.2, w / 2, h / 2)
  const n = r * 1.2 > Math.min(w, h) / 2 ? 2 : 2.4
  const points: THREE.Vector2[] = []
  const corners: [number, number, number][] = [[1, 1, 0], [-1, 1, 1], [-1, -1, 2], [1, -1, 3]]
  for (const [sx, sy, q] of corners) {
    for (let i = 0; i <= steps; i++) {
      const t = (i / steps) * (Math.PI / 2)
      const c = Math.cos(t) ** (2 / n)
      const s = Math.sin(t) ** (2 / n)
      const [ax, ay] = q % 2 === 0 ? [c, s] : [s, c]
      points.push(new THREE.Vector2(sx * (w / 2 - e + e * ax), sy * (h / 2 - e + e * ay)))
    }
  }
  return points.filter((p, i) => p.distanceTo(points[(i + 1) % points.length]!) > 1e-5)
}

function inset(points: THREE.Vector2[], by: number): THREE.Vector2[] {
  if (!by) return points
  return points.map((p, i) => {
    const a = points[(i - 1 + points.length) % points.length]!
    const b = points[(i + 1) % points.length]!
    const d = b.clone().sub(a).normalize()
    return new THREE.Vector2(p.x - d.y * by, p.y + d.x * by)
  })
}

function loft(points: THREE.Vector2[], profile: [number, number][]): THREE.BufferGeometry {
  const n = points.length
  const position: number[] = []
  const index: number[] = []
  for (const [by, z] of profile) for (const p of inset(points, by)) position.push(p.x, p.y, z)
  for (let r = 0; r < profile.length - 1; r++) {
    for (let i = 0; i < n; i++) {
      const j = (i + 1) % n
      const a = r * n + i, b = r * n + j, c = (r + 1) * n + i, d = (r + 1) * n + j
      index.push(a, b, d, a, d, c)
    }
  }
  const g = new THREE.BufferGeometry()
  g.setAttribute('position', new THREE.Float32BufferAttribute(position, 3))
  g.setIndex(index)
  g.computeVertexNormals()
  return g
}

/** Quarter-round steps from a wall at `z0` up to a face at `z0 + r`. */
function round(r: number, z0: number, steps = 8): [number, number][] {
  return Array.from({ length: steps + 1 }, (_, i) => {
    const t = (i / steps) * (Math.PI / 2)
    return [r * (1 - Math.cos(t)), z0 + r * Math.sin(t)] as [number, number]
  })
}

function face(points: THREE.Vector2[]) { return new THREE.ShapeGeometry(new THREE.Shape(points)) }

function materials() {
  return {
    metal: new THREE.MeshPhysicalMaterial({ color: 0x74182f, metalness: 1, roughness: 0.34, clearcoat: 0.25, clearcoatRoughness: 0.35 }),
    back: new THREE.MeshPhysicalMaterial({ color: 0x6e152b, metalness: 0.7, roughness: 0.44, clearcoat: 0.3, clearcoatRoughness: 0.5 }),
    panel: new THREE.MeshPhysicalMaterial({ color: 0x5a0f22, metalness: 0.45, roughness: 0.5, clearcoat: 0.55, clearcoatRoughness: 0.4 }),
    bezel: new THREE.MeshPhysicalMaterial({ color: 0x020302, roughness: 0.12, clearcoat: 1, clearcoatRoughness: 0.04 }),
    lens: new THREE.MeshPhysicalMaterial({ color: 0x020305, roughness: 0.06, clearcoat: 1, clearcoatRoughness: 0.02, iridescence: 0.7, iridescenceIOR: 1.6 }),
    lensRing: new THREE.MeshStandardMaterial({ color: 0x121815, metalness: 0.9, roughness: 0.35 }),
    /** Flat white: ink on the glass, not metal, so no light changes it. */
    mark: new THREE.MeshBasicMaterial({ color: 0xffffff, toneMapped: false }),
    flash: new THREE.MeshPhysicalMaterial({ color: 0xfff6e0, roughness: 0.35, emissive: 0x55503f, clearcoat: 1 }),
  }
}

export interface Phone {
  group: THREE.Group
  setScreen: (texture: THREE.Texture) => void
}

let model: THREE.Group | undefined

/** Every phone shares one model; only the picture on its screen is its own. */
export function createPhone(): Phone {
  model ??= buildPhone()
  const group = model.clone()
  const screen = new THREE.MeshBasicMaterial({ color: 0xffffff, toneMapped: false })
  ;(group.getObjectByName('screen') as THREE.Mesh).material = screen
  return { group, setScreen(texture) { screen.map = texture; screen.needsUpdate = true } }
}

function buildPhone(): THREE.Group {
  const m = materials()
  const group = new THREE.Group()
  const add = (g: THREE.BufferGeometry, mat: THREE.Material, parent: THREE.Object3D = group) => {
    const mesh = new THREE.Mesh(g, mat)
    parent.add(mesh)
    return mesh
  }

  const body = outline(PHONE_W, PHONE_H, 1.24, 28)
  const half = DEPTH / 2
  const front = round(EDGE, half - EDGE)
  add(loft(body, [...front.map(([i, z]) => [i, -z] as [number, number]).reverse(), ...front]), m.metal)

  // Front: black glass edge to edge, the screen, then a coat that only adds light.
  add(face(inset(body, EDGE)), m.bezel).position.z = half
  const screenGeometry = face(outline(SCREEN_W, SCREEN_H, 0.95, 24))
  const uv = screenGeometry.attributes.uv!
  const pos = screenGeometry.attributes.position!
  for (let i = 0; i < uv.count; i++) uv.setXY(i, pos.getX(i) / SCREEN_W + 0.5, pos.getY(i) / SCREEN_H + 0.5)
  const screen = add(screenGeometry, m.bezel)
  screen.name = 'screen'
  screen.position.z = half + GAP
  const glare = new THREE.MeshPhysicalMaterial({
    color: 0x000000, roughness: 0.08, transparent: true, blending: THREE.AdditiveBlending, depthWrite: false, envMapIntensity: 0.4,
  })
  add(screenGeometry, glare).position.z = half + GAP * 2

  // Back, built facing +z and then turned round.
  const back = new THREE.Group()
  back.rotation.y = Math.PI
  group.add(back)
  add(face(inset(body, EDGE)), m.back, back).position.z = half
  const panel = add(loft(outline(6.5, 9.7, 0.95), [[0, 0], [0.03, 0.02]]), m.panel, back)
  panel.position.set(0, -2.2, half)
  const panelFace = add(face(inset(outline(6.5, 9.7, 0.95), 0.03)), m.panel, back)
  panelFace.position.set(0, -2.2, half + 0.02)

  const paths = new SVGLoader().parse(`<svg xmlns="http://www.w3.org/2000/svg"><path d="${NOTE}"/><path d="${LEAF}"/></svg>`).paths
  const mark = new THREE.Group()
  for (const path of paths) for (const shape of path.toShapes()) add(new THREE.ShapeGeometry(shape, 24), m.mark, mark)
  // SVG's y runs down, so the mark is flipped; both sides must then draw.
  m.mark.side = THREE.DoubleSide
  const k = 1.75 / 690
  mark.scale.set(k, -k, k)
  mark.position.set(-515 * k, -1.5 + 508 * k, half + 0.02 + GAP)
  back.add(mark)

  // Camera plateau.
  const island = new THREE.Group()
  island.position.set(0, PHONE_H / 2 - 2.32, half)
  back.add(island)
  const plateau = outline(6.62, 3.95, 1.28, 24)
  add(loft(plateau, [[-0.1, 0], [-0.03, 0.03], [0, 0.08], ...round(0.09, 0.12)]), m.back, island)
  add(face(inset(plateau, 0.09)), m.back, island).position.z = 0.21
  for (const [x, y] of [[-2.05, 0.93], [-2.05, -0.93], [-0.42, 0]] as const) {
    const lens = new THREE.Group()
    lens.position.set(x, y, 0.2)
    island.add(lens)
    const circle = outline(1.62, 1.62, 0.81, 24)
    add(loft(circle, [[0, 0], [0, 0.13], ...round(0.05, 0.13, 5), [0.13, 0.18], [0.15, 0.14]]), m.metal, lens)
    add(new THREE.CircleGeometry(0.69, 64), m.lens, lens).position.z = 0.145
    for (const [r, w, z] of [[0.5, 0.035, 0.15], [0.35, 0.03, 0.152]] as const) {
      add(new THREE.RingGeometry(r - w, r, 64), m.lensRing, lens).position.z = z
    }
    const dome = add(new THREE.SphereGeometry(0.3, 32, 16, 0, Math.PI * 2, 0, Math.PI / 2), m.lens, lens)
    dome.rotation.x = Math.PI / 2
    dome.scale.set(1, 0.18, 1)
    dome.position.z = 0.15
  }
  const flash = add(new THREE.CircleGeometry(0.31, 48), m.flash, island)
  flash.position.set(2.3, 0.98, 0.21 + GAP)
  const lidar = add(new THREE.CircleGeometry(0.31, 48), m.lens, island)
  lidar.position.set(2.3, -0.98, 0.21 + GAP)
  add(new THREE.CircleGeometry(0.05, 20), m.bezel, island).position.set(2.3, 0, 0.21 + GAP)

  // Side buttons: [side, height up the phone, length, how proud it stands].
  for (const [side, y, length, proud] of [[-1, 4.45, 0.75, 0.05], [-1, 3.1, 1.2, 0.05], [-1, 1.65, 1.2, 0.05], [1, 2.6, 1.95, 0.05], [1, -1.5, 1.4, 0.012]] as const) {
    const button = add(loft(outline(0.3, length, 0.13, 8), [[0, -0.05], ...round(0.03, proud - 0.03, 4), [0.149, proud]]), m.metal)
    button.position.set(side * (PHONE_W / 2), y, 0)
    button.rotation.y = side * (Math.PI / 2)
  }

  return group
}

/**
 * A photographer's studio for reflections: tall softboxes either side, one
 * overhead, and a low green bounce so the phone sits in Meadow's light.
 */
export function createStudio(renderer: THREE.WebGLRenderer): THREE.Texture {
  const scene = new THREE.Scene()
  scene.background = new THREE.Color(0x0a100c)
  const box = (color: number, power: number, w: number, h: number, at: [number, number, number]) => {
    const mesh = new THREE.Mesh(
      new THREE.PlaneGeometry(w, h),
      new THREE.MeshBasicMaterial({ color: new THREE.Color(color).multiplyScalar(power), side: THREE.DoubleSide }),
    )
    mesh.position.set(...at)
    mesh.lookAt(0, 0, 0)
    scene.add(mesh)
  }
  box(0xfff2f4, 5, 3, 12, [-10, 2, 3])
  box(0xffe9ec, 2.2, 2, 12, [10, 1, 5])
  box(0xf2fff6, 5, 9, 5, [0, 11, 3])
  box(0xffffff, 2.2, 7, 7, [-5, 5, 12])
  // Behind the camera, dim and graded, so a phone seen flat on is not black.
  box(0xffffff, 0.75, 16, 7, [0, 7, 15])
  box(0xe9fff0, 0.32, 18, 9, [0, -2, 16])
  box(0x4ddb80, 1.4, 14, 4, [0, -10, 4])
  box(0xffe0e6, 1.4, 3, 10, [6, 3, -10])
  const pmrem = new THREE.PMREMGenerator(renderer)
  const texture = pmrem.fromScene(scene, 0.02).texture
  pmrem.dispose()
  scene.traverse((o) => { if (o instanceof THREE.Mesh) { o.geometry.dispose(); o.material.dispose() } })
  return texture
}
