import SwiftUI

/// Which catalog Meadow searches.
///
/// Two, deliberately. The preview catalog is free, needs no account, and gives
/// real 30-second previews — which is everything the app does with a song
/// anyway. Apple Music is the upgrade for people who already pay for it, and
/// saying so plainly is better than discovering the requirement at the first
/// search that fails.
///
/// It comes before the song step now, because that step searches the catalog
/// chosen here. Asking afterwards meant somebody picked a song from one
/// catalog and then switched to another that might not have it.
///
/// Rows, not cards: two options are a list, and a boxed card around each one
/// made a single choice read as two separate decisions.
struct SignupCatalogView: View {
    @Binding var provider: MusicProviderKind
    let onBack: () -> Void
    let onContinue: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let offered: [MusicProviderKind] = [.appleMusic, .previewCatalog]

    var body: some View {
        OnboardingScaffold(
            step: .catalog,
            title: OnboardingStep.catalog.title,
            subtitle: OnboardingStep.catalog.subtitle,
            continueLabel: OnboardingStep.catalog.continueLabel,
            canContinue: true,
            onBack: onBack,
            onContinue: onContinue
        ) {
            VStack(alignment: .leading, spacing: Meadow.Space.l) {
                VStack(spacing: 0) {
                    separator
                    ForEach(Self.offered) { kind in
                        option(kind)
                        separator
                    }
                }

                Text("You can switch any time in Settings.")
                    .font(.footnote)
                    .foregroundStyle(Meadow.inkSecondary)
            }
        }
    }

    private var separator: some View {
        Rectangle().fill(Meadow.fieldBorder).frame(height: 1)
    }

    private func option(_ kind: MusicProviderKind) -> some View {
        let selected = provider == kind
        return Button {
            withAnimation(reduceMotion ? nil : Meadow.Motion.enter(0.22)) { provider = kind }
        } label: {
            HStack(spacing: Meadow.Space.l) {
                CatalogMark.view(for: kind)

                VStack(alignment: .leading, spacing: 2) {
                    Text(kind.catalogName)
                        .font(.headline)
                        .foregroundStyle(Meadow.ink)
                    Text(detail(kind))
                        .font(.subheadline)
                        .foregroundStyle(Meadow.inkSecondary)
                    Text(note(kind))
                        .font(.footnote)
                        .foregroundStyle(Meadow.inkSecondary.opacity(0.7))
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 0)

                radio(selected)
            }
            .padding(.vertical, Meadow.Space.l)
            .contentShape(.rect)
        }
        .buttonStyle(.pressable)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? [.isSelected, .isButton] : .isButton)
        .accessibilityIdentifier("signup.catalog.\(kind.rawValue)")
    }

    private func radio(_ selected: Bool) -> some View {
        ZStack {
            Circle()
                .strokeBorder(Meadow.inkSecondary.opacity(selected ? 0 : 0.6), lineWidth: 1.5)
            if selected {
                Circle().fill(Meadow.accent)
                Image(systemName: "checkmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Meadow.onBrand)
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
        }
        .frame(width: 24, height: 24)
    }

    private func detail(_ kind: MusicProviderKind) -> String {
        switch kind {
        case .appleMusic: return "Your library and the full catalog."
        default:          return "Millions of 30-second previews."
        }
    }

    /// The fine print, said quietly but said here: the subscription is the
    /// thing people find out about too late.
    private func note(_ kind: MusicProviderKind) -> String {
        switch kind {
        case .appleMusic: return "Needs an Apple Music subscription"
        default:          return "Free. Nothing to sign up for."
        }
    }
}
