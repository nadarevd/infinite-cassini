import SwiftUI

/// What a cosmetic picker's bottom button does for the item in focus.
enum CosmeticAction: Equatable {
    /// Put it on.
    case use
    /// Already on: nothing to do.
    case wearing
    /// A Meadow+ item while Meadow+ is on sale: opens the paywall.
    case seePlus
    /// Not yours yet: the button shows "Use" but cannot be pressed.
    case locked

    var title: String {
        switch self {
        case .use, .locked: "Use"
        case .wearing: "Wearing"
        case .seePlus: "See Meadow+"
        }
    }

    var isEnabled: Bool { self == .use || self == .seePlus }
}

/// The badge in a locked tile's corner.
enum CosmeticLock: Equatable {
    case locked
    case plus
}

/// The grid's columns: three, two from the first accessibility size, one
/// from the third, so names never truncate (Figma notes, 782:3176).
enum CosmeticGrid {
    static func columnCount(_ size: DynamicTypeSize) -> Int {
        if size >= .accessibility3 { return 1 }
        if size >= .accessibility1 { return 2 }
        return 3
    }
}

/// A picker sheet (Figma `Cosmetics pickers`, 786:5255): Cancel, title, Done;
/// a sticky preview with the name and status of the item in focus; the
/// gallery; and a sticky button that puts it on.
struct CosmeticPickerScaffold<Preview: View, Gallery: View>: View {
    var title: String
    var name: String
    var status: String
    var action: CosmeticAction
    var onAction: () -> Void
    var onDone: () -> Void
    @ViewBuilder var preview: () -> Preview
    @ViewBuilder var gallery: () -> Gallery

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var isScrolled = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Largest text: the header scrolls with the gallery, so the
                // tiles keep the screen.
                if !typeSize.isAccessibilitySize { header }
                ScrollView {
                    if typeSize.isAccessibilitySize { header }
                    gallery()
                        .padding(.horizontal, 16)
                        .padding(.top, 18)
                        .padding(.bottom, 24)
                }
                .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 1 } action: { _, scrolled in
                    isScrolled = scrolled
                }
            }
            .background(Color(.systemGroupedBackground))
            .safeAreaInset(edge: .bottom, spacing: 0) { useBar }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { onDone() }
                        .fontWeight(.semibold)
                        .tint(Meadow.settingsTile)
                }
            }
        }
    }

    /// Fixed above the gallery: the preview in context, then what it is.
    private var header: some View {
        VStack(spacing: 18) {
            preview()
                .clipShape(.rect(cornerRadius: 26, style: .continuous))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Preview, \(name)")
            VStack(spacing: 4) {
                Text(name)
                    .font(.title3.bold())
                    .foregroundStyle(Meadow.ink)
                Text(status)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 14)
        .frame(maxWidth: .infinity)
        .background(Color(.systemGroupedBackground))
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color(.separator))
                .frame(height: 0.5)
                .opacity(isScrolled ? 1 : 0)
        }
    }

    private var buttonInk: Color {
        guard action.isEnabled else { return Meadow.buttonDisabledLabel }
        return action == .seePlus ? Meadow.Pollen.onFill : .white
    }

    private var buttonFill: Color {
        guard action.isEnabled else { return Meadow.buttonDisabledFill }
        return action == .seePlus ? Meadow.Pollen.fill : Meadow.settingsTile
    }

    private var useBar: some View {
        Button(action: onAction) {
            Text(action.title)
                .font(.body.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .foregroundStyle(buttonInk)
                .background(buttonFill, in: .rect(cornerRadius: 26, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(!action.isEnabled)
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(Color(.systemGroupedBackground))
        .overlay(alignment: .top) {
            Rectangle().fill(Color(.separator)).frame(height: 0.5)
        }
        .accessibilityIdentifier("cosmetics.use")
    }
}

/// A heading in a gallery: "Free" (headline) or "Weather" (subheadline).
struct CosmeticGalleryHeading: View {
    var title: String
    var isGroup: Bool

    var body: some View {
        Text(title)
            .font(isGroup ? .headline : .subheadline)
            .foregroundStyle(isGroup ? Meadow.ink : Color.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
            .padding(.top, isGroup ? 8 : 0)
            .accessibilityAddTraits(.isHeader)
    }
}

/// One tile: big art, its name under it. Selected tiles carry a ring and a
/// check, and the name turns green and bold, so the state never rests on
/// colour alone. Locked tiles are dimmed with a lock or Meadow+ badge.
struct CosmeticTile<Art: View>: View {
    var name: String
    var isSelected: Bool
    var isWearing: Bool
    var lock: CosmeticLock?
    /// How it is had, read out for a locked tile.
    var hint: String?
    /// Width over height of the art: 1, or wider in a single column.
    var artAspect: CGFloat = 1
    var action: () -> Void
    @ViewBuilder var art: () -> Art

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Color.clear
                    .aspectRatio(artAspect, contentMode: .fit)
                    .overlay { art() }
                    .overlay {
                        if lock == .locked { Color.black.opacity(0.45) }
                    }
                    .background(Color(.secondarySystemGroupedBackground))
                    .clipShape(.rect(cornerRadius: 22, style: .continuous))
                    .overlay {
                        if isSelected {
                            RoundedRectangle(cornerRadius: 22, style: .continuous)
                                .strokeBorder(Meadow.settingsTile, lineWidth: 3)
                        }
                    }
                    .overlay(alignment: .topTrailing) {
                        if isSelected {
                            Image(systemName: "checkmark")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 26, height: 26)
                                .background(Meadow.settingsTile, in: .circle)
                                .padding(8)
                        }
                    }
                    .overlay(alignment: .topLeading) {
                        if let lock { badge(lock).padding(8) }
                    }
                Text(name)
                    .font(isSelected ? .caption.weight(.semibold) : .caption)
                    .foregroundStyle(isSelected ? Meadow.settingsTile : Color.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.accessibilityLabel(name: name, isSelected: isSelected, isWearing: isWearing,
                                                    lock: lock, hint: hint))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    @ViewBuilder private func badge(_ lock: CosmeticLock) -> some View {
        switch lock {
        case .locked:
            SettingsIcon.lock.image
                .resizable().scaledToFit()
                .frame(width: 15, height: 15)
                .foregroundStyle(Meadow.ink)
                .frame(width: 30, height: 30)
                .background(Color(.secondarySystemGroupedBackground), in: .circle)
        case .plus:
            SettingsIcon.sparkles.image
                .resizable().scaledToFit()
                .frame(width: 15, height: 15)
                .foregroundStyle(Meadow.Pollen.onFill)
                .frame(width: 30, height: 30)
                .background(Meadow.Pollen.fill, in: .circle)
        }
    }

    /// "Aurora, locked. Walk 50 km in one month." or "Golden Hour, selected, wearing".
    static func accessibilityLabel(name: String, isSelected: Bool, isWearing: Bool,
                                   lock: CosmeticLock?, hint: String?) -> String {
        var parts = [name]
        if let lock {
            parts.append(lock == .plus ? "part of Meadow+" : "locked")
            if let hint, !hint.isEmpty { return parts.joined(separator: ", ") + ". " + hint }
        }
        if isSelected { parts.append("selected") }
        if isWearing { parts.append("wearing") }
        return parts.joined(separator: ", ")
    }
}
