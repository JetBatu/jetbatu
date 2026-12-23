import CoreLocation
import MapKit
import SwiftUI

public enum CockpitMapMode: String, Codable, Sendable, CaseIterable, Identifiable {
    case fullRoute
    case followAircraft

    public var id: String { rawValue }
    public var titleKey: String { "cockpit.mapMode.\(rawValue)" }
}

public struct MapProjection: Equatable, Sendable {
    public let minLatitude: Double
    public let maxLatitude: Double
    public let minLongitude: Double
    public let maxLongitude: Double
    public let unwrappedLongitudes: [Double]

    public init(coordinates: [MapPoint]) {
        let latitudes = coordinates.map(\.latitude)
        let unwrapped = MapProjection.unwrapLongitudes(coordinates.map(\.longitude))
        var lowerLatitude = latitudes.min() ?? -90
        var upperLatitude = latitudes.max() ?? 90
        var lowerLongitude = unwrapped.min() ?? -180
        var upperLongitude = unwrapped.max() ?? 180
        if upperLatitude - lowerLatitude < 1 { lowerLatitude -= 0.5; upperLatitude += 0.5 }
        if upperLongitude - lowerLongitude < 1 { lowerLongitude -= 0.5; upperLongitude += 0.5 }
        self.minLatitude = max(-90, lowerLatitude)
        self.maxLatitude = min(90, upperLatitude)
        self.minLongitude = lowerLongitude
        self.maxLongitude = upperLongitude
        self.unwrappedLongitudes = unwrapped
    }

    public static func unwrapLongitudes(_ longitudes: [Double]) -> [Double] {
        guard var previous = longitudes.first else { return [] }
        var output: [Double] = [previous]
        for longitude in longitudes.dropFirst() {
            var adjusted = longitude
            while adjusted - previous > 180 { adjusted -= 360 }
            while previous - adjusted > 180 { adjusted += 360 }
            output.append(adjusted)
            previous = adjusted
        }
        return output
    }

    public var longitudeSpan: Double {
        max(0.0001, maxLongitude - minLongitude)
    }

    public var latitudeSpan: Double {
        max(0.0001, maxLatitude - minLatitude)
    }

    public func point(latitude: Double, unwrappedLongitude: Double, in size: CGSize) -> CGPoint {
        let x = (unwrappedLongitude - minLongitude) / longitudeSpan
        let y = (maxLatitude - latitude) / latitudeSpan
        return CGPoint(x: x * size.width, y: y * size.height)
    }

    public func point(for mapPoint: MapPoint, at index: Int, in size: CGSize) -> CGPoint {
        let longitude = index < unwrappedLongitudes.count ? unwrappedLongitudes[index] : mapPoint.longitude
        return point(latitude: mapPoint.latitude, unwrappedLongitude: longitude, in: size)
    }

    public var graticuleLongitudes: [Double] {
        stride(from: -180.0, through: 180.0, by: 30.0).filter { $0 >= minLongitude - 30 && $0 <= maxLongitude + 30 }
    }

    public var graticuleLatitudes: [Double] {
        stride(from: -60.0, through: 60.0, by: 30.0).filter { $0 >= minLatitude - 30 && $0 <= maxLatitude + 30 }
    }
}

public struct MapPoint: Hashable, Sendable {
    public let latitude: Double
    public let longitude: Double

    public init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }

    public var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

public struct RouteOverlayModel: Equatable, Sendable {
    public let points: [MapPoint]
    public let originLabel: String
    public let destinationLabel: String

    public init(points: [MapPoint], originLabel: String, destinationLabel: String) {
        self.points = points
        self.originLabel = originLabel
        self.destinationLabel = destinationLabel
    }

    public var projection: MapProjection {
        MapProjection(coordinates: points)
    }
}

public struct DeterministicMapView: View {
    public let route: RouteOverlayModel?
    public let palette: ThemePalette
    public let progress: Double

    public init(route: RouteOverlayModel?, palette: ThemePalette, progress: Double = 1.0) {
        self.route = route
        self.palette = palette
        self.progress = progress
    }

