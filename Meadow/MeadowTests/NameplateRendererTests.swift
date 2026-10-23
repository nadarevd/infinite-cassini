import XCTest
import SwiftUI
@testable import Meadow

/// Nameplates: SVG path parsing, scene decoding, animation evaluation at
/// key times, the store's fallbacks, and a render of every bundled plate.
@MainActor
final class NameplateRendererTests: XCTestCase {
    typealias Seg = NameplatePathParser.Segment
    typealias Anim = NameplateScene.Animation

    static let ids = ["sunset", "snowfall", "thunderstorm", "aurora", "nightstars", "golden", "fog",
                      "clouds", "rain", "meadow",
                      "toronto", "chicago", "newyork", "baltimore", "montreal", "vancouver", "seattle",
                      "sanfrancisco", "boston", "losangeles", "miami", "washingtondc",
                      "sakura", "ember", "starfield"]

    private func near(_ a: Double, _ b: Double, _ tolerance: Double = 1e-6) -> Bool { abs(a - b) <= tolerance }
    private func near(_ a: CGPoint, _ b: CGPoint, _ tolerance: Double = 1e-6) -> Bool {
        near(a.x, b.x, tolerance) && near(a.y, b.y, tolerance)
    }

    // MARK: - Path parser

    func testAbsoluteAndRelativeLinesResolveToTheSamePoints() throws {
        let abs = try NameplatePathParser.segments("M10 20L30 40H50V60Z")
        let rel = try NameplatePathParser.segments("m10 20l20 20h20v20z")
        XCTAssertEqual(abs, rel)
        XCTAssertEqual(abs, [.move(CGPoint(x: 10, y: 20)), .line(CGPoint(x: 30, y: 40)),
                             .line(CGPoint(x: 50, y: 40)), .line(CGPoint(x: 50, y: 60)), .close])
    }

    func testImplicitRepeatsAndPackedNumbers() throws {
        // After M, extra pairs are lines; "1.5.5" is 1.5 then .5; "-1-2" is -1 then -2.
        let segs = try NameplatePathParser.segments("M0 0 10 0 10 10M1.5.5l-1-2")
        XCTAssertEqual(segs, [.move(.zero), .line(CGPoint(x: 10, y: 0)), .line(CGPoint(x: 10, y: 10)),
                              .move(CGPoint(x: 1.5, y: 0.5)), .line(CGPoint(x: 0.5, y: -1.5))])
    }

    func testSmoothCurvesReflectThePreviousControlPoint() throws {
        let segs = try NameplatePathParser.segments("M0 0C0 10 10 10 10 0S20 -10 20 0")
        guard case .cubic(let c1, _, let end) = segs[2] else { return XCTFail("expected a cubic") }
        check(near(c1, CGPoint(x: 10, y: -10)), "S reflects (10,10) about (10,0)")
        check(near(end, CGPoint(x: 20, y: 0)), "and ends at (20,0)")

        // The prototype's gust line: q then t, relative.
        let q = try NameplatePathParser.segments("M100 20q-10 -4 -20 0t-20 0")
        guard case .quad(let qc, let qEnd) = q[1], case .quad(let tc, let tEnd) = q[2] else {
            return XCTFail("expected two quads")
        }
        check(near(qc, CGPoint(x: 90, y: 16)) && near(qEnd, CGPoint(x: 80, y: 20)), "q is relative")
        check(near(tc, CGPoint(x: 70, y: 24)) && near(tEnd, CGPoint(x: 60, y: 20)), "t reflects q's control")
    }

