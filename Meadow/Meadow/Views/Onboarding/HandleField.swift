import SwiftUI

/// Checks a handle against the server as somebody types it.
///
/// Availability is server-owned, so a locally valid handle must never be shown
/// as an available one. Two screens needed the same three-state answer —
/// signup and Edit Profile — and getting it wrong in either place produced the
/// same two failures: a handle silently replaced by one invented from an email
/// address, and a Postgres `duplicate key value violates unique constraint`
/// shown to a person as though it meant something to them.
@MainActor
@Observable
final class HandleAvailability {
    enum State: Equatable {
        case empty
        case invalid(String)
        case checking
        case available
        case taken

        /// Whether a form carrying this may be submitted. `checking` is
        /// permissive on purpose: blocking the button while a request is in
        /// flight makes a fast typist feel the form is broken, and the write
        /// still refuses a collision.
        var allowsSubmit: Bool {
            switch self {
            case .available, .checking: return true
            case .empty, .invalid, .taken: return false
            }
        }
    }

    fileprivate(set) var state: State = .empty

    // Fileprivate rather than private so the suggester, in an extension, shares
    // them: one in-flight request at a time, whichever started it.
    fileprivate var task: Task<Void, Never>?
    fileprivate let backend: MeadowBackend
    /// The handle already owned by whoever is editing, which is always free to
    /// them — otherwise saving a profile without touching the handle reports
    /// it as taken.
    private let currentHandle: String?

    init(backend: MeadowBackend, currentHandle: String? = nil) {
        self.backend = backend
        self.currentHandle = currentHandle?.lowercased()
    }

    /// Call on every keystroke. Debounced, and the previous check is cancelled
    /// so a slow response for "de" cannot land after a fast one for "denis".
    func check(_ raw: String) {
        task?.cancel()
        let handle = SignupIdentity.normalizedHandle(raw)

        if handle.isEmpty { state = .empty; return }
        if handle != raw.lowercased() {
            state = .invalid("Letters, numbers and underscores only.")
            return
        }
        if handle.count < 3 {
            state = .invalid("At least 3 characters.")
            return
        }
        if handle.count > SignupIdentity.handleLimit {
            state = .invalid("At most \(SignupIdentity.handleLimit) characters.")
            return
        }
        if handle == currentHandle { state = .available; return }

        state = .checking
        task = Task { [weak self] in
            // Long enough that typing a name does not fire a request per
            // letter, short enough that the answer arrives before a thumb
            // reaches Continue.
            try? await Task.sleep(for: .milliseconds(450))
            guard !Task.isCancelled, let self else { return }
            let free = (try? await self.backend.isHandleAvailable(handle)) ?? true
            guard !Task.isCancelled else { return }
            // Unreachable server reads as available: the write is the real
            // gate, and refusing a handle because the network blinked would
            // strand somebody on a screen they cannot leave.
            self.state = free ? .available : .taken
        }
    }
}

extension HandleAvailability {
    /// Fills in a handle from a display name, offering only one the server has
    /// confirmed is free.
    ///
    /// The old suggester turned the name straight into a handle and showed it,
    /// so the commonest names were offered handles somebody already had and
    /// the field went red on its own suggestion. This tries the candidates
    /// from `SignupIdentity.handleCandidates` one at a time, with the same
    /// request the field uses, and stops at the first free one. Sequential
    /// rather than all at once: the plain name is usually free, so the common
    /// case is one request, and the cap keeps an unlucky name to five.
    ///
    /// `apply` is called with the handle to show, possibly more than once (the
    /// plain name at once so the box is not empty while the server is asked,
    /// then the verified one). The caller decides whether it still wants it;
    /// somebody who started typing their own handle has taken over.
    func suggest(from name: String, apply: @escaping @MainActor (String) -> Void) {
        task?.cancel()
        let candidates = SignupIdentity.handleCandidates(from: name)
        guard let first = candidates.first else { apply(""); state = .empty; return }
        apply(first)
        // Too short to be a handle at all: let the ordinary check say why.
        guard first.count >= 3 else { check(first); return }

        state = .checking
        task = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(450))
            for candidate in candidates {
                guard !Task.isCancelled, let self else { return }
                let free: Bool
                do {
                    free = try await self.backend.isHandleAvailable(candidate)
                } catch {
                    // The server cannot be asked, so nothing can be verified.
                    // Same policy as `check`: show the plain one as usable and
                    // let the profile write be the gate, rather than invent
                    // a numbered handle for a name that may well be free.
                    guard !Task.isCancelled else { return }
                    apply(first)
                    self.state = .available
                    return
                }
                guard !Task.isCancelled else { return }
                if free {
                    apply(candidate)
                    self.state = .available
                    return
                }
            }
            // Every candidate was taken. Leave the plain one showing as taken,
            // which says why and invites typing another.
            guard !Task.isCancelled, let self else { return }
            apply(first)
            self.state = .taken
        }
    }
}

/// The line under a handle field: what is wrong, or that it is free.
struct HandleStatusLabel: View {
    var state: HandleAvailability.State
    var handle: String

    var body: some View {
        Group {
            switch state {
            case .empty:
                Text("Letters, numbers and underscores. 3–\(SignupIdentity.handleLimit) characters.")
                    .foregroundStyle(.secondary)
            case .invalid(let reason):
                Label(reason, systemImage: "exclamationmark.circle")
                    .foregroundStyle(.orange)
            case .checking:
                Label("Checking…", systemImage: "ellipsis.circle")
                    .foregroundStyle(.secondary)
            case .available:
                Label("@\(handle) is free", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(Theme.meadowGreen)
            case .taken:
                Label("@\(handle) is taken — try another", systemImage: "xmark.circle.fill")
                    .foregroundStyle(.red)
            }
        }
        .font(Meadow.helper)
        .fixedSize(horizontal: false, vertical: true)
        .animation(.snappy(duration: 0.15), value: state)
    }
}