    public var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(palette.mapWater.color))
            guard let route, !route.points.isEmpty else { return }
            let projection = route.projection

            for longitude in projection.graticuleLongitudes {
                var line = Path()
                line.move(to: CGPoint(x: 0, y: 0))
                let x = projection.point(
                    latitude: projection.maxLatitude,
                    unwrappedLongitude: longitude,
                    in: size
                ).x
                line.move(to: CGPoint(x: x, y: 0))
                line.addLine(to: CGPoint(x: x, y: size.height))
                context.stroke(line, with: .color(palette.secondaryText.color.opacity(0.15)), lineWidth: 0.5)
            }
            for latitude in projection.graticuleLatitudes {
                let y = projection.point(latitude: latitude, unwrappedLongitude: 0, in: size).y
                var line = Path()
                line.move(to: CGPoint(x: 0, y: y))
                line.addLine(to: CGPoint(x: size.width, y: y))
                context.stroke(line, with: .color(palette.secondaryText.color.opacity(0.15)), lineWidth: 0.5)
            }

            var path = Path()
            var rendered: [CGPoint] = []
            for (index, point) in route.points.enumerated() {
                rendered.append(projection.point(for: point, at: index, in: size))
            }
            let visibleCount = max(2, Int(Double(rendered.count) * max(0.02, min(1.0, progress))))
            guard let first = rendered.first else { return }
            path.move(to: first)
            for point in rendered.prefix(visibleCount).dropFirst() {
                path.addLine(to: point)
            }
            context.stroke(path, with: .color(palette.routeInk.color), lineWidth: 2.5)

            if let start = rendered.first {
                var origin = Path()
                origin.addEllipse(in: CGRect(x: start.x - 5, y: start.y - 5, width: 10, height: 10))
                context.fill(origin, with: .color(palette.routeInk.color))
            }
            if let end = rendered.prefix(visibleCount).last {
                var aircraft = Path()
                aircraft.addEllipse(in: CGRect(x: end.x - 7, y: end.y - 7, width: 14, height: 14))
                context.fill(aircraft, with: .color(palette.accent.color))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(accessibilityDescription))
    }

    private var accessibilityDescription: String {
        guard let route, !route.points.isEmpty else { return "" }
        return "\(route.originLabel) to \(route.destinationLabel)"
    }
}

#if os(iOS)
import UIKit

public struct InteractiveRouteMap: UIViewRepresentable {
    public let route: RouteOverlayModel
    public let palette: ThemePalette
    public let allowsRealisticElevation: Bool
    public let followsAircraft: Bool
    public let allowsCameraMotion: Bool

    public init(
        route: RouteOverlayModel,
        palette: ThemePalette,
        allowsRealisticElevation: Bool = true,
        followsAircraft: Bool = false,
        allowsCameraMotion: Bool = true
    ) {
        self.route = route
        self.palette = palette
        self.allowsRealisticElevation = allowsRealisticElevation
        self.followsAircraft = followsAircraft
        self.allowsCameraMotion = allowsCameraMotion
    }

    public func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.delegate = context.coordinator
        map.isRotateEnabled = false
        map.isPitchEnabled = allowsRealisticElevation
        map.pointOfInterestFilter = .excludingAll
        apply(map)
        return map
    }

    public func updateUIView(_ map: MKMapView, context: Context) {
        map.removeOverlays(map.overlays)
        map.removeAnnotations(map.annotations)
        apply(map)
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator(palette: palette)
    }

    private func apply(_ map: MKMapView) {
        var coordinates = route.points.map(\.coordinate)
        guard !coordinates.isEmpty else { return }
        let polyline = MKPolyline(coordinates: &coordinates, count: coordinates.count)
        map.addOverlay(polyline)
        let origin = MKPointAnnotation()
        origin.coordinate = coordinates[0]
        origin.title = route.originLabel
        let destination = MKPointAnnotation()
        destination.coordinate = coordinates[coordinates.count - 1]
        destination.title = route.destinationLabel
        map.addAnnotations([origin, destination])

        if #available(iOS 17.0, macOS 14.0, *) {
            let configuration = MKStandardMapConfiguration(elevationStyle: allowsRealisticElevation ? .realistic : .flat)
            map.preferredConfiguration = configuration
        }
        let rect = polyline.boundingMapRect.insetBy(
            dx: -polyline.boundingMapRect.size.width * 0.25,
            dy: -polyline.boundingMapRect.size.height * 0.25
        )
        map.setVisibleMapRect(rect, animated: allowsCameraMotion)
    }

    public final class Coordinator: NSObject, MKMapViewDelegate {
        private let palette: ThemePalette

        init(palette: ThemePalette) {
            self.palette = palette
        }

        public func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            guard let polyline = overlay as? MKPolyline else {
                return MKOverlayRenderer(overlay: overlay)
            }
            let renderer = MKPolylineRenderer(polyline: polyline)
            renderer.strokeColor = UIColor(
                red: palette.routeInk.red,
                green: palette.routeInk.green,
                blue: palette.routeInk.blue,
                alpha: 1
            )
            renderer.lineWidth = 3
            return renderer
        }
    }
}
#elseif os(macOS)
import AppKit

