import AVFoundation
import Foundation
import Testing
@testable import NotchIslandKit

/// The Camera widget: a control as Screen Recording is, at most 4 × 3, with its auto-start setting,
/// and its two stages in the island, each larger than the last.
struct CameraWidgetTests {
    @Test func isAControlUpToFourByThree() {
        let kind = IslandWidgetKind.camera
        #expect(kind.control == .camera)
        #expect(kind.maximumSize == GridSize(width: 4, height: 3))
        #expect(kind.spec.settings == [.autoStart])
        #expect(kind.sizePresets.contains(GridSize(width: 4, height: 3)))
        #expect(!kind.sizePresets.contains { $0.width > 4 || $0.height > 3 })
        // After the six bases in the gallery, as every new kind.
        #expect(IslandWidgetKind.allCases.suffix(3) == [.camera, .upNext, .lyrics])
    }

    @Test func saysOnOrOff() {
        #expect(WidgetControl.camera.status(on: true) == "On")
        #expect(WidgetControl.camera.status(on: false) == "Off")
        #expect(!WidgetControl.camera.isAction)
    }

    @Test func autoStartIsKeptWithTheWidget() throws {
        var config = WidgetConfig()
        config.autoStart = true
        let decoded = try JSONDecoder().decode(WidgetConfig.self, from: JSONEncoder().encode(config))
        #expect(decoded.autoStart == true)
        // Boards saved before it decode without it: off.
        let old = try JSONDecoder().decode(WidgetConfig.self, from: Data(#"{"label":"x"}"#.utf8))
        #expect(old.autoStart == nil)
    }

    /// A camera macOS refuses: System Settings opens for a click, not as the widget turns it on by
    /// itself each time the notch opens.
    @Test @MainActor func onlyAClickOpensPrivacySettings() {
        var opened = 0
        let camera = CameraCenter(authorization: { .denied }, openPrivacy: { opened += 1 })
        camera.autoStart()
        #expect(camera.isDenied && !camera.isOn && opened == 0)
        camera.turnOn(byClick: false)
        #expect(opened == 0)
        camera.toggle()
        #expect(camera.isDenied && !camera.isOn && opened == 1)
    }

    /// Started again after an error, not for ever.
    @Test func aCameraFailingOverAndOverIsLeftOff() {
        var restarts = CameraRestarts()
        let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
        let first = (0..<5).map { restarts.admit(at: start.addingTimeInterval(Double($0))) }
        #expect(first == [true, true, true, false, false])
        // An error now and then is not one after another.
        let later = restarts.admit(at: start.addingTimeInterval(11))
        #expect(later)
    }

    @Test func stagesAreNeverInThePickerOrABoard() {
        for page in [ExpandedPage.camera, .cameraFull] {
            #expect(page.isCamera)
            #expect(!page.isBoard)
            #expect(!ExpandedPage.allCases.contains(page))
        }
        #expect(!ExpandedPage.home.isCamera)
    }

    @Test func eachStageIsLargerThanTheLast() {
        let screen = CGSize(width: 1512, height: 982)
        let layout = IslandLayout(notch: CGSize(width: 185, height: 32), scale: .standard, screen: screen)
        let panel = layout.size(for: .expanded(.home))
        let large = layout.size(for: .expanded(.camera))
        let full = layout.size(for: .expanded(.cameraFull))
        #expect(large.width > panel.width && large.height >= panel.height)
        #expect(full.width > large.width && full.height > large.height)
        // Almost the whole screen: inside it by the stage's margin, so the window fits the screen.
        #expect(full.width + 2 * IslandLayout.stageMargin == screen.width)
        #expect(full.height + IslandLayout.stageMargin == screen.height)
        #expect(large.width <= screen.width - 2 * IslandLayout.settingsSideMargin)
    }
}
