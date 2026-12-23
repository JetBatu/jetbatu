import Foundation

public struct ActiveFlightAppGroupStore {
    public static let defaultSuiteName = "group.com.jetbatu.shared"
    public static let snapshotKey = "jetbatu.activeFlight.snapshot"
    public static let canaryKey = "jetbatu.appgroup.canary"

    public let suiteName: String

    public init(suiteName: String = ActiveFlightAppGroupStore.defaultSuiteName) {
        self.suiteName = suiteName
    }

    public var resolvesSharedSuite: Bool {
        resolve().isShared
    }

    public func load() -> ActiveFlightSnapshot? {
        let backend = resolve().defaults
        guard let data = backend.data(forKey: Self.snapshotKey) else { return nil }
        return try? JSONDecoder().decode(ActiveFlightSnapshot.self, from: data)
    }

    public func save(_ snapshot: ActiveFlightSnapshot) {
        let backend = resolve().defaults
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        backend.set(data, forKey: Self.snapshotKey)
    }

    public func clear() {
        let backend = resolve().defaults
        backend.removeObject(forKey: Self.snapshotKey)
    }

    private func resolve() -> (defaults: UserDefaults, isShared: Bool) {
        if let shared = UserDefaults(suiteName: suiteName) {
            shared.set(true, forKey: Self.canaryKey)
            let writable = shared.bool(forKey: Self.canaryKey)
            shared.removeObject(forKey: Self.canaryKey)
            if writable {
                return (shared, true)
            }
        }
        return (.standard, false)
    }
}
