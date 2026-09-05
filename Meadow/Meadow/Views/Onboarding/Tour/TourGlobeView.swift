import SwiftUI
import SceneKit
import CoreLocation

/// A slowly turning Earth with a seed planted in every city the tour reaches.
///
/// MapKit has no globe. `MKMapView` is flat Mercator at every altitude — asked
/// for a camera 40,000km up it still draws a regional map, and 120,000km draws
/// the same thing — so the closing scene builds its own. The sphere is
/// SceneKit; the texture is a MapKit world snapshot taken at runtime and
/// resampled from Mercator to equirectangular, so no picture of the Earth is
/// shipped in the bundle.
struct TourGlobeView: UIViewRepresentable {
    var seeds: [TourFixtures.WorldSeed]
    var isSpinning: Bool
    /// When set, the globe stops turning, drops its seeds and falls toward this
    /// point — the hand-off from setup into the map.
    var focus: CLLocationCoordinate2D?
    var descent: Double = 1.25

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        // The starfield behind it is SwiftUI, so the globe has to be cut out.
        view.backgroundColor = .clear
        view.isOpaque = false
        view.antialiasingMode = .multisampling2X
        view.isUserInteractionEnabled = false
        view.scene = context.coordinator.scene
        view.pointOfView = context.coordinator.cameraNode
        context.coordinator.view = view
        context.coordinator.setSpinning(isSpinning)
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        context.coordinator.setSpinning(isSpinning)
        context.coordinator.setFocus(focus, over: descent)
    }

    static func dismantleUIView(_ view: SCNView, coordinator: Coordinator) {
        view.isPlaying = false
        view.scene = nil
    }

    func makeCoordinator() -> Coordinator { Coordinator(seeds: seeds) }

    @MainActor
    final class Coordinator {
        let scene = SCNScene()
        let cameraNode = SCNNode()
        weak var view: SCNView?

        private let globe = SCNNode()
        private let axis = SCNNode()
        private let surface = SCNMaterial()
        private var spinning = false
        private var falling = false

        init(seeds: [TourFixtures.WorldSeed]) {
            let sphere = SCNSphere(radius: 1)
            // The default 24 segments show as a faceted silhouette at this size.
            sphere.segmentCount = 96
            // Stands in until the snapshot lands, and stays put if it never
            // does: an ocean-blue ball still reads as a planet.
            surface.diffuse.contents = UIColor(red: 0.05, green: 0.11, blue: 0.24, alpha: 1)
            surface.diffuse.wrapS = .repeat
            surface.lightingModel = .lambert
            surface.locksAmbientWithDiffuse = true
            sphere.materials = [surface]
            globe.geometry = sphere
            // Open over the Atlantic. Longitude 0 faces the camera unrotated,
            // so this brings the Americas, Europe and Africa — and most of the
            // seeds — into view at once, rather than opening on empty Pacific.
            globe.eulerAngles.y = 35 * .pi / 180

            // Axial tilt lives on a parent so the globe can spin about plain
            // local Y and still turn about a tilted axis.
            axis.eulerAngles.z = -23.4 * .pi / 180
            axis.addChildNode(globe)
            scene.rootNode.addChildNode(axis)

            cameraNode.camera = {
                let camera = SCNCamera()
                camera.fieldOfView = 44
                // The phone mock is tall and narrow; without this the globe is
                // sized against the height and overflows the sides.
                camera.projectionDirection = .horizontal
                camera.zNear = 0.1
                camera.zFar = 100
                return camera
            }()
            cameraNode.position = SCNVector3(0, 0.42, 2.9)
            cameraNode.look(at: SCNVector3Zero)
            scene.rootNode.addChildNode(cameraNode)

            let ambient = SCNNode()
            ambient.light = SCNLight()
            ambient.light?.type = .ambient
            // Very high, and the sun correspondingly low. A realistic
            // terminator puts half the planet — and half the seeds — in the
            // dark; this is a diagram, so it stays legible all the way round,
            // with just enough directional light to keep the sphere round.
            ambient.light?.color = UIColor(white: 0.92, alpha: 1)
            scene.rootNode.addChildNode(ambient)

            let sun = SCNNode()
            sun.light = SCNLight()
            sun.light?.type = .directional
            sun.light?.color = UIColor(white: 0.45, alpha: 1)
            sun.position = SCNVector3(3, 2, 4)
            sun.look(at: SCNVector3Zero)
            scene.rootNode.addChildNode(sun)

            for seed in seeds {
                globe.addChildNode(Self.marker(for: seed))
            }

            Task { [weak self] in
                guard let map = await WorldTexture.load() else { return }
                self?.surface.diffuse.contents = map
            }
        }

        /// A planted seed, standing just off the surface.
        ///
        /// Billboarded, so a cover stays square to the viewer wherever the
        /// globe has turned it — laid flat on the sphere it would be unreadable
        /// anywhere but dead centre. Depth is read but not written: the planet
        /// hides the seeds that have turned away, while the transparent corners
        /// of one marker never punch a hole through another.
        private static func marker(for seed: TourFixtures.WorldSeed) -> SCNNode {
            // Small enough that thirty-odd of them read as a scattering
            // rather than a pile, and that the ones at the limb — which the
            // billboard keeps square to the camera — barely overhang the edge.
            let side = 0.105
            let plane = SCNPlane(width: side, height: side)
            plane.firstMaterial = material(for: seed.cover)

            let node = SCNNode(geometry: plane)
            node.position = position(seed.coordinate, radius: 1.03)
            node.constraints = [SCNBillboardConstraint()]
            node.renderingOrder = 10
            return node
        }

        /// Materials are shared across the cities that carry the same record —
        /// thirty-odd markers, five textures.
        private static var materials: [String: SCNMaterial] = [:]

        private static func material(for cover: String) -> SCNMaterial {
            if let cached = materials[cover] { return cached }

            let material = SCNMaterial()
            material.diffuse.contents = markerImage(for: cover)
            // Constant, or a seed on the night side would go dark exactly when
            // it rotates into view.
            material.lightingModel = .constant
            material.isDoubleSided = true
            material.writesToDepthBuffer = false
            materials[cover] = material
            return material
        }

        /// The cover as it looks from orbit: circular, ringed in Meadow green
        /// so it holds against ocean, desert and ice alike. A cover with no
        /// art in the catalog draws as a plain seed rather than a hole.
        private static func markerImage(for cover: String) -> UIImage {
            let side: CGFloat = 128
            let format = UIGraphicsImageRendererFormat.default()
            format.opaque = false

            return UIGraphicsImageRenderer(size: CGSize(width: side, height: side),
                                           format: format).image { context in
                let cg = context.cgContext
                let disc = CGRect(x: 0, y: 0, width: side, height: side).insetBy(dx: 12, dy: 12)
                let green = UIColor(red: 0.204, green: 0.780, blue: 0.349, alpha: 1)

                cg.setShadow(offset: .zero, blur: 9,
                             color: UIColor.black.withAlphaComponent(0.65).cgColor)
                green.setFill()
                cg.fillEllipse(in: disc)
                cg.setShadow(offset: .zero, blur: 0, color: nil)

                let art = disc.insetBy(dx: 4, dy: 4)
                cg.saveGState()
                cg.addEllipse(in: art)
                cg.clip()
                if let image = UIImage(named: cover) {
                    image.draw(in: art)
                } else {
                    green.setFill()
                    cg.fill(art)
                }
                cg.restoreGState()
            }
        }

        /// Latitude and longitude onto the sphere, in the frame `SCNSphere`
        /// wraps its texture in: longitude 0 faces the camera unrotated.
        private static func position(_ coordinate: CLLocationCoordinate2D,
                                     radius: Double) -> SCNVector3 {
            let latitude = coordinate.latitude * .pi / 180
            let longitude = coordinate.longitude * .pi / 180
            return SCNVector3(
                x: Float(radius * cos(latitude) * sin(longitude)),
                y: Float(radius * sin(latitude)),
                z: Float(radius * cos(latitude) * cos(longitude)))
        }

        /// Falls out of orbit onto a coordinate: the seeds go, the turn stops,
        /// the globe rolls that point to the front and the camera drops toward
        /// it. Approximate by design — it lasts a second and ends in a screen
        /// change, so it has to read as arriving, not survive inspection.
        func setFocus(_ coordinate: CLLocationCoordinate2D?, over duration: Double) {
            guard let coordinate, !falling else {
                return
            }
            falling = true
            setSpinning(false)

            SCNTransaction.begin()
            SCNTransaction.animationDuration = duration
            SCNTransaction.animationTimingFunction = CAMediaTimingFunction(name: .easeIn)
            globe.childNodes.forEach { $0.opacity = 0 }
            globe.eulerAngles.y = Float(-coordinate.longitude * .pi / 180)
            axis.eulerAngles.x = Float(coordinate.latitude * .pi / 180)
            cameraNode.position = SCNVector3(0, 0.1, 1.22)
            cameraNode.look(at: SCNVector3Zero)
            SCNTransaction.commit()
        }

        func setSpinning(_ on: Bool) {
            guard on != spinning else { return }
            spinning = on
            view?.isPlaying = on
            if on {
                globe.runAction(.repeatForever(
                    .rotate(by: .pi * 2, around: SCNVector3(0, 1, 0), duration: 96)),
                    forKey: "spin")
            } else {
                globe.removeAction(forKey: "spin")
            }
        }
    }
}
