import AppKit
import SwiftUI
import Testing
@testable import NotchIslandKit

/// The website's pictures of the widgets (`website/media/widgets`): each kind as the gallery shows it, with the
/// gallery's made-up content, at four times its size on the island's black. Only with `NI_SITE=<folder>` set:
/// `NI_SITE="$PWD/website/media/widgets" NI_APPEARANCE=dark NI_GLASS_TINT=0 Scripts/test.sh --filter SitePictures`
@MainActor @Suite(.enabled(if: ProcessInfo.processInfo.environment["NI_SITE"] != nil, "writes the website's pictures: NI_SITE=<folder>"))
struct SitePictures {
    /// The kinds the page resizes, at every size they have.
    static let resized: Set<IslandWidgetKind> = [.systemStats, .battery, .fanControl, .monthCalendar, .batteryUsage, .timer]

    @Test func widgets() throws {
        let folder = URL(fileURLWithPath: try #require(ProcessInfo.processInfo.environment["NI_SITE"]))
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let model = AppModel()
        for kind in IslandWidgetKind.allCases where kind.isOffered {
            let sizes = Self.resized.contains(kind) ? kind.sizePresets : kind.sizePresets.filter { ($0.width, $0.height) == (4, 2) || ($0.width, $0.height) == (6, 3) }
            for size in sizes {
                let image = try #require(Self.render(kind, size, model: model))
                try WidgetSnapshotTests.png(image).write(to: folder.appendingPathComponent("\(kind.rawValue)-\(size.width)x\(size.height).png"))
            }
        }
    }

    /// Thursday 24 December 2026, 9:41 in Budapest.
    static let date = Date(timeIntervalSince1970: 1_798_101_660)

    static func render(_ kind: IslandWidgetKind, _ size: GridSize, model: AppModel) -> CGImage? {
        let layout = IslandLayout(notch: CGSize(width: 185, height: 32), scale: .standard)
        let geometry = WidgetBoardGeometry(size: WidgetsSettingsPage.boardSize(layout), grid: .standard)
        // Away from the board's corners, so every widget has the same ones.
        let rect = GridRect(column: 1, row: 0, width: size.width, height: size.height)
        let points = geometry.frame(for: rect).size
        var options = kind.defaultOptions
        if kind == .systemStats { options.insert(.gpuLoad) }
        let view = IslandWidgetView(widget: IslandWidget(kind: kind, frame: rect, options: options), size: points)
            .frame(width: points.width, height: points.height)
            .background(.black)
            .environment(model)
            .environment(\.isWidgetPreview, true)
            .environment(\.isWidgetSample, true)
            .environment(\.widgetBoard, WidgetBoardShape(grid: .standard, cornerRadius: ConcentricGeometry.boardCornerRadius(layout)))
            .environment(\.widgetDate, date)
            // Celsius, a 24-hour clock and the day before the month.
            .environment(\.locale, Locale(identifier: "en_GB@hours=h23"))
            .environment(\.timeZone, TimeZone(identifier: "Europe/Budapest")!)
            .environment(\.colorScheme, .dark)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 4
        return renderer.cgImage
    }
}
