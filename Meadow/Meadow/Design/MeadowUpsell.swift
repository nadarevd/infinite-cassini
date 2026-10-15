import SwiftUI

/// The one place Meadow+ asks for money.
///
/// Two shapes, one component. There were two hand-rolled versions before this —
/// one on the profile, one gating playlist import — and they had already drifted
/// into different golds, different corner radii, different chevrons and
/// different names for the same product. An upsell that looks improvised is an
/// upsell people distrust, so the surface it appears on chooses a `Style` and
/// nothing else.
struct MeadowUpsell: View {
    enum Style {
        /// Recruiting: a surface that wants to be noticed, for places where
        /// nothing is blocked and the pitch has to earn the tap.
        case card
        /// Unblocking: a compact row explaining why the thing under it is
        /// unavailable. Quieter on purpose — the person is already mid-task.
        case row
        /// Standing offer: a small pill that lives among profile chrome. It
        /// says the tier exists and gets out of the way — the card was too much
        /// weight for a surface people open to look at themselves.
        case pill
    }

    var style: Style = .card
    var title: String
    var message: String
    /// Names the action rather than pointing a chevron at it.
    var actionLabel: String = "See what's included"
    var action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shine = false

    var body: some View {
        Button(action: action) {
            switch style {
            case .card: card
            case .row:  row
            case .pill: pill
            }
        }
        .buttonStyle(.pressable)
        .accessibilityLabel("\(title). \(message)")
        .accessibilityHint(actionLabel)
    }

    // MARK: - Card

    private var card: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                MeadowMark(height: 22, plus: true)
                Spacer(minLength: 0)
                Image(systemName: "sparkles")
                    .font(.subheadline)
                    .foregroundStyle(Meadow.Pollen.ink)
            }

            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.7))
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 6) {
                Text(actionLabel).font(.subheadline.weight(.semibold))
                Image(systemName: "arrow.right").font(.caption.weight(.bold))
            }
            .foregroundStyle(Meadow.Pollen.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(backdrop)
        .overlay(sheen)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous)
            .strokeBorder(Meadow.Pollen.ink.opacity(0.35), lineWidth: 1))
        .onAppear { shine = true }
    }

    /// Deep green rather than black: this is still Meadow, just the paid half
    /// of it.
    private var backdrop: some View {
        LinearGradient(colors: [Color(red: 0.09, green: 0.20, blue: 0.13),
                                Color(red: 0.05, green: 0.09, blue: 0.07)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    /// One slow pass of light, not a loop that never settles. Something that
    /// glints once as you arrive reads as premium; something that pulses
    /// forever reads as an advert.
    @ViewBuilder
    private var sheen: some View {
        if !reduceMotion {
            GeometryReader { geometry in
                LinearGradient(colors: [.clear, Meadow.Pollen.ink.opacity(0.18), .clear],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                    .frame(width: geometry.size.width * 0.5)
                    .offset(x: shine ? geometry.size.width * 1.2 : -geometry.size.width * 0.7)
                    .animation(.easeInOut(duration: 1.4).delay(0.35), value: shine)
            }
            .allowsHitTesting(false)
        }
    }

    // MARK: - Pill

    /// Typeset rather than using the "+" lockup. That asset ships with its own
    /// green gradient, so it cannot be tinted — inside a gold pill it read as
    /// two brands stuck together.
    ///
    /// Deliberately small: it rides beside a display name, so it has to read as
    /// a badge on the person rather than as a row of its own. A full-width band
    /// here was one of seven stacked things above the fold.
    private var pill: some View {
        HStack(spacing: 4) {
            Image(systemName: "sparkles")
                .font(.system(size: 10, weight: .bold))
            Text(title)
                .font(.caption2.weight(.bold))
        }
        .foregroundStyle(Meadow.Pollen.ink)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Meadow.Pollen.ink.opacity(0.14), in: Capsule())
        .overlay(Capsule().strokeBorder(Meadow.Pollen.ink.opacity(0.35), lineWidth: 1))
        .fixedSize()
    }

    // MARK: - Row

    private var row: some View {
        HStack(spacing: 12) {
            Image(systemName: "lock.fill")
                .font(.footnote.weight(.bold))
                .foregroundStyle(Meadow.Pollen.ink)
                .frame(width: 34, height: 34)
                .background(Meadow.Pollen.ink.opacity(0.15), in: Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)

            Text(actionLabel)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Meadow.Pollen.ink)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Meadow.Pollen.ink.opacity(0.15), in: Capsule())
        }
        .padding(12)
        .background(Color(.secondarySystemBackground),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}
