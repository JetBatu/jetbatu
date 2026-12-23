import CoreData
import Foundation
#if canImport(Security)
import Security
#endif

public enum StoreMode: String, Codable, Sendable, CaseIterable {
    case cloudKit
    case localOnly
}

public enum StoreLocation: Equatable, Sendable {
    case inMemory
    case sqlite(URL)

    public var displayURL: String {
        switch self {
        case .inMemory: return "memory"
        case .sqlite(let url): return url.lastPathComponent
        }
    }
}

public struct PersistenceConfiguration: Equatable, Sendable {
    public static let containerIdentifier = "iCloud.com.jetbatu.app"
    public static let defaultStoreFilename = "JetBatu.sqlite"

    public var mode: StoreMode
    public var location: StoreLocation
    public var cloudKitContainerIdentifier: String
    public var enableHistoryTracking: Bool
    public var enableRemoteChangeNotifications: Bool

    public init(
        mode: StoreMode,
        location: StoreLocation,
        cloudKitContainerIdentifier: String = PersistenceConfiguration.containerIdentifier,
        enableHistoryTracking: Bool = true,
        enableRemoteChangeNotifications: Bool = true
    ) {
        self.mode = mode
        self.location = location
        self.cloudKitContainerIdentifier = cloudKitContainerIdentifier
        self.enableHistoryTracking = enableHistoryTracking
        self.enableRemoteChangeNotifications = enableRemoteChangeNotifications
    }

    public static func inMemory(
        mode: StoreMode = .localOnly,
        enableHistoryTracking: Bool = false
    ) -> PersistenceConfiguration {
        PersistenceConfiguration(
            mode: mode,
            location: .inMemory,
            enableHistoryTracking: enableHistoryTracking,
            enableRemoteChangeNotifications: false
        )
    }

    public static func sqlite(
        at url: URL,
        mode: StoreMode = .localOnly,
        enableHistoryTracking: Bool = true
    ) -> PersistenceConfiguration {
        PersistenceConfiguration(
            mode: mode,
            location: .sqlite(url),
            enableHistoryTracking: enableHistoryTracking,
            enableRemoteChangeNotifications: true
        )
    }

    public static func applicationDefault(directory: URL? = nil, mode: StoreMode = .localOnly) throws -> PersistenceConfiguration {
        let base: URL
        if let directory {
            base = directory
        } else {
            base = try FileManager.default.url(
                for: .applicationSupportDirectory,
                in: .userDomainMask,
                appropriateFor: nil,
                create: true
            )
        }
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return .sqlite(at: base.appendingPathComponent(defaultStoreFilename), mode: mode)
    }
}

public enum CloudEntitlementProbe {
    public static let environmentOverrideKey = "JETBATU_LOCAL_ONLY"
    public static let containerInfoKey = "JetBatuCloudKitContainer"
    public static let icloudContainerEntitlement = "com.apple.developer.icloud-container-identifiers"

    public static func isCloudKitAvailable(
        environment: [String: String] = ProcessInfo.processInfo.environment,
        informationDictionary: [String: Any]? = Bundle.main.infoDictionary
    ) -> Bool {
        if environment[environmentOverrideKey] == "1" { return false }
        guard let declared = informationDictionary?[containerInfoKey] as? String, !declared.isEmpty else {
            return false
        }
        #if os(macOS)
        return hasEntitlement(icloudContainerEntitlement)
        #else
        return true
        #endif
    }

    #if os(macOS)
    static func hasEntitlement(_ key: String) -> Bool {
        guard let task = SecTaskCreateFromSelf(nil) else { return false }
        guard let value = SecTaskCopyValueForEntitlement(task, key as CFString, nil) else { return false }
        if let identifiers = value as? [String] {
            return identifiers.contains(PersistenceConfiguration.containerIdentifier)
        }
        return false
    }
    #endif

    public static func resolvedMode(
        environment: [String: String] = ProcessInfo.processInfo.environment,
        informationDictionary: [String: Any]? = Bundle.main.infoDictionary
    ) -> StoreMode {
        isCloudKitAvailable(environment: environment, informationDictionary: informationDictionary)
            ? .cloudKit
            : .localOnly
    }
}

public enum PersistenceStackError: Error, Equatable, Sendable {
    case missingStoreDescription
    case cloudKitUnavailable
}

public final class PersistenceStack: @unchecked Sendable {
    public let container: NSPersistentContainer
    public let mode: StoreMode
    public let location: StoreLocation
    public let fellBackToLocalOnly: Bool

    private init(container: NSPersistentContainer, mode: StoreMode, location: StoreLocation, fellBack: Bool) {
        self.container = container
        self.mode = mode
        self.location = location
        self.fellBackToLocalOnly = fellBack
    }

