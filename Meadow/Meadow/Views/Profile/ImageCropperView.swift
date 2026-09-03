import SwiftUI
import UIKit

/// Pan-and-zoom cropper shown after picking a profile photo. The crop window
/// has the exact aspect ratio the photo will be displayed at, so what you frame
/// here is what lands on the profile — no surprise re-cropping later.
struct ImageCropperView: View {
    let image: UIImage
    /// width / height of the crop window.
    let aspectRatio: CGFloat
    let title: String
    /// Circular mask for avatars; the crop itself is still the square window.
    var isCircular: Bool = false
    let onCancel: () -> Void
    let onConfirm: (UIImage) -> Void

    @State private var zoom: CGFloat = 1
    @State private var lastZoom: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero
    /// The live layout size, captured so `confirm()` crops against exactly the
    /// geometry the gestures were clamped to.
    @State private var containerSize: CGSize = .zero

    private static let maxZoom: CGFloat = 6

    var body: some View {
        NavigationStack {
            GeometryReader { geo in
                let crop = cropSize(in: geo.size)
                let base = baseScale(for: crop)
                let displayed = CGSize(width: image.size.width * base * zoom,
                                       height: image.size.height * base * zoom)

                // The image is deliberately laid out as an overlay: a photo
                // wider than the screen would otherwise stretch the stack and
                // knock the scrim out of the container's coordinate space.
                Color.black
                    .frame(width: geo.size.width, height: geo.size.height)
                    .overlay {
                        Image(uiImage: image)
                            .resizable()
                            .frame(width: displayed.width, height: displayed.height)
                            .offset(offset)
                    }
                    .clipped()
                    .overlay { scrim(crop: crop, in: geo.size) }
                    .overlay(alignment: .bottom) { hint }
                    .onGeometryChange(for: CGSize.self) { $0.size } action: { containerSize = $0 }
                    .contentShape(Rectangle())
                .gesture(
                    DragGesture()
                        .onChanged { value in
                            offset = CGSize(width: lastOffset.width + value.translation.width,
                                            height: lastOffset.height + value.translation.height)
                        }
                        .onEnded { _ in settle(crop: crop) }
                        .simultaneously(with: MagnifyGesture()
                            .onChanged { value in
                                zoom = min(Self.maxZoom, max(1, lastZoom * value.magnification))
                            }
                            .onEnded { _ in settle(crop: crop) })
                )
                .onChange(of: crop) { _, newCrop in settle(crop: newCrop) }
            }
            .ignoresSafeArea(edges: .bottom)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: onCancel)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Choose") { confirm() }
                        .fontWeight(.semibold)
                }
            }
            .preferredColorScheme(.dark)
        }
    }

    private var hint: some View {
        Text("Drag to reposition · pinch to zoom")
            .font(.caption)
            .foregroundStyle(.white.opacity(0.75))
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(.black.opacity(0.45), in: Capsule())
            .padding(.bottom, 40)
            .allowsHitTesting(false)
    }

    // MARK: - Layout

    private func cropSize(in container: CGSize) -> CGSize {
        let width = container.width - 32
        let height = width / aspectRatio
        guard height > container.height - 120 else {
            return CGSize(width: width, height: height)
        }
        let cappedHeight = container.height - 120
        return CGSize(width: cappedHeight * aspectRatio, height: cappedHeight)
    }

    /// Scale at which the image exactly covers the crop window.
    private func baseScale(for crop: CGSize) -> CGFloat {
        max(crop.width / image.size.width, crop.height / image.size.height)
    }

    /// Keeps the crop window fully covered — no empty corners.
    private func settle(crop: CGSize) {
        let base = baseScale(for: crop)
        let displayed = CGSize(width: image.size.width * base * zoom,
                               height: image.size.height * base * zoom)
        let slackX = max(0, (displayed.width - crop.width) / 2)
        let slackY = max(0, (displayed.height - crop.height) / 2)

        withAnimation(.snappy(duration: 0.2)) {
            zoom = min(Self.maxZoom, max(1, zoom))
            offset = CGSize(width: min(slackX, max(-slackX, offset.width)),
                            height: min(slackY, max(-slackY, offset.height)))
        }
        lastZoom = zoom
        lastOffset = offset
    }

    @ViewBuilder
    private func scrim(crop: CGSize, in container: CGSize) -> some View {
        let rect = CGRect(x: (container.width - crop.width) / 2,
                          y: (container.height - crop.height) / 2,
                          width: crop.width, height: crop.height)
        ZStack {
            Path { path in
                path.addRect(CGRect(origin: .zero, size: container))
                if isCircular {
                    path.addEllipse(in: rect)
                } else {
                    path.addRoundedRect(in: rect, cornerSize: CGSize(width: 12, height: 12))
                }
            }
            .fill(Color.black.opacity(0.55), style: FillStyle(eoFill: true))

            Group {
                if isCircular {
                    Circle().path(in: rect).stroke(.white.opacity(0.9), lineWidth: 2)
                } else {
                    RoundedRectangle(cornerRadius: 12).path(in: rect).stroke(.white.opacity(0.9), lineWidth: 2)
                }
            }
        }
        .allowsHitTesting(false)
    }

    // MARK: - Cropping

    private func confirm() {
        // Recompute against the same geometry the gestures settled into. The
        // crop window is expressed in image pixels, then rendered 1:1.
        guard containerSize.width > 0 else { return }
        let crop = cropSize(in: containerSize)
        let scale = baseScale(for: crop) * zoom

        let visibleWidth = crop.width / scale
        let visibleHeight = crop.height / scale
        let originX = image.size.width / 2 - visibleWidth / 2 - offset.width / scale
        let originY = image.size.height / 2 - visibleHeight / 2 - offset.height / scale

        let cropRect = CGRect(x: originX, y: originY, width: visibleWidth, height: visibleHeight)
        onConfirm(image.cropped(to: cropRect))
    }
}

extension UIImage {

    /// Redraws the image upright so EXIF orientation can't skew later pixel
    /// maths — every crop calculation assumes a top-left origin.
    func normalizedUpright() -> UIImage {
        guard imageOrientation != .up else { return self }
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: size))
        }
    }

    /// Crops to a rect expressed in points of this (upright) image.
    func cropped(to rect: CGRect) -> UIImage {
        let clamped = rect.intersection(CGRect(origin: .zero, size: size))
        guard !clamped.isNull, clamped.width >= 1, clamped.height >= 1 else { return self }

        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: clamped.size, format: format).image { _ in
            draw(at: CGPoint(x: -clamped.origin.x, y: -clamped.origin.y))
        }
    }
}