    func testArcsBecomeCurvesThatEndWhereTheArcEnds() throws {
        // Rogers Centre dome: a half ellipse, 26 wide and 7 high.
        let segs = try NameplatePathParser.segments("M104 46a13 7 0 0 1 26 0z")
        let curves = segs.compactMap { seg -> (CGPoint, CGPoint, CGPoint)? in
            if case .cubic(let a, let b, let c) = seg { return (a, b, c) }
            return nil
        }
        XCTAssertEqual(curves.count, 2, "180 degrees in two quarter arcs")
        check(near(curves.last!.2, CGPoint(x: 130, y: 46)), "ends at the arc's end point")
        let path = try NameplatePathParser.path("M104 46a13 7 0 0 1 26 0z")
        let box = path.boundingRect
        check(near(box.minY, 39, 0.05), "the dome rises 7 above its base (sweep 1 arcs upward)")
        check(near(box.minX, 104, 0.05) && near(box.maxX, 130, 0.05), "and spans 26")

        // Crescent moon: large arc flag and packed flags.
        let packed = try NameplatePathParser.segments("M166 13a7 7 0 1 0 6 11a6 6 0 1 1-6-11z")
        let spaced = try NameplatePathParser.segments("M166 13a7 7 0 1 0 6 11a6 6 0 1 1 -6 -11z")
        XCTAssertEqual(packed, spaced)
    }

    func testMalformedPathDataThrows() {
        XCTAssertThrowsError(try NameplatePathParser.segments("10 10L5 5"))
        XCTAssertThrowsError(try NameplatePathParser.segments("M10"))
        XCTAssertThrowsError(try NameplatePathParser.segments("M0 0X5 5"))
        XCTAssertThrowsError(try NameplatePathParser.segments("M0 0A5 5 0 2 0 1 1"))
    }

    // MARK: - Scene decoding

    func testEveryBundledSceneDecodesAndEveryPathParses() throws {
        let catalog = NameplateStore.bundled
        XCTAssertEqual(catalog.map(\.id), Self.ids, "25 plates in contract order")
        XCTAssertEqual(Set(catalog.filter { $0.availability == .earned }.map(\.id)), ["sakura", "ember", "starfield"])
        for id in Self.ids {
            let scene = try XCTUnwrap(NameplateLibrary.loadBundledScene(id), id)
            XCTAssertEqual(scene.id, id)
            XCTAssertEqual(scene.size, [200, 56])
            var paths = 0, anims = 0
            func walk(_ node: NameplateScene.Node) throws {
                if let d = node.d { _ = try NameplatePathParser.segments(d); paths += 1 }
                if let anim = node.anim {
                    anims += 1
                    XCTAssertNotEqual(anim.kind, .unknown, "\(id) uses only known animations")
                }
                if case .gradient(let g) = node.fill { XCTAssertNotNil(scene.gradients[g], "\(id) gradient \(g)") }
                try node.children?.forEach(walk)
            }
            try walk(scene.root)
            check(anims > 0, "\(id) moves")
        }
    }

