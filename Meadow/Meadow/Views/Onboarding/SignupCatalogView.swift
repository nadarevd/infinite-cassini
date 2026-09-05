import SwiftUI

/// Which catalog Meadow searches.
///
/// Two, deliberately. The preview catalog is free, needs no account, and gives
/// real 30-second previews — which is everything the app does with a song
/// anyway. Apple Music is the upgrade for people who already pay for it, and
/// saying so plainly is better than discovering the requirement at the first
/// search that fails.
struct SignupCatalogView: View {
    @Binding var provider: MusicProviderKind
    let onBack: () -> Void
    let onContinue: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let offered: [MusicProviderKind] = [.previewCatalog, .appleMusic]

    var body: some View {
        OnboardingScaffold(
            step: .catalog,
            title: OnboardingStep.catalog.title,
            subtitle: OnboardingStep.catalog.subtitle,
            continueLabel: OnboardingStep.catalog.continueLabel,
            canContinue: true,
            footnote: "You can switch catalogs any time in Settings.",
            onBack: onBack,
            onContinue: onContinue
        ) {
            VStack(spacing: 12) {
                ForEach(Self.offered) { kind in
                    option(kind)
                }
            }
        }
    }

    private func option(_ kind: MusicProviderKind) -> some View {
        let selected = provider == kind
        return Button {
            withAnimation(reduceMotion ? nil : Meadow.Motion.enter(0.22)) { provider = kind }
        } label: {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: symbol(kind))
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(selected ? Meadow.onAccent : Meadow.inkSecondary)
                    .frame(width: 46, height: 46)
                    .background {
                        if selected {
                            Circle().fill(Meadow.accent)
                        } else {
                            Circle().fill(Meadow.field)
                                .overlay(Circle().strokeBorder(Meadow.border, lineWidth: 1))
                        }
                    }

                VStack(alignment: .leading, spacing: 4) {
                    Text(kind.displayName)
                        .font(.headline)
                        .foregroundStyle(Meadow.ink)
                    Text(detail(kind))
                        .font(.footnote)
                        .foregroundStyle(Meadow.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.leading)
                    if let caveat = caveat(kind) {
                        Label(caveat, systemImage: "info.circle")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Meadow.inkSecondary)
                            .padding(.top, 2)
                    }
                }

                Spacer(minLength: 0)

                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(selected ? Meadow.accent : Meadow.border)
                    .contentTransition(.symbolEffect(.replace))
            }
            .padding(16)
            .background(selected ? Meadow.accent.opacity(0.08) : Meadow.field,
                        in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(selected ? Meadow.accent : Meadow.border,
                              lineWidth: selected ? 1.5 : 1))
            .contentShape(.rect)
        }
        .buttonStyle(.pressable)
        .accessibilityAddTraits(selected ? [.isSelected, .isButton] : .isButton)
        .accessibilityIdentifier("signup.catalog.\(kind.rawValue)")
    }

    private func symbol(_ kind: MusicProviderKind) -> String {
        switch kind {
        case .appleMusic: return "music.note.house.fill"
        default:          return "waveform"
        }
    }

    private func detail(_ kind: MusicProviderKind) -> String {
        switch kind {
        case .appleMusic:
            return "Your full library and everything in the catalog, searched through Apple Music."
        default:
            return "Millions of songs with real 30-second previews. Nothing to sign up for."
        }
    }

    private func caveat(_ kind: MusicProviderKind) -> String? {
        kind == .appleMusic ? "Needs an Apple Music subscription on this device." : nil
    }
}
