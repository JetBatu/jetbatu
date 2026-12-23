import CloudPersistence
import CockpitDesign
import Foundation
import SwiftUI
import UIKit
@testable import JetBatu

@MainActor
enum SnapshotRenderer {
    static func render<V: View>(
        _ view: V,
        layout: SnapshotLayout,
        dynamicType: DynamicTypeSize = .large,
        colorScheme: ColorScheme = .light
    ) -> UIImage? {
        let size = CGSize(width: layout.width, height: layout.height)
        let host = UIHostingController(
            rootView: view
                .environment(\.dynamicTypeSize, dynamicType)
                .environment(\.colorScheme, colorScheme)
                .frame(width: layout.width, height: layout.height)
        )
        let window = UIWindow(frame: CGRect(origin: .zero, size: size))
        window.rootViewController = host
        window.makeKeyAndVisible()
        host.view.frame = CGRect(origin: .zero, size: size)
        host.view.layoutIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.08))
        host.view.setNeedsLayout()
        host.view.layoutIfNeeded()

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        format.preferredRange = .standard

        let hierarchy = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            host.view.drawHierarchy(in: CGRect(origin: .zero, size: size), afterScreenUpdates: true)
        }
        if pixelSummary(of: hierarchy).colors >= 8 {
            window.isHidden = true
            return hierarchy
        }
        let layered = UIGraphicsImageRenderer(size: size, format: format).image { context in
            host.view.layer.render(in: context.cgContext)
        }
        window.isHidden = true
        return layered
    }

    static func pixelSummary(of image: UIImage) -> (colors: Int, inkRatio: Double) {
        guard let cgImage = image.cgImage else { return (0, 0) }
        let width = cgImage.width
        let height = cgImage.height
        guard width > 0, height > 0 else { return (0, 0) }

        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard
            let context = CGContext(
                data: &bytes,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width * 4,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
        else { return (0, 0) }
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

        var colors: Set<UInt32> = []
        var background: UInt32 = 0
        var ink = 0
        var sampled = 0
        let step = max(1, (width * height) / 40_000)
        var index = 0
        while index < width * height {
            let offset = index * 4
            let packed =
                UInt32(bytes[offset]) << 16 | UInt32(bytes[offset + 1]) << 8 | UInt32(bytes[offset + 2])
            colors.insert(packed)
            if sampled == 0 {
                background = packed
            } else if packed != background {
                ink += 1
            }
            sampled += 1
            index += step
        }
        let ratio = sampled > 1 ? Double(ink) / Double(sampled) : 0
        return (colors.count, ratio)
    }
}

@MainActor
enum EnvironmentFixture {
    static let deterministicProfile = DevicePerformanceProfile.make(totalMemoryBytes: 3_400_000_000)

    static func makeLocalOnlyEnvironment(storeURL: URL? = nil) async throws -> AppEnvironment {
        let url = storeURL ?? temporaryStoreURL()
        let configuration = PersistenceConfiguration.sqlite(at: url, mode: .localOnly)
        let stack = try await PersistenceStack.make(configuration: configuration)
        let environment = AppEnvironment()
        try await environment.install(stack: stack)
        environment.applyDeviceProfile(deterministicProfile)
        return environment
    }

    static func temporaryStoreURL() -> URL {
        let directory = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent("JetBatuTests-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory.appendingPathComponent("JetBatu.sqlite")
    }
}
