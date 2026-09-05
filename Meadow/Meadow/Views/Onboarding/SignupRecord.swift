import SwiftUI

/// Proportions of the source artwork's 744pt canvas.
///
/// Their own type because a generic view cannot hold static storage, and
/// because they describe the record rather than whatever is in its label.
enum SignupRecordMetrics {
    static let label: CGFloat = 250.0 / 744
    static let spindle: CGFloat = 19.0 / 744
    /// The label's edge in the design.
    static let labelEdge = Color(red: 0, green: 0x40 / 255, blue: 0x10 / 255)
}

/// The record from the design: the disc as artwork, the label and spindle drawn
/// live on top.
///
/// The split is deliberate. The disc is not shapes — its sheen is four wedges
/// under `feTurbulence` and `feDisplacementMap` with a blur, under a diamond
/// gradient across the whole face — so it is baked from the source SVG, which
/// no arrangement of SwiftUI gradients would have matched. The label is not
/// baked because a record label carries the artwork, and here the artwork is
/// the person: baking it would have meant showing a picture of a record rather
/// than theirs.
///
/// It turns, because a record that doesn't is a coaster. The label stays
/// upright — a portrait rotating through 360° is unsettling, and the sheen
/// sweeping past the rings is what reads as motion anyway.
struct SignupRecord<Label: View>: View {
    /// What sits in the label. A record label carries the artwork, so the song
    /// step hands it a cover and the profile step hands it a face.
    @ViewBuilder var label: () -> Label

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var angle: Double = 0


    var body: some View {
        GeometryReader { geometry in
            let side = min(geometry.size.width, geometry.size.height)
            ZStack {
                Image("SignupDisc")
                    .resizable()
                    .scaledToFit()
                    .rotationEffect(.degrees(angle))

                labelDisc(side: side)
                spindle(side: side)
            }
            .frame(width: side, height: side)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.linear(duration: 14).repeatForever(autoreverses: false)) {
                angle = 360
            }
        }
        .accessibilityHidden(true)
    }

    private func labelDisc(side: CGFloat) -> some View {
        let diameter = side * SignupRecordMetrics.label
        return ZStack {
            Circle().fill(.black.opacity(0.77))
            label()
        }
        .frame(width: diameter, height: diameter)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(SignupRecordMetrics.labelEdge, lineWidth: max(1, side * 0.004)))
    }

    /// Small enough that it only has to suggest metal, not model it.
    private func spindle(side: CGFloat) -> some View {
        let diameter = side * SignupRecordMetrics.spindle
        return Circle()
            .fill(LinearGradient(colors: [Color(white: 0.74), Color(white: 0.27)],
                                 startPoint: .trailing, endPoint: .leading))
            .overlay(
                Circle()
                    .fill(LinearGradient(colors: [Color(white: 0.88), Color(white: 0.75)],
                                         startPoint: .trailing, endPoint: .leading))
                    .frame(width: diameter * 0.42, height: diameter * 0.42))
            .overlay(Circle().strokeBorder(Color(white: 0.12).opacity(0.7), lineWidth: 0.5))
            .frame(width: diameter, height: diameter)
    }
}

struct SignupPortrait: View {
    let name: String
    var image: UIImage? = nil
    var size: CGFloat = 48

    var body: some View {
        Circle()
            .fill(Theme.profilePlaceholder)
            .overlay {
                if let image {
                    Image(uiImage: image).resizable().scaledToFill()
                } else if SignupIdentity.initials(for: name).isEmpty {
                    MeadowMark(height: size * 0.4, tint: .white)
                } else {
                    Text(SignupIdentity.initials(for: name))
                        .font(.system(size: size * 0.36, weight: .semibold))
                        .foregroundStyle(.white)
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                }
            }
            .frame(width: size, height: size)
            .clipShape(Circle())
            .accessibilityHidden(true)
    }
}

extension SignupRecord {
    /// The label as a face: the person's photo, or their initials.
    static func portrait(name: String, image: UIImage?) -> SignupRecord<SignupRecordFace> {
        SignupRecord<SignupRecordFace> { SignupRecordFace(name: name, image: image) }
    }
}

struct SignupRecordFace: View {
    var name: String
    var image: UIImage?

    var body: some View {
        GeometryReader { geometry in
            let side = min(geometry.size.width, geometry.size.height)
            Group {
                if let image {
                    Image(uiImage: image).resizable().scaledToFill()
                } else if SignupIdentity.initials(for: name).isEmpty {
                    MeadowMark(height: side * 0.34, tint: .white.opacity(0.85))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    Text(SignupIdentity.initials(for: name))
                        .font(.system(size: side * 0.34, weight: .semibold))
                        .foregroundStyle(.white)
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(width: side, height: side)
        }
    }
}
