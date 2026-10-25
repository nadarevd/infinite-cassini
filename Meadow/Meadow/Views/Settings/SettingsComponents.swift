import SwiftUI

/// The tinted icons on Settings rows (Figma `Settings/Nav Row`, 769:256).
/// Drawn from the Figma icon set, bundled as template SVGs.
enum SettingsIcon: String, CaseIterable {
    case sparkles, music, sprout, bell, person, pencil, palette, shield, appearance, gift, help, doc,
         hand, mute, mail, play, lock, image, camera, bubble, bubbles

    var image: Image { Image("settings-\(rawValue)") }
}

extension Meadow {
    /// The tile behind a Settings row's icon (Figma `accent/primary`).
    static let settingsTile = Color(red: 0.263, green: 0.780, blue: 0.478)
}

/// The 30 pt rounded tile with an 18 pt icon. It keeps its size at every text
/// size, so a column of rows stays aligned.
struct SettingsTile: View {
    var icon: SettingsIcon
    var fill: Color = Meadow.settingsTile
    var ink: Color = .white

    var body: some View {
        icon.image
            .resizable()
            .scaledToFit()
            .frame(width: 18, height: 18)
            .foregroundStyle(ink)
            .frame(width: 30, height: 30)
            .background(fill, in: .rect(cornerRadius: 8, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// A Settings row's content: optional tile, label, and an optional value.
///
/// At the accessibility text sizes the value moves under the label, so the
/// label never truncates (Figma notes, 782:3176). Reads as "label, value".
struct SettingsRowLabel: View {
    var title: String
    var icon: SettingsIcon?
    var tileFill: Color = Meadow.settingsTile
    var tileInk: Color = .white
    var value: String?
    var titleColor: Color = Meadow.ink

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(spacing: 12) {
            if let icon { SettingsTile(icon: icon, fill: tileFill, ink: tileInk) }
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 2) {
                    titleText
                    if let value, !value.isEmpty { valueText(value) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                titleText
                Spacer(minLength: 8)
                if let value, !value.isEmpty {
                    valueText(value).lineLimit(1)
                }
            }
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    private var titleText: some View {
        Text(title)
            .foregroundStyle(titleColor)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func valueText(_ value: String) -> some View {
        Text(value).foregroundStyle(.secondary)
    }
}

/// A row that pushes a sub-page: tile, label, value and the system chevron.
struct SettingsNavRow<Destination: View>: View {
    var title: String
    var icon: SettingsIcon?
    var tileFill: Color = Meadow.settingsTile
    var tileInk: Color = .white
    var value: String?
    @ViewBuilder var destination: () -> Destination

    var body: some View {
        NavigationLink(destination: destination) {
            SettingsRowLabel(title: title, icon: icon, tileFill: tileFill, tileInk: tileInk, value: value)
        }
    }
}

/// A row that leaves the app (mail, Safari), drawn like a nav row with a
/// chevron so it reads as "goes somewhere".
struct SettingsLinkRow: View {
    var title: String
    var icon: SettingsIcon?
    var destination: URL

    var body: some View {
        Link(destination: destination) {
            HStack(spacing: 8) {
                SettingsRowLabel(title: title, icon: icon)
                SettingsChevron()
            }
        }
        .accessibilityAddTraits(.isLink)
    }
}

/// A button row that looks like a nav row (opens a sheet or a cover).
struct SettingsButtonRow: View {
    var title: String
    var icon: SettingsIcon?
    var value: String?
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                SettingsRowLabel(title: title, icon: icon, value: value)
                SettingsChevron()
            }
        }
        .buttonStyle(.plain)
    }
}

/// The chevron `NavigationLink` draws, for rows that are not links.
struct SettingsChevron: View {
    var body: some View {
        Image(systemName: "chevron.right")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.tertiary)
            .accessibilityHidden(true)
    }
}

/// The small "Meadow+" pill (Figma 771:334).
struct MeadowPlusPill: View {
    var body: some View {
        Text("Meadow+")
            .font(.caption.weight(.semibold))
            .foregroundStyle(Meadow.Pollen.ink)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Meadow.Pollen.soft, in: .rect(cornerRadius: 10))
    }
}

/// Meadow's community pages. Plain links, with no quest or reward attached;
/// `Link` opens them in the X or Discord app when installed, Safari otherwise.
enum SettingsCommunity {
    static let x = URL(string: "https://x.com/themeadowapp")!
    static let discord = URL(string: "https://discord.com/invite/3eS82jc6uR")!
}

/// Settings' email addresses, in one place.
enum SettingsMail {
    static let support = URL(string: "mailto:\(Meadow.supportEmail)?subject=Meadow%20support")!
    static let safety = URL(string: "mailto:\(Meadow.supportEmail)?subject=Meadow%20safety")!
}
