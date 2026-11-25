import Observation

/// Counts Observation change signals for a read, re-arming after each one so
/// a repeated signal inside one operation is counted too.
final class ChangeCounter: @unchecked Sendable {
    private(set) var count = 0
    private let read: () -> Void

    init(_ read: @escaping () -> Void) {
        self.read = read
        arm()
    }

    private func arm() {
        withObservationTracking(read) { [self] in
            count += 1
            arm()
        }
    }
}
