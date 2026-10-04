import SwiftUI

/// Edit Profile's website and location, as `MeadowField`s.
///
/// The rules are `ProfileLinks`'; this view only shows them. The website is
/// checked as it is typed, but its error waits until the field is left, so
/// nobody is told off halfway through "example.c".
struct ProfileLinksFields: View {
    @Binding var website: String
    @Binding var location: String

    private enum Field { case website, location }
    @FocusState private var focus: Field?

    private var check: ProfileLinks.Website { ProfileLinks.website(website) }

    var body: some View {
        VStack(alignment: .leading, spacing: Meadow.Space.l) {
            MeadowField(label: "Website",
                        helper: websiteHelper,
                        status: showsWebsiteError ? .error : .neutral,
                        accessory: showsWebsiteError ? .error : .clear { website = "" },
                        hasText: !website.isEmpty,
                        isFocused: focus == .website,
                        onActivate: { focus = .website }, input: {
                TextField(text: $website) { Text(verbatim: "example.com") }
                    .keyboardType(.URL)
                    .textContentType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.next)
                    .focused($focus, equals: .website)
                    .onSubmit { focus = .location }
            })

            MeadowField(label: "Location",
                        accessory: .count(location.count, limit: ProfileLinks.locationMaxLength),
                        hasText: !location.isEmpty,
                        isFocused: focus == .location,
                        onActivate: { focus = .location }, input: {
                TextField(text: $location) { Text(verbatim: "Toronto") }
                    .textContentType(.addressCity)
                    .submitLabel(.done)
                    .focused($focus, equals: .location)
                    .onSubmit { focus = nil }
                    .onChange(of: location) { _, newValue in
                        if newValue.count > ProfileLinks.locationMaxLength {
                            location = String(newValue.prefix(ProfileLinks.locationMaxLength))
                        }
                    }
            })
        }
        .padding(.vertical, Meadow.Space.xs)
    }

    private var showsWebsiteError: Bool {
        if case .invalid = check { return focus != .website }
        return false
    }

    private var websiteHelper: String? {
        if case .invalid(let reason) = check, focus != .website { return reason }
        return nil
    }
}
