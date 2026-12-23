import Foundation

public enum JetBatuDeepLink {
    public static let scheme = "jetbatu"

    public static var flight: URL {
        url(host: "flight")
    }

    public static var planner: URL {
        url(host: "planner")
    }

    public static var logbook: URL {
        url(host: "logbook")
    }

    public static var settings: URL {
        url(host: "settings")
    }

    public static func quickDepart(minutes: Int) -> URL {
        URL(string: "\(scheme)://quick-depart?minutes=\(max(1, minutes))")
            ?? url(host: "planner")
    }

    public static func minutes(from url: URL) -> Int? {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
            let raw = components.queryItems?.first(where: { $0.name == "minutes" })?.value,
            let minutes = Int(raw)
        else { return nil }
        return max(1, minutes)
    }

    private static func url(host: String) -> URL {
        URL(string: "\(scheme)://\(host)") ?? URL(fileURLWithPath: "/")
    }
}
