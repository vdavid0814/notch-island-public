import AppKit
import CoreGraphics
import Foundation
import ImageIO
import PDFKit
import Testing
import UniformTypeIdentifiers
@testable import NotchIslandKit

@Suite struct ReportPrivacyTests {
    let privacy = DiagnosticsPrivacy(home: "/Users/anna", account: "anna", fullName: "Anna Smith",
                                     computers: ["Anna’s MacBook Air", "Annas-MacBook-Air"], devices: ["Anna’s AirPods Pro"])

    @Test func pathsAndNamesGo() {
        #expect(privacy.redacted("open /Users/anna/Library/x.log") == "open ~/Library/x.log")
        #expect(privacy.redacted(#"{"path":"\/Users\/anna\/Library"}"#) == #"{"path":"~\/Library"}"#)
        #expect(privacy.redacted("/Users/annabel/x /Users/Shared/y") == "/Users/<user>/x /Users/Shared/y")
        #expect(privacy.redacted("on Anna’s MacBook Air (Annas-MacBook-Air.local)") == "on <this Mac> (<this Mac>.local)"
                || privacy.redacted("on Anna’s MacBook Air") == "on <this Mac>")
        #expect(privacy.redacted("connected Anna’s AirPods Pro") == "connected <device>")
        #expect(privacy.redacted("Anna Smith, Smith, anna") == "<user>, <user>, <user>")
    }

    @Test func identifiersAndOtherWordsStay() {
        #expect(privacy.redacted("com.anna.app Annapolis anna_key") == "com.anna.app Annapolis anna_key")
        let nobody = DiagnosticsPrivacy(home: "/Users/admin", account: "admin", fullName: "Mac User", computers: ["MacBook Pro"])
        #expect(nobody.redacted("admin on a MacBook Pro, Mac User") == "admin on a MacBook Pro, <user>")
    }

    @Test func aReportIsRedactedInItsSectionsAndFiles() {
        var report = DiagnosticsReport()
        report.sections = [.init("App", [.init(key: "Path", value: "/Users/anna/NotchIsland.app"), .init(key: "anna", value: "Smith")])]
        report.attachments = [.init(name: "log.txt", text: "Anna in /Users/anna"), .init(name: "crash.ips", text: #"{"anna":"/Users/anna/x"}"#)]
        let sent = privacy.redacted(report)
        #expect(sent.sections[0].entries == [.init(key: "Path", value: "~/NotchIsland.app"), .init(key: "anna", value: "<user>")])
        #expect(sent.attachments.map(\.text) == ["<user> in ~", #"{"anna":"~/x"}"#])
    }

    @Test func profilesTellTheKindOfDeviceOnly() throws {
        let json = #"{"SPBluetoothDataType":[{"controller_properties":{"controller_address":"AA:BB","controller_chipset":"BCM"},"device_connected":[{"Anna’s AirPods":{"device_address":"CC:DD","device_serialNumber":"XYZ","device_minorType":"Headphones"}}]}]}"#
        let text = try #require(DiagnosticsProbes.unnamed(Data(json.utf8)))
        #expect(text == "controller_chipset BCM\nconnected: device_minorType Headphones")
        #expect(DiagnosticsProbes.unnamed(Data("no".utf8)) == nil)
    }

    @Test func headphonesAreNamedByTheirModel() {
        #expect(!AirPodsInfo.kind(of: "Anna’s AirPods Pro").contains("Anna"))
        #expect(DiagnosticsEnvironment.kind(of: "BlackHole 2ch", transport: "virtual") == "BlackHole 2ch")
        #expect(DiagnosticsEnvironment.kind(of: "Anna’s TV", transport: "AirPlay") == "AirPlay device")
    }
}

@MainActor @Suite struct UpdateSafetyTests {
    @Test func theMacOSAReleaseNeeds() {
        let on = OperatingSystemVersion(majorVersion: 27, minorVersion: 3, patchVersion: 0)
        #expect(AppUpdater.runs(on: "27.0", system: on) && AppUpdater.runs(on: "27.3", system: on) && AppUpdater.runs(on: "9", system: on))
        #expect(!AppUpdater.runs(on: "27.3.1", system: on) && !AppUpdater.runs(on: "28", system: on))
        func release(_ notes: String) -> AppUpdater.Release {
            .init(version: "1", diskImage: URL(string: "https://example.invalid/a.dmg")!, notes: notes)
        }
        #expect(release("New.\nminimum-macos: 28.1\n").minimumSystem == "28.1")
        #expect(release("Needs a Mac.").minimumSystem == nil)
    }

    @Test func theCopyIsTheReleasesVersion() {
        #expect(AppUpdater.isSame("1.0", "v1.0.0") && AppUpdater.isSame("0.9.5", "0.9.5"))
        #expect(!AppUpdater.isSame("0.9.5", "0.9.6"))
    }

    /// Nothing is downloaded for a macOS it does not run on.
    @Test func aReleaseForALaterMacOSIsRefusedBeforeItsDownload() async {
        let updater = AppUpdater()
        await updater.install(.init(version: "99", diskImage: URL(string: "https://example.invalid/a.dmg")!, notes: "minimum-macos: 99.0"))
        guard case .failed(let reason) = updater.state else { return #expect(Bool(false), "\(updater.state)") }
        #expect(reason.contains("macOS 99.0"))
    }
}

@Suite struct ShelfToolSafetyTests {
    func inFolder(_ body: (URL) throws -> Void) throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("ShelfToolSafetyTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try body(folder)
    }

    func names(_ folder: URL) throws -> [String] { try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted() }

    @Test func compressingWithAFileThatIsGoneMakesNoArchive() throws {
        try inFolder { folder in
            let file = folder.appendingPathComponent("a.txt")
            try "a".write(to: file, atomically: true, encoding: .utf8)
            #expect(ShelfTools.run(.compress, on: [file, folder.appendingPathComponent("gone.txt")], destination: nil).isEmpty)
            #expect(try names(folder) == ["a.txt"])
        }
    }

    @Test func twoFilesOfOneNameAreBothInTheArchive() throws {
        try inFolder { folder in
            let files = try ["one", "two"].map { name in
                let inner = folder.appendingPathComponent(name)
                try FileManager.default.createDirectory(at: inner, withIntermediateDirectories: true)
                let file = inner.appendingPathComponent("same.txt")
                try name.write(to: file, atomically: true, encoding: .utf8)
                return file
            }
            let archive = try #require(ShelfTools.run(.compress, on: files, destination: nil).first)
            let list = Process(), pipe = Pipe()
            list.executableURL = URL(fileURLWithPath: "/usr/bin/zipinfo")
            list.arguments = ["-1", archive.path]
            list.standardOutput = pipe
            try list.run()
            let text = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            #expect(text.contains("same.txt") && text.contains("same 2.txt"))
        }
    }

    @Test func mergingWithALockedPDFMakesNone() throws {
        try inFolder { folder in
            func pdf(_ name: String, password: String? = nil) throws -> URL {
                let document = PDFDocument()
                document.insert(PDFPage(), at: 0)
                let url = folder.appendingPathComponent(name)
                try #require(document.write(to: url, withOptions: password.map { [.userPasswordOption: $0, .ownerPasswordOption: $0] } ?? [:]))
                return url
            }
            let open = try pdf("open.pdf"), locked = try pdf("locked.pdf", password: "secret")
            #expect(ShelfTools.run(.mergePDFs, on: [open, locked], destination: nil).isEmpty)
            #expect(try names(folder) == ["locked.pdf", "open.pdf"])
        }
    }

    /// Four corners of four colours, so that each of the eight ways differs.
    private func corners() throws -> CGImage {
        let context = try #require(CGContext(data: nil, width: 40, height: 20, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                             bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        for (rect, color) in [(CGRect(x: 0, y: 0, width: 20, height: 10), CGColor(red: 1, green: 0, blue: 0, alpha: 1)),
                              (CGRect(x: 20, y: 0, width: 20, height: 10), CGColor(red: 0, green: 1, blue: 0, alpha: 1)),
                              (CGRect(x: 0, y: 10, width: 20, height: 10), CGColor(red: 0, green: 0, blue: 1, alpha: 1)),
                              (CGRect(x: 20, y: 10, width: 20, height: 10), CGColor(red: 1, green: 1, blue: 1, alpha: 1))] {
            context.setFillColor(color)
            context.fill(rect)
        }
        return try #require(context.makeImage())
    }

    private func picture(_ url: URL) throws -> CGImage {
        let source = try #require(CGImageSourceCreateWithURL(url as CFURL, nil))
        return try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
    }

    /// The colour in the middle of each quarter, each channel as on or off.
    private func quarters(_ image: CGImage) throws -> [[Bool]] {
        var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let context = try #require(CGContext(data: &bytes, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
                                             space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return [(1, 1), (3, 1), (1, 3), (3, 3)].map { x, y in
            let at = (image.height * y / 4 * image.width + image.width * x / 4) * 4
            return (0..<3).map { bytes[at + $0] > 127 }
        }
    }

    @Test(arguments: 1...8) func aTurnedPhotoComesOutUpright(_ orientation: Int) throws {
        try inFolder { folder in
            let photo = folder.appendingPathComponent("photo.jpg")
            let destination = try #require(CGImageDestinationCreateWithURL(photo as CFURL, UTType.jpeg.identifier as CFString, 1, nil))
            CGImageDestinationAddImage(destination, try corners(), [kCGImagePropertyOrientation: orientation,
                                                                   kCGImageDestinationLossyCompressionQuality: 1] as CFDictionary)
            try #require(CGImageDestinationFinalize(destination))
            let source = try #require(CGImageSourceCreateWithURL(photo as CFURL, nil))
            let wanted = try #require(CGImageSourceCreateThumbnailAtIndex(
                source, 0,
                [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                 kCGImageSourceThumbnailMaxPixelSize: 40] as CFDictionary))
            let made = try #require(ShelfTools.run(.convert(.png), on: [photo], destination: nil).first)
            let image = try picture(made)
            #expect((image.width, image.height) == (wanted.width, wanted.height))
            #expect(try quarters(image) == quarters(wanted))
        }
    }

    @Test func whatWasClearIsWhiteInAJPEG() throws {
        try inFolder { folder in
            let context = try #require(CGContext(data: nil, width: 20, height: 20, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                                 bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            let clear = folder.appendingPathComponent("clear.png")
            let destination = try #require(CGImageDestinationCreateWithURL(clear as CFURL, UTType.png.identifier as CFString, 1, nil))
            let empty = try #require(context.makeImage())
            CGImageDestinationAddImage(destination, empty, nil)
            try #require(CGImageDestinationFinalize(destination))
            let made = try #require(ShelfTools.run(.convert(.jpeg), on: [clear], destination: nil).first)
            let image = try picture(made)
            #expect(try quarters(image).allSatisfy { $0 == [true, true, true] })
        }
    }
}

