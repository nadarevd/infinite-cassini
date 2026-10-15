import MetalKit
import SwiftUI

/// The plantasong.com hero sky, drawn natively.
///
/// The shader is the site's WebGL one (Web/app/components/home/HeroSky.vue)
/// ported to Metal: zenith in the middle, the horizon wrapping the edges
/// through a fisheye projection, sun flare, rainbow arc, drifting cumulus at
/// the rim, mist into the page at the bottom. `night` swaps the sun for a dim
/// moon and adds stars for dark mode; `lens` widens the projection so a
/// portrait phone reaches the horizon at its corners.
///
/// It is compiled from source at run time rather than from a `.metal` file:
/// a `.metal` file needs Xcode's optional Metal toolchain on every machine
/// that builds Meadow, and this one shader is not worth that.
///
/// Light mode is the site's rainbow noon, dark mode the same lens at night.
/// It draws at 20 fps and half the screen's pixel density: the clouds move a
/// few points a second and the sky is soft everywhere. With Reduce Motion, or
/// without Metal, it is one still frame (or the plain gradient under it).
struct FisheyeSkyView: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let palette = scheme == .dark ? FisheyeSkyPalette.night : .noon
        FisheyeSkyMetal(palette: palette, mist: scheme == .dark ? .black : UIColor(Meadow.paper),
                        paused: reduceMotion)
            .background(LinearGradient(colors: [Color(palette.zenith), Color(palette.horizon)],
                                       startPoint: .top, endPoint: .bottom))
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }
}

struct FisheyeSkyPalette: Equatable {
    var zenith: SIMD3<Float>, horizon: SIMD3<Float>, haze: SIMD3<Float>
    var sun: SIMD2<Float>, rainbow: Float, cover: Float, warm: Float, night: Float

    /// The site's "Rainbow noon" (Web/app/data/heroSkies.ts).
    static let noon = Self(zenith: [0.03, 0.30, 0.86], horizon: [0.62, 0.86, 1.0], haze: [1.0, 0.98, 0.94],
                           sun: [0.78, 0.82], rainbow: 0.55, cover: 0.52, warm: 0, night: 0)
    static let night = Self(zenith: [0.01, 0.03, 0.12], horizon: [0.14, 0.13, 0.32], haze: [0.30, 0.22, 0.38],
                            sun: [0.70, 0.85], rainbow: 0, cover: 0.56, warm: 0, night: 1)
}

private extension Color {
    init(_ rgb: SIMD3<Float>) { self.init(red: Double(rgb.x), green: Double(rgb.y), blue: Double(rgb.z)) }
}

private struct FisheyeSkyMetal: UIViewRepresentable {
    var palette: FisheyeSkyPalette
    var mist: UIColor
    var paused: Bool

    func makeUIView(context: Context) -> MTKView {
        let view = MTKView(frame: .zero, device: FisheyeSkyRenderer.device)
        view.isOpaque = false
        view.backgroundColor = .clear
        view.framebufferOnly = true
        view.preferredFramesPerSecond = 20
        view.delegate = context.coordinator
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ view: MTKView, context: Context) {
        let renderer = context.coordinator
        renderer.palette = palette
        renderer.mist = mist
        // Half the screen's density: the sky has no hard edge anywhere.
        view.contentScaleFactor = max(1, view.traitCollection.displayScale / 2)
        // Paused, the view draws only when asked: one still frame.
        view.isPaused = paused
        view.enableSetNeedsDisplay = paused
        view.setNeedsDisplay()
    }

    static func dismantleUIView(_ view: MTKView, coordinator: FisheyeSkyRenderer) {
        view.isPaused = true
        view.delegate = nil
    }

    func makeCoordinator() -> FisheyeSkyRenderer { FisheyeSkyRenderer() }
}

final class FisheyeSkyRenderer: NSObject, MTKViewDelegate {
    static let device = MTLCreateSystemDefaultDevice()

    private struct Uniforms {
        // Named as the shader's `Sky` struct reads them.
        // swiftlint:disable:next identifier_name
        var a: SIMD4<Float>, zen: SIMD4<Float>, hor: SIMD4<Float>, haze: SIMD4<Float>
        // swiftlint:disable:next identifier_name
        var mist: SIMD4<Float>, b: SIMD4<Float>, c: SIMD4<Float>
    }

    var palette = FisheyeSkyPalette.noon
    var mist = UIColor.white
    private let queue = device?.makeCommandQueue()
    private let pipeline: MTLRenderPipelineState? = {
        guard let device, let library = try? device.makeLibrary(source: FisheyeSkyRenderer.source, options: nil)
        else { return nil }
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = library.makeFunction(name: "skyVertex")
        descriptor.fragmentFunction = library.makeFunction(name: "skyFragment")
        descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
        return try? device.makeRenderPipelineState(descriptor: descriptor)
    }()
    /// Starts mid-drift, so the first frame already has clouds in place.
    private let start = CACurrentMediaTime() - 40

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        guard let pipeline, let queue, let pass = view.currentRenderPassDescriptor,
              let drawable = view.currentDrawable, let buffer = queue.makeCommandBuffer(),
              let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else { return }
        var red: CGFloat = 1, green: CGFloat = 1, blue: CGFloat = 1, alpha: CGFloat = 1
        mist.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        let size = view.drawableSize
        let sky = palette
        var uniforms = Uniforms(
            a: [Float(size.width), Float(size.height), Float(CACurrentMediaTime() - start), sky.rainbow],
            zen: SIMD4(sky.zenith, 0), hor: SIMD4(sky.horizon, 0), haze: SIMD4(sky.haze, 0),
            mist: [Float(red), Float(green), Float(blue), 1],
            b: [sky.sun.x, sky.sun.y, sky.cover, sky.warm], c: [sky.night, 1.9, 0, 0])
        encoder.setRenderPipelineState(pipeline)
        encoder.setFragmentBytes(&uniforms, length: MemoryLayout<Uniforms>.stride, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()
        buffer.present(drawable)
        buffer.commit()
    }

