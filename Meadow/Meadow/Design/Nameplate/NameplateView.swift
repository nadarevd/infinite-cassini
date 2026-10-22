import SwiftUI
import UIKit

extension NameplateView where NameAccessory == EmptyView {
    init(nameplateID: String?, name: String, subtitle: String? = nil, avatar: Avatar,
         size: NameplateSize = .full, time: Double? = nil) {
        self.init(nameplateID: nameplateID, name: name, subtitle: subtitle, avatar: avatar,
                  size: size, time: time) { EmptyView() }
    }
}

/// The two nameplate sizes, in the prototype's design units. A plate keeps its
/// aspect ratio and scales to the width it is offered.
enum NameplateSize: Hashable, Sendable {
    /// 360 x 56: avatar, name and subtitle.
    case full
    /// 300 x 36: avatar and name.
    case compact

    var layout: NameplateLayout { self == .full ? .full : .compact }
}

/// Geometry of a plate, exactly as the prototype lays it out.
struct NameplateLayout: Equatable, Sendable {
    var width: Double
    var height: Double
    /// Art box (200 x 56) placement: scale and top-left corner.
    var artScale: Double
    var artOrigin: CGPoint
    /// The base colour fades out across the art between these x positions.
    var fadeFrom: Double
    var fadeTo: Double
    var avatarCenter: CGPoint
    var avatarRadius: Double
    var nameX: Double
    var nameBaseline: Double
    var nameSize: Double
    var subtitleBaseline: Double?
    var subtitleSize: Double
    var cornerRadius: Double = 12

    static let full = NameplateLayout(width: 360, height: 56, artScale: 1, artOrigin: CGPoint(x: 160, y: 0),
                                      fadeFrom: 158, fadeTo: 272, avatarCenter: CGPoint(x: 28, y: 28), avatarRadius: 18,
                                      nameX: 56, nameBaseline: 25, nameSize: 14, subtitleBaseline: 41, subtitleSize: 11)
    static let compact = NameplateLayout(width: 300, height: 36, artScale: 0.75, artOrigin: CGPoint(x: 150, y: -6),
                                         fadeFrom: 148, fadeTo: 232, avatarCenter: CGPoint(x: 18, y: 18), avatarRadius: 12,
                                         nameX: 38, nameBaseline: 22.5, nameSize: 12.5, subtitleBaseline: nil, subtitleSize: 11)
}

/// A person's row dressed in their nameplate: dark base, the art on the right
/// fading into it, avatar and name on the left. `nameplateID` nil draws the
/// plain dark plate with no art.
///
/// Reads scenes from the `NameplateStore` in the environment when there is
/// one, else from the copies bundled with the app.
///
/// `nameAccessory` sits right after the name on the same line (the badges a
/// plain name row shows); the name truncates first so it always fits.
struct NameplateView<Avatar: View, NameAccessory: View>: View {
    var nameplateID: String?
    var name: String
    var subtitle: String?
    var avatar: Avatar
    var nameAccessory: NameAccessory
    var size: NameplateSize
    /// A fixed moment in seconds instead of the running clock (previews,
    /// snapshots). Nil animates.
    var time: Double?

    @Environment(NameplateStore.self) private var store: NameplateStore?
    /// The avatar grows with Dynamic Type (1 at the default size), up to
    /// the plate's height; the name moves right to make room.
    @ScaledMetric(relativeTo: .subheadline) private var avatarScale: CGFloat = 1
    @Environment(\.dynamicTypeSize) private var typeSize

    init(nameplateID: String?, name: String, subtitle: String? = nil, avatar: Avatar,
         size: NameplateSize = .full, time: Double? = nil,
         @ViewBuilder nameAccessory: () -> NameAccessory) {
        self.nameplateID = nameplateID
        self.name = name
        self.subtitle = subtitle
        self.avatar = avatar
        self.nameAccessory = nameAccessory()
        self.size = size
        self.time = time
    }