@Suite struct SpotlightNumbersTests {
    let us = Locale(identifier: "en_US"), hu = Locale(identifier: "hu_HU")

    @Test func aCommaGroupsOnlyWhereItCan() {
        #expect(AssistantCalculator.number("1,500", locale: us) == 1500)
        #expect(AssistantCalculator.number("1,500", locale: hu) == 1.5)
        for locale in [us, hu] {
            #expect(AssistantCalculator.number("1,5", locale: locale) == 1.5)
            #expect(AssistantCalculator.number("0,500", locale: locale) == 0.5)
            #expect(AssistantCalculator.number("1,000,000", locale: locale) == 1_000_000)
            #expect(AssistantCalculator.number("1,234.5", locale: locale) == 1234.5)
            #expect(AssistantCalculator.number("1.2.3", locale: locale) == nil)
        }
    }

    @Test func sumsUnitsAndMoneyReadThemAlike() {
        #expect(AssistantCalculator.evaluate("1,500 * 2", locale: us)?.result == AssistantCalculator.evaluate("1500 * 2", locale: us)?.result)
        #expect(AssistantCalculator.convert("1,500 m in km", locale: us)?.result == AssistantCalculator.convert("1500 m in km", locale: us)?.result)
        #expect(AssistantCalculator.convert("1,500 m in km", locale: us) != nil)
        let rates = ["USD": 1.1, "HUF": 400]
        let money = AssistantCalculator.convertCurrency("1,500 usd in huf", rates: rates, locale: us)
        #expect(money != nil && money?.result == AssistantCalculator.convertCurrency("1500 usd in huf", rates: rates, locale: us)?.result)
    }

