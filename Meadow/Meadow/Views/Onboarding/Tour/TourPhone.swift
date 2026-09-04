import SwiftUI

/// The device the tour plays inside. Drawn rather than shipped as an image, so
/// it stays sharp at any size and its contents can be live.
struct TourPhone<Content: View>: View {
    @ViewBuilder var content: () -> Content

    /// Matches the 299 x 612 device in the design.
    private let aspect: CGFloat = 299.0 / 612.0

    var body: some View {
        GeometryReader { geo in
            let h = geo.size.height
            let w = h * aspect
            let bezel = w * 0.031
            let radius = w * 0.155

            ZStack {
                content()
                    .frame(width: w - bezel * 2, height: h - bezel * 2)
                    .clipShape(RoundedRectangle(cornerRadius: radius - bezel, style: .continuous))
                    .overlay(alignment: .top) { dynamicIsland(width: w) }
            }
            .frame(width: w, height: h)
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(Color(white: 0.09)))
            .overlay(
                // A hairline of light along the bezel, the way a real edge
                // catches the room.
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(colors: [.white.opacity(0.45), .white.opacity(0.06)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing),
                        lineWidth: 1))
            .shadow(color: .black.opacity(0.28), radius: 26, y: 14)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(aspect, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private func dynamicIsland(width: CGFloat) -> some View {
        Capsule()
            .fill(.black)
            .frame(width: width * 0.30, height: width * 0.085)
            .padding(.top, width * 0.028)
    }
}