    func testDecodingRefusesOtherFormatsAndNewerVersions() throws {
        let ok = ##"{"format":"meadow.nameplate.scene","version":1,"id":"x","name":"X","base":"#101010","root":{"t":"g","children":[{"t":"rect","x":0,"y":0,"w":10,"h":10,"fill":{"gradient":"sky"}},{"t":"circle","cx":1,"cy":2,"r":3,"fill":"#fff","anim":{"kind":"wobble","dur":2,"delay":0,"ease":"linear"}}]}}"##
        let scene = try JSONDecoder().decode(NameplateScene.self, from: Data(ok.utf8))
        XCTAssertEqual(scene.loop, 6, "loop defaults")
        XCTAssertEqual(scene.root.children?[0].fill, .gradient("sky"))
        XCTAssertEqual(scene.root.children?[1].anim?.kind, .unknown, "an unknown animation decodes, and is drawn still")

        let newer = ok.replacingOccurrences(of: #""version":1"#, with: #""version":2"#)
        XCTAssertThrowsError(try JSONDecoder().decode(NameplateScene.self, from: Data(newer.utf8)))
        let other = ok.replacingOccurrences(of: "meadow.nameplate.scene", with: "something.else")
        XCTAssertThrowsError(try JSONDecoder().decode(NameplateScene.self, from: Data(other.utf8)))
        let badColour = ok.replacingOccurrences(of: ##""#fff""##, with: ##""red""##)
        XCTAssertThrowsError(try JSONDecoder().decode(NameplateScene.self, from: Data(badColour.utf8)))
    }

    func testCatalogRowWithEmptyArtFallsBackToNoScene() throws {
        let json = #"[{"id":"sunset","name":"Sunset","grp":"weather","availability":"free","earn_hint":null,"sort":10,"art_version":1,"art":{}}]"#
        let rows = try JSONDecoder().decode([NameplateCatalogRow].self, from: Data(json.utf8))
        XCTAssertEqual(rows.count, 1)
        XCTAssertNil(rows[0].art, "{} is not a scene")
        XCTAssertEqual(rows[0].group, .weather)
    }

    // MARK: - Animation

    private func anim(_ kind: Anim.Kind, dur: Double = 4, delay: Double = 0, ease: Anim.Ease = .linear,
                      params: [String: Double]? = nil, colors: [String]? = nil, origin: [Double] = [0, 0]) -> Anim {
        Anim(kind: kind, dur: dur, delay: delay, ease: ease, params: params, colors: colors, origin: origin)
    }

    func testProgressWrapsAndHonoursNegativeDelays() {
        let a = anim(.drift, dur: 8, delay: -2)
        check(near(NameplateAnimator.progress(a, at: 0)!, 0.25), "-2s delay starts a quarter in")
        check(near(NameplateAnimator.progress(a, at: 6)!, 0), "and wraps at the cycle")
        let later = anim(.drift, dur: 8, delay: 1)
        XCTAssertNil(NameplateAnimator.progress(later, at: 0.5), "not applied before a positive delay")
    }

    func testDriftAndFlyTranslateLinearly() {
        let drift = anim(.drift, dur: 8, params: ["w": 100])
        check(near(NameplateAnimator.sample(drift, at: 2).transform!.tx, -25), "a quarter of 100px at 2s of 8s")
        check(near(NameplateAnimator.sample(drift, at: 8).transform!.tx, 0), "seamless at the loop")
        let fly = anim(.fly, dur: 8)
        check(near(NameplateAnimator.sample(fly, at: 4).transform!.tx, -120), "fly defaults to 240px")
    }

    func testFallFadesInAndOutAtItsKeyframes() {
        let fall = anim(.fall, dur: 1, params: ["dx": -14, "dy": 66, "r": 0])
        check(near(NameplateAnimator.sample(fall, at: 0).opacity!, 0), "0%: hidden")
        check(near(NameplateAnimator.sample(fall, at: 0.05).opacity!, 0.5), "5%: half way to 10%")
        check(near(NameplateAnimator.sample(fall, at: 0.5).opacity!, 1), "50%: visible")
        let m = NameplateAnimator.sample(fall, at: 0.5).transform!
        check(near(m.tx, -7) && near(m.ty, 33), "and half way down")
    }

    func testEaseInOutMatchesCSS() {
        // cubic-bezier(.42,0,.58,1): symmetric, 0.5 at 0.5, about 0.129 at 0.25.
        check(near(NameplateAnimator.eased(0.5, .easeInOut), 0.5, 1e-6), "midpoint")
        check(near(NameplateAnimator.eased(0.25, .easeInOut), 0.1291, 1e-3), "quarter")
        check(near(NameplateAnimator.eased(0.75, .easeInOut), 1 - 0.1291, 1e-3), "symmetric")
        let pulse = anim(.pulse, dur: 4, ease: .easeInOut, params: ["lo": 0.6])
        check(near(NameplateAnimator.sample(pulse, at: 0).opacity!, 0.6), "pulse starts low")
        check(near(NameplateAnimator.sample(pulse, at: 2).opacity!, 1), "peaks at 50%")
        check(near(NameplateAnimator.sample(pulse, at: 0.5).opacity!, 0.6 + 0.4 * 0.1291, 1e-3),
              "eased within the first interval")
    }

    func testTwinkleScalesAroundItsOrigin() {
        let twinkle = anim(.twinkle, dur: 4, origin: [10, 20])
        let m = NameplateAnimator.sample(twinkle, at: 0).transform!
        let centre = CGPoint(x: 10, y: 20).applying(m)
        check(near(centre, CGPoint(x: 10, y: 20)), "the origin stays put")
        check(near(m.a, 0.7) && near(m.d, 0.7), "scaled to 0.7 at 0%")
        check(near(NameplateAnimator.sample(twinkle, at: 2).opacity!, 1), "full at 50%")
    }

    func testSwayRotatesAboutTheStemBase() {
        let sway = anim(.sway, dur: 4, ease: .easeInOut, params: ["s": 4], origin: [50, 56])
        let m = NameplateAnimator.sample(sway, at: 2).transform!
        check(near(atan2(m.b, m.a) * 180 / .pi, 4), "+4 degrees at 50%")
        check(near(CGPoint(x: 50, y: 56).applying(m), CGPoint(x: 50, y: 56)), "the base is the pivot")
    }

    func testFlashFlickersOnlyBetween62And72Percent() {
        let flash = anim(.flash, dur: 6)
        check(near(NameplateAnimator.sample(flash, at: 3).opacity!, 0), "dark at 50%")
        check(near(NameplateAnimator.sample(flash, at: 6 * 0.64).opacity!, 1), "bright at 64%")
        check(near(NameplateAnimator.sample(flash, at: 6 * 0.66).opacity!, 0.3), "dims at 66%")
        check(near(NameplateAnimator.sample(flash, at: 6 * 0.68).opacity!, 0.9), "second flicker at 68%")
    }

    func testColourCycleVisitsEachColourAtItsQuarter() {
        let cyc = anim(.cyc, dur: 8, ease: .easeInOut, colors: ["#ff0000", "#00ff00", "#0000ff", "#ffffff"])
        XCTAssertEqual(NameplateAnimator.sample(cyc, at: 0).color, NameplateColor(r: 1, g: 0, b: 0))
        XCTAssertEqual(NameplateAnimator.sample(cyc, at: 2).color, NameplateColor(r: 0, g: 1, b: 0))
        XCTAssertEqual(NameplateAnimator.sample(cyc, at: 6).color, NameplateColor(r: 1, g: 1, b: 1))
        let mid = NameplateAnimator.sample(cyc, at: 1).color!
        check(near(mid.r, 0.5, 1e-6) && near(mid.g, 0.5, 1e-6), "half way between red and green at 12.5%")
    }

    func testShootingStarOnlyAppearsLateInTheLoop() {
        let shoot = anim(.shoot, dur: 6)
        check(near(NameplateAnimator.sample(shoot, at: 3).opacity!, 0), "hidden at 50%")
        check(near(NameplateAnimator.sample(shoot, at: 6 * 0.82).opacity!, 1), "visible at 82%")
        let m = NameplateAnimator.sample(shoot, at: 6 * 0.92).transform!
        check(near(m.tx, -60) && near(m.ty, 22), "crossed by 92%")
    }

    // MARK: - Store

    func testStoreStartsFromTheBundleAndOwnsEveryFreePlate() throws {
        let cache = FileManager.default.temporaryDirectory.appending(path: "np-\(UUID().uuidString).json")
        let store = NameplateStore(backend: nil, cacheURL: cache)
        XCTAssertEqual(store.catalog.count, 25)
        XCTAssertEqual(store.owned.count, 22, "every free plate")
        XCTAssertFalse(store.isOwned("starfield"))
        XCTAssertNotNil(store.renderer(for: "toronto"))
        XCTAssertNil(store.renderer(for: "nowhere"))
        XCTAssertNil(store.definition(nil))
    }

    func testStoreLoadCachesTheCatalogAndUsesServerArtOnlyWhenCurrent() async throws {
        let cache = FileManager.default.temporaryDirectory.appending(path: "np-\(UUID().uuidString).json")
        let backend = MockBackend()
        let store = NameplateStore(backend: backend, cacheURL: cache)
        await store.load()
        XCTAssertTrue(store.isSynced)
        XCTAssertNotNil(NameplateStore.readCache(cache), "written to disk")
        XCTAssertTrue(NameplateStore(backend: nil, cacheURL: cache).isSynced, "and read back")

        // An older art_version than the bundle, or empty art, draws the bundled scene.
        var rows = try await backend.nameplateCatalog()
        var changed = rows[0].art!
        changed.base = "#ff0000"
        rows[0].art = changed
        rows[0].artVersion = 0
        NameplateStore.writeCache(rows, to: cache)
        XCTAssertEqual(NameplateStore(backend: nil, cacheURL: cache).scene(for: rows[0].id)?.base,
                       NameplateLibrary.bundled.scene(for: rows[0].id)?.base, "stale server art ignored")
        rows[0].artVersion = 2
        NameplateStore.writeCache(rows, to: cache)
        XCTAssertEqual(NameplateStore(backend: nil, cacheURL: cache).scene(for: rows[0].id)?.base, "#ff0000",
                       "newer server art drawn")
    }

    // MARK: - Render

    /// Every plate draws at the start, a third and two thirds of its loop.
    /// When the lane's scratch folder exists the frames are saved there for
    /// side-by-side comparison with the web prototype.
    func testEveryPlateRendersAtThreeMomentsOfItsLoop() throws {
        let folder = URL(fileURLWithPath: "/private/tmp/claude-502/-Users-dnadarevic-personal/ff216987-f65c-44fd-85a1-93623a04323e/scratchpad/laneR/app")
        let save = FileManager.default.fileExists(atPath: folder.deletingLastPathComponent().path)
        if save { try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }
        for id in Self.ids {
            let scene = try XCTUnwrap(NameplateLibrary.bundled.scene(for: id))
            for (index, fraction) in [0.0, 1.0 / 3, 2.0 / 3].enumerated() {
                let t = scene.loop * fraction
                let view = NameplateSnapshot(id: id, time: t)
                let renderer = ImageRenderer(content: view)
                renderer.scale = 2
                let image = try XCTUnwrap(renderer.uiImage, "\(id) at \(t)s")
                XCTAssertEqual(image.size, CGSize(width: 360, height: 100))
                if save, let png = image.pngData() {
                    try png.write(to: folder.appending(path: "\(id)_\(index).png"))
                }
            }
        }
    }
}

/// Full above compact, as the prototype's gallery shows them.
private struct NameplateSnapshot: View {
    var id: String
    var time: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            NameplateView(nameplateID: id, name: "Ava Morales", subtitle: "Seed planter · 128 seeds",
                          avatar: SampleAvatar(), size: .full, time: time)
                .frame(width: 360)
            NameplateView(nameplateID: id, name: "Ava Morales", avatar: SampleAvatar(), size: .compact, time: time)
                .frame(width: 300)
        }
        .frame(width: 360, height: 100, alignment: .topLeading)
        .background(Color(red: 0x0b / 255, green: 0x0b / 255, blue: 0x10 / 255))
    }
}

/// The prototype's placeholder avatar.
struct SampleAvatar: View {
    var body: some View {
        Canvas { context, size in
            let r = size.width / 2
            context.fill(Path(ellipseIn: CGRect(origin: .zero, size: size)), with: .color(Color(red: 0xd9 / 255, green: 0x8a / 255, blue: 0x6a / 255)))
            let skin = Color(red: 0xf6 / 255, green: 0xd1 / 255, blue: 0xb8 / 255)
            let head = r * 0.38
            context.fill(Path(ellipseIn: CGRect(x: r - head, y: r - r * 0.2 - head, width: 2 * head, height: 2 * head)), with: .color(skin))
            let baseY = r + r * 0.75
            let half = Path(ellipseIn: CGRect(x: r - 0.65 * r, y: baseY - 0.5 * r, width: 1.3 * r, height: r))
                .intersection(Path(CGRect(x: 0, y: 0, width: size.width, height: baseY)))
            context.fill(half, with: .color(skin))
        }
    }
}