    @Test func thePhotosTimeKeepsItsAfternoon() throws {
        func hour(_ label: String) -> Int? { SiriPictures.date(in: label).map { Calendar.current.component(.hour, from: $0) } }
        #expect(hour("Jul 8, 2026 at 8:20 PM") == 20)
        #expect(hour("Jul 8, 2026 at 12:05 AM") == 0)
        #expect(hour("Jul 8, 2026 at 12:05 PM") == 12)
        #expect(hour("2026. Jul 8. at 20:20") == 20)
        let dayFirst = try #require(SiriPictures.date(in: "8 Jul 2026 at 20:20"))
        #expect(Calendar.current.dateComponents([.year, .month, .day, .hour], from: dayFirst) == DateComponents(year: 2026, month: 7, day: 8, hour: 20))
    }

    @Test func anExtensionIsNotDialled() {
        #expect(ContactAction.dialled("+1 (555) 123-4567 ext. 89") == "+15551234567")
        #expect(ContactAction.dialled("555 1234 x89") == "5551234")
        #expect(ContactAction.dialled("06 30 123 4567") == "06301234567")
        #expect(ContactAction.dialled("555-1234;89") == "5551234")
    }
}

@MainActor @Suite struct ClipboardSafetyTests {
    @Test func aCopyFromAnExcludedAppIsDroppedAlsoAfterItWasLeft() {
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        let history = ClipboardHistory(pasteboard: board, storeURL: nil)
        history.ignoredApps = ["com.example.passwords"]
        history.frontApp = { ("com.example.editor", "Editor") }
        board.clearContents()
        board.setString("secret", forType: .string)
        history.appLeft("com.example.passwords", at: 100)
        history.check(lastLook: 99)
        #expect(history.items.isEmpty)
        board.clearContents()
        board.setString("words", forType: .string)
        history.check(lastLook: 101)
        #expect(history.items.map(\.text) == ["words"])
    }