    static let source = """
    #include <metal_stdlib>
    using namespace metal;
    static float h(float2 p) { return fract(sin(dot(p, float2(127.1, 311.7))) * 43758.5453); }
    static float n(float2 p) {
    float2 i = floor(p), f = fract(p); f = f * f * (3. - 2. * f);
    return mix(mix(h(i), h(i + float2(1, 0)), f.x), mix(h(i + float2(0, 1)), h(i + float2(1, 1)), f.x), f.y);
    }
    static float fbm(float2 p) {
    float v = 0., a = .5;
    for (int i = 0; i < 5; i++) { v += a * n(p); p = p * 2.03 + 7.1; a *= .5; }
    return v;
    }
    static float3 hue(float x) { return clamp(abs(fmod(x * 6. + float3(0, 4, 2), 6.) - 3.) - 1., 0., 1.); }

    // Every field a float4, so the Swift struct has the same layout.
    struct Sky { float4 a; float4 zen; float4 hor; float4 haze; float4 mist; float4 b; float4 c; };
    struct VOut { float4 position [[position]]; };
    vertex VOut skyVertex(uint id [[vertex_id]]) {
    float2 p = float2((id << 1) & 2, id & 2);
    VOut o; o.position = float4(p * 2. - 1., 0., 1.); return o;
    }
    fragment half4 skyFragment(VOut in [[stage_in]], constant Sky& u [[buffer(0)]]) {
    float2 position = in.position.xy; float2 res = u.a.xy; float t = u.a.z; float rain = u.a.w;
    float3 zen = u.zen.xyz, hor = u.hor.xyz, haze = u.haze.xyz; float4 mist = u.mist;
    float2 sunP = u.b.xy; float cover = u.b.z, warm = u.b.w, night = u.c.x, lens = u.c.y;
    float2 uv = float2(position.x - .5 * res.x, .5 * res.y - position.y) / res.y;
    float2 p = uv * lens;
    float r = length(p);
    float th = clamp(r, 0., 1.15) * 1.5708;
    float3 dir = float3(sin(th) * p.x / max(r, 1e-4), cos(th), sin(th) * p.y / max(r, 1e-4));
    float elev = max(dir.y, 0.);
    float3 col = mix(hor, zen, pow(elev, .55));
    col = mix(col, haze, smoothstep(.25, 0., elev) * .85);

    float2 s = sunP * float2(.95 * res.x / res.y, .55);
    float ds = length(uv - s * .5);
    float glow = (exp(-ds * 9.) * .9 + exp(-ds * 40.) * 1.2) * (1. - night * .75);
    col += float3(1., .96, .86) * glow * (1. + warm * .4) * mix(float3(1), float3(1., .75, .5), warm);
    for (int k = 1; k < 4; k++) {
        float2 g = -s * .5 * (.35 + .4 * float(k));
        col += hue(float(k) * .23 + .1) * .10 * (1. - night) * smoothstep(.06 + .03 * float(k), 0., length(uv - g));
    }
    float rd = length(uv - float2(0., -1.25));
    float band = (rd - 1.62) / .085;
    float ra = smoothstep(1., .35, abs(band)) * rain * smoothstep(-.2, .2, uv.y);
    col = mix(col, mix(hue(.78 - (band * .5 + .5) * .78), float3(1.), .25), ra * .42);

    float2 cp = dir.xz / max(dir.y, .22) * .55 + float2(t * .012, t * .004);
    float c = fbm(cp * 2.2);
    float rim = smoothstep(.15, .95, r);
    float dens = smoothstep(cover, cover + .28, c + rim * .22) * smoothstep(.02, .3, elev);
    float lit = fbm(cp * 2.2 + normalize(s + 1e-3) * .12);
    float3 shade = mix(mix(float3(.62, .70, .84), float3(.86, .66, .66), warm * .6), float3(.10, .12, .22), night);
    float3 light = mix(mix(float3(1.), float3(1., .92, .82), warm), float3(.36, .38, .52), night);
    col = mix(col, mix(shade, light, smoothstep(.35, .75, c - lit + .55)), dens * .92);

    float star = step(.9965, h(floor(position / 2.5))) * night * (1. - dens) * smoothstep(.1, .5, elev);
    col += star * (.5 + .5 * sin(t * 1.7 + h(floor(position / 2.5) + 3.) * 30.));

    float m = smoothstep(-.26, -.5, uv.y + .04 * (fbm(uv * float2(5., 2.) + t * .02) - .5));
    col = mix(col, float3(mist.rgb), m);
    col *= 1. - .12 * smoothstep(.7, 1.3, length(uv * float2(.9, 1.4))) * (1. - m);
    return half4(half4(float4(pow(clamp(col, 0., 1.), float3(.95)), 1.)));
    }

    """
}