    private var renderer: NameplateRenderer? {
        guard let nameplateID else { return nil }
        return (store ?? NameplateStore.current)?.renderer(for: nameplateID)
            ?? NameplateLibrary.bundled.renderer(for: nameplateID)
    }

    var body: some View {
        let layout = size.layout
        Color.clear
            .aspectRatio(layout.width / layout.height, contentMode: .fit)
            .overlay {
                GeometryReader { proxy in
                    let k = proxy.size.width / layout.width
                    let radius = min(layout.avatarRadius * max(1, avatarScale), layout.height / 2 - 2)
                    let shift = radius - layout.avatarRadius
                    ZStack(alignment: .topLeading) {
                        NameplateCanvas(renderer: renderer, layout: layout, time: time)
                        avatar
                            .frame(width: 2 * radius * k, height: 2 * radius * k)
                            .clipShape(Circle())
                            .offset(x: (layout.avatarCenter.x - layout.avatarRadius) * k,
                                    y: (layout.avatarCenter.y - radius) * k)
                        if typeSize.isAccessibilitySize {
                            // Largest text: the avatar has grown, so the name
                            // takes two lines inside the plate, not a truncation.
                            wrappedText(size: layout.nameSize * k, subtitleSize: layout.subtitleSize * k,
                                        x: (layout.nameX + 2 * shift) * k,
                                        width: (layout.width - layout.nameX - 2 * shift - 12) * k,
                                        height: proxy.size.height)
                        } else {
                        nameLine(size: layout.nameSize * k,
                                 x: (layout.nameX + 2 * shift) * k, baseline: layout.nameBaseline * k,
                                 width: (layout.width - layout.nameX - 2 * shift - 12) * k)
                        }
                        if !typeSize.isAccessibilitySize, let subtitle, let baseline = layout.subtitleBaseline {
                            label(subtitle, size: layout.subtitleSize * k, weight: .regular,
                                  color: Color(red: 0xa7 / 255, green: 0xa4 / 255, blue: 0xb6 / 255),
                                  x: (layout.nameX + 2 * shift) * k, baseline: baseline * k,
                                  width: (layout.width - layout.nameX - 2 * shift - 12) * k)
                        }
                    }
                    .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(subtitle.map { "\(name), \($0)" } ?? name)
    }

    /// The name (up to two lines) and subtitle, centred in the plate's height.
    private func wrappedText(size: Double, subtitleSize: Double, x: Double, width: Double,
                             height: Double) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(name)
                    .font(.system(size: max(1, size), weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                nameAccessory
                    .fixedSize()
                    .accessibilityHidden(true)
            }
            if let subtitle {
                Text(subtitle)
                    .font(.system(size: max(1, subtitleSize)))
                    .foregroundStyle(Color(red: 0xa7 / 255, green: 0xa4 / 255, blue: 0xb6 / 255))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
        .frame(width: max(0, width), height: height, alignment: .leading)
        .offset(x: x)
    }

    /// The name and its accessory, placed by the name's baseline.
    private func nameLine(size: Double, x: Double, baseline: Double, width: Double) -> some View {
        let font = UIFont.systemFont(ofSize: max(1, size), weight: .semibold)
        return HStack(alignment: .center, spacing: 6) {
            Text(name)
                .font(Font(font))
                .foregroundStyle(.white)
                .lineLimit(1)
                .truncationMode(.tail)
            nameAccessory
                .fixedSize()
                .accessibilityHidden(true)
        }
        .frame(width: max(0, width), height: font.lineHeight, alignment: .leading)
        .offset(x: x, y: baseline - font.ascender)
    }

    /// Text placed by its baseline, as the prototype's SVG <text> is.
    private func label(_ text: String, size: Double, weight: UIFont.Weight, color: Color,
                       x: Double, baseline: Double, width: Double) -> some View {
        let font = UIFont.systemFont(ofSize: max(1, size), weight: weight)
        return Text(text)
            .font(Font(font))
            .foregroundStyle(color)
            .lineLimit(1)
            .truncationMode(.tail)
            .frame(width: max(0, width), alignment: .leading)
            .offset(x: x, y: baseline - font.ascender)
    }
}

/// The plate itself: base, art, fade and hairline border, drawn by Canvas and
/// driven by TimelineView. Still when Reduce Motion is on, paused while
/// offscreen or while the app is not active, and capped at 30 frames a second.
struct NameplateCanvas: View {
    var renderer: NameplateRenderer?
    var layout: NameplateLayout
    var time: Double?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var onScreen = false

    /// Reduce Motion draws this moment: the first frame of every loop.
    static let stillTime: Double = 0
    static let frameInterval: Double = 1.0 / 30

    var body: some View {
        if let time {
            canvas(at: time)
        } else if reduceMotion || renderer == nil {
            canvas(at: Self.stillTime)
        } else {
            TimelineView(.animation(minimumInterval: Self.frameInterval,
                                    paused: !onScreen || scenePhase != .active)) { timeline in
                canvas(at: timeline.date.timeIntervalSinceReferenceDate)
            }
            .onAppear { onScreen = true }
            .onDisappear { onScreen = false }
        }
    }

    private func canvas(at time: Double) -> some View {
        Canvas(rendersAsynchronously: false) { context, size in
            NameplateCanvas.draw(renderer, layout: layout, in: &context, size: size, time: time)
        }
        .accessibilityHidden(true)
    }

    static func draw(_ renderer: NameplateRenderer?, layout: NameplateLayout,
                     in context: inout GraphicsContext, size: CGSize, time: Double) {
        let k = size.width / layout.width
        context.scaleBy(x: k, y: k)
        let plate = CGRect(x: 0, y: 0, width: layout.width, height: layout.height)
        context.clip(to: Path(roundedRect: plate, cornerRadius: layout.cornerRadius, style: .circular))
        let base = renderer?.base ?? NameplateLibrary.plainBase
        context.fill(Path(plate), with: .color(base))

        if let renderer {
            let saved = context.transform
            context.translateBy(x: layout.artOrigin.x, y: layout.artOrigin.y)
            context.scaleBy(x: layout.artScale, y: layout.artScale)
            renderer.draw(in: &context, time: time)
            context.transform = saved
            context.opacity = 1
            context.fill(Path(CGRect(x: 0, y: 0, width: layout.fadeTo, height: layout.height)),
                         with: .linearGradient(Gradient(colors: [base, base.opacity(0)]),
                                               startPoint: CGPoint(x: layout.fadeFrom, y: 0),
                                               endPoint: CGPoint(x: layout.fadeTo, y: 0)))
        }
        context.stroke(Path(roundedRect: plate.insetBy(dx: 0.5, dy: 0.5), cornerRadius: layout.cornerRadius - 0.5,
                            style: .circular),
                       with: .color(.white.opacity(0.08)), lineWidth: 1)
    }
}

/// The bundled scenes, compiled on first use and kept: every plate on screen
/// with the same nameplate shares one renderer.
@MainActor
final class NameplateLibrary {
    static let bundled = NameplateLibrary()
    /// The plain plate's base, for a profile with no nameplate.
    static let plainBase = Color(red: 0x14 / 255, green: 0x14 / 255, blue: 0x1c / 255)

    private var renderers: [String: NameplateRenderer] = [:]
    private var scenes: [String: NameplateScene] = [:]

    func scene(for id: String) -> NameplateScene? {
        if let scene = scenes[id] { return scene }
        guard let scene = Self.loadBundledScene(id) else { return nil }
        scenes[id] = scene
        return scene
    }

    func renderer(for id: String) -> NameplateRenderer? {
        if let renderer = renderers[id] { return renderer }
        guard let scene = scene(for: id) else { return nil }
        let renderer = NameplateRenderer(scene: scene)
        renderers[id] = renderer
        return renderer
    }

    nonisolated static func loadBundledScene(_ id: String, bundle: Bundle = .main) -> NameplateScene? {
        guard id.allSatisfy({ $0.isLetter || $0.isNumber }),
              let url = bundle.url(forResource: id, withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(NameplateScene.self, from: data)
    }
}