public struct InteractiveRouteMap: NSViewRepresentable {
    public let route: RouteOverlayModel
    public let palette: ThemePalette
    public let allowsRealisticElevation: Bool
    public let followsAircraft: Bool
    public let allowsCameraMotion: Bool

    public init(
        route: RouteOverlayModel,
        palette: ThemePalette,
        allowsRealisticElevation: Bool = true,
        followsAircraft: Bool = false,
        allowsCameraMotion: Bool = true
    ) {
        self.route = route
        self.palette = palette
        self.allowsRealisticElevation = allowsRealisticElevation
        self.followsAircraft = followsAircraft
        self.allowsCameraMotion = allowsCameraMotion
    }

    public func makeNSView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.delegate = context.coordinator
        map.isRotateEnabled = false
        map.isPitchEnabled = allowsRealisticElevation
        map.pointOfInterestFilter = .excludingAll
        apply(map)
        return map
    }

    public func updateNSView(_ map: MKMapView, context: Context) {
        map.removeOverlays(map.overlays)
        map.removeAnnotations(map.annotations)
        apply(map)
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator(palette: palette)
    }

    private func apply(_ map: MKMapView) {
        var coordinates = route.points.map(\.coordinate)
        guard !coordinates.isEmpty else { return }
        let polyline = MKPolyline(coordinates: &coordinates, count: coordinates.count)
        map.addOverlay(polyline)
        if #available(iOS 17.0, macOS 14.0, *) {
            let configuration = MKStandardMapConfiguration(elevationStyle: allowsRealisticElevation ? .realistic : .flat)
            map.preferredConfiguration = configuration
        }
        map.setVisibleMapRect(polyline.boundingMapRect, animated: allowsCameraMotion)
    }

    public final class Coordinator: NSObject, MKMapViewDelegate {
        private let palette: ThemePalette

        init(palette: ThemePalette) {
            self.palette = palette
        }

        public func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            guard let polyline = overlay as? MKPolyline else {
                return MKOverlayRenderer(overlay: overlay)
            }
            let renderer = MKPolylineRenderer(polyline: polyline)
            renderer.strokeColor = NSColor(
                red: palette.routeInk.red,
                green: palette.routeInk.green,
                blue: palette.routeInk.blue,
                alpha: 1
            )
            renderer.lineWidth = 3
            return renderer
        }
    }
}
#endif

public struct WorldLogbookMapView: View {
    public let routes: [RouteOverlayModel]
    public let palette: ThemePalette
    public let useDeterministicRenderer: Bool
    public let emptyStateText: String

    public init(
        routes: [RouteOverlayModel],
        palette: ThemePalette,
        useDeterministicRenderer: Bool = true,
        emptyStateText: String
    ) {
        self.routes = routes
        self.palette = palette
        self.useDeterministicRenderer = useDeterministicRenderer
        self.emptyStateText = emptyStateText
    }

    public var body: some View {
        if routes.isEmpty {
            Text(emptyStateText)
                .font(.footnote)
                .foregroundColor(palette.secondaryText.color)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(palette.mapWater.color)
        } else {
            ZStack {
                DeterministicMapView(route: routes[0], palette: palette)
                ForEach(Array(routes.enumerated()), id: \.offset) { _, route in
                    DeterministicMapView(route: route, palette: palette)
                        .opacity(0.9)
                }
            }
        }
    }

    public var combinedPoints: [MapPoint] {
        routes.flatMap(\.points)
    }
}