    @Test func oneUnreadableItemDoesNotTakeTheRest() throws {
        let good = #"{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","text":"old","copied":700000000}"#
        #expect(ClipboardHistory.saved(in: Data("[\(good),{\"text\":5}]".utf8))?.map(\.text) == ["old"])
        #expect(ClipboardHistory.saved(in: Data("[{".utf8)) == nil)
    }

    @Test func aListThatCannotBeReadIsKeptAsideUntilCleared() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("ClipboardSafetyTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let list = folder.appendingPathComponent("Clipboard.json"), aside = folder.appendingPathComponent("Clipboard.unreadable.json")
        try Data("[{".utf8).write(to: list)
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        _ = ClipboardHistory(pasteboard: board, storeURL: list)
        #expect(try Data(contentsOf: aside) == Data("[{".utf8))
        #expect(!FileManager.default.fileExists(atPath: list.path))
    }

    @Test func aPictureWhoseFileIsGoneLeavesThePasteboard() async {
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        board.clearContents()
        board.setString("mine", forType: .string)
        let history = ClipboardHistory(pasteboard: board, storeURL: nil)
        await history.place(ClipboardItem(text: "Image", copied: .now, kind: .image, image: "missing-\(UUID().uuidString).png"))?.value
        #expect(board.string(forType: .string) == "mine")
    }
}

@Suite struct DamagedCrashReportTests {
    @Test func numbersPastTheEndAreNoCrash() throws {
        let ips = "{}\n" + #"{"threads":[{"frames":[{"imageIndex":0,"imageOffset":18446744073709551615}]}],"usedImages":[{"uuid":"A","base":18446744073709551600,"size":1,"name":"x"}]}"#
        #expect(NativeCrash.ips(ips)?.threads.count == 1)
    }
}
