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

    private(set) var state: State = .empty

    private var task: Task<Void, Never>?
    private let backend: MeadowBackend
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
