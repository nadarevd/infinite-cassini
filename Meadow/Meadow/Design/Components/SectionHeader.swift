import SwiftUI

/// A list section title with an optional trailing detail, such as the catalog
/// a set of results comes from.
struct SectionHeader: View {
    var title: String
    var detail: String?

    @Environment(\.listInset) private var inset

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.title3.bold())
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            if let detail {
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .lineLimit(1)
        .padding(.horizontal, inset)
        .padding(.top, 20)
        .padding(.bottom, 8)
    }
}

extension EnvironmentValues {
    /// The side inset of list rows, section headers and shelves.
    ///
    /// 16pt, the system's own list inset, everywhere a sheet hosts them. The
    /// signup song step reuses the same search components inside a page with
    /// 24pt margins, and sets this so its rows line up with its headline
    /// rather than sitting 8pt proud of it.
    @Entry var listInset: CGFloat = 16
}