    public static func make(configuration: PersistenceConfiguration) async throws -> PersistenceStack {
        if configuration.mode == .cloudKit {
            do {
                let container = makeContainer(configuration, mode: .cloudKit)
                try await loadStores(container)
                return PersistenceStack(
                    container: container,
                    mode: .cloudKit,
                    location: configuration.location,
                    fellBack: false
                )
            } catch {
                var fallback = configuration
                fallback.mode = .localOnly
                fallback.enableHistoryTracking = true
                let container = makeContainer(fallback, mode: .localOnly)
                try await loadStores(container)
                return PersistenceStack(
                    container: container,
                    mode: .localOnly,
                    location: fallback.location,
                    fellBack: true
                )
            }
        }
        let container = makeContainer(configuration, mode: .localOnly)
        try await loadStores(container)
        return PersistenceStack(
            container: container,
            mode: .localOnly,
            location: configuration.location,
            fellBack: false
        )
    }

    public static func makeLocalOnly(location: StoreLocation = .inMemory) async throws -> PersistenceStack {
        try await make(configuration: .inMemory(mode: .localOnly).with(location: location))
    }

    public var storeDescription: NSPersistentStoreDescription? {
        container.persistentStoreDescriptions.first
    }

    public var historyTrackingEnabled: Bool {
        storeDescription?.options[NSPersistentHistoryTrackingKey] as? Bool ?? false
    }

    public var remoteChangeNotificationsEnabled: Bool {
        storeDescription?.options[NSPersistentStoreRemoteChangeNotificationPostOptionKey] as? Bool ?? false
    }

    public func destroyStore() throws {
        guard let description = container.persistentStoreDescriptions.first,
            let url = description.url
        else { return }
        let coordinator = container.persistentStoreCoordinator
        for store in coordinator.persistentStores {
            try coordinator.remove(store)
        }
        let sidecars = ["", "-wal", "-shm", "-journal"].map { URL(fileURLWithPath: url.path + $0) }
        for file in sidecars where FileManager.default.fileExists(atPath: file.path) {
            try FileManager.default.removeItem(at: file)
        }
    }

    private static func makeContainer(_ configuration: PersistenceConfiguration, mode: StoreMode) -> NSPersistentContainer {
        let model = ManagedObjectModelFactory.makeModel()
        let container: NSPersistentContainer
        if mode == .cloudKit {
            container = NSPersistentCloudKitContainer(name: ManagedObjectModelFactory.modelName, managedObjectModel: model)
        } else {
            container = NSPersistentContainer(name: ManagedObjectModelFactory.modelName, managedObjectModel: model)
        }
        let description = makeStoreDescription(configuration, mode: mode)
        container.persistentStoreDescriptions = [description]
        container.viewContext.automaticallyMergesChangesFromParent = true
        container.viewContext.mergePolicy = NSMergePolicy(merge: .mergeByPropertyObjectTrumpMergePolicyType)
        return container
    }

    private static func makeStoreDescription(
        _ configuration: PersistenceConfiguration,
        mode: StoreMode
    ) -> NSPersistentStoreDescription {
        let description: NSPersistentStoreDescription
        switch configuration.location {
        case .inMemory:
            description = NSPersistentStoreDescription()
            description.type = NSPersistentStore.StoreType.inMemory.rawValue
            description.url = URL(fileURLWithPath: "/dev/null")
        case .sqlite(let url):
            description = NSPersistentStoreDescription(url: url)
            description.type = NSPersistentStore.StoreType.sqlite.rawValue
        }
        description.shouldMigrateStoreAutomatically = true
        description.shouldInferMappingModelAutomatically = true
        description.setOption(true as NSNumber, forKey: NSMigratePersistentStoresAutomaticallyOption)
        description.setOption(true as NSNumber, forKey: NSInferMappingModelAutomaticallyOption)
        if configuration.enableHistoryTracking {
            description.setOption(true as NSNumber, forKey: NSPersistentHistoryTrackingKey)
        }
        if configuration.enableRemoteChangeNotifications {
            description.setOption(true as NSNumber, forKey: NSPersistentStoreRemoteChangeNotificationPostOptionKey)
        }
        if mode == .cloudKit {
            description.cloudKitContainerOptions = NSPersistentCloudKitContainerOptions(
                containerIdentifier: configuration.cloudKitContainerIdentifier
            )
        }
        return description
    }

    private static func loadStores(_ container: NSPersistentContainer) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            container.loadPersistentStores { _, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume()
                }
            }
        }
    }
}

extension PersistenceConfiguration {
    public func with(location: StoreLocation) -> PersistenceConfiguration {
        var copy = self
        copy.location = location
        return copy
    }

    public func with(mode: StoreMode) -> PersistenceConfiguration {
        var copy = self
        copy.mode = mode
        return copy
    }
}
