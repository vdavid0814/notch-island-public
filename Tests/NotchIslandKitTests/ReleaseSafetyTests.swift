import Foundation
import Testing
@testable import NotchIslandKit

/// Links any web page can open: the ones for testing are the developer's alone.
struct DeveloperLinkTests {
    @Test(arguments: ["demo/media", "demo/crash", "demo/studionewpage", "demo/replacespotlight", "demo/swipe?back=1", "tour/appearance", "tour/end",
                      "diagnostics/send", "diagnostics/periodic", "diagnostics/baseline"])
    func theOnesForTestingAreTheDevelopers(_ link: String) throws {
        #expect(try #require(AppCommand.parse(URL(string: "notchisland://\(link)")!)).isDeveloperOnly)
    }

    @Test(arguments: ["open", "close", "pin", "settings", "settings/widgets", "settings/storage", "settings/whatsnew", "customize", "assistant",
                      "anchor/front", "anchor/release", "record", "media/toggle", "timer?minutes=5", "timer/cancel", "stopwatch",
                      "fans/remove-helper", "whatsnew", "whatsnew/details", "appinfo", "display?on=auto", "widget/timer"])
    func theRestAreEveryones(_ link: String) throws {
        #expect(try !#require(AppCommand.parse(URL(string: "notchisland://\(link)")!)).isDeveloperOnly)
    }
}

/// What root runs to install the fan helper, run here as the user: in a folder in place of `/Library`, nothing made root's
/// and no job started.
struct FanInstallScriptTests {
    private func run(_ path: String, _ arguments: [String]) throws -> Int32 {
        let process = Process()
        process.executableURL = URL(filePath: path)
        process.arguments = arguments
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        return process.terminationStatus
    }

    private func harmless(_ script: String, library: URL) -> String {
        script.replacing("/usr/sbin/chown", with: "/usr/bin/true").replacing("/bin/launchctl", with: "/usr/bin/true")
            .replacing("/Library/", with: library.path + "/")
    }

    @Test func theScriptPutsTheCopyAndTheJobInPlace() throws {
        let root = FileManager.default.temporaryDirectory.appending(path: "ni-fan-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }
        let library = root.appending(path: "Library", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: library.appending(path: "LaunchDaemons"), withIntermediateDirectories: true)
        let executable = root.appending(path: "It's a \"new\" \\ $HOME `app`")
        try Data("the app".utf8).write(to: executable)

        let script = harmless(FanInstaller.installScript(executable: executable.path), library: library)
        try #require(!script.contains("/Library/") || script.contains(library.path))
        // Through AppleScript as the app does it, but for the password.
        let source = FanInstaller.appleScript(script, prompt: "")
        let asUser = String(source[..<(try #require(source.range(of: " with prompt ", options: .backwards))).lowerBound])
        try #require(!asUser.contains("administrator privileges"))
        #expect(try run("/usr/bin/osascript", ["-e", asUser]) == 0)

        let tool = library.appending(path: "PrivilegedHelperTools/\(FanHelper.label)"), job = library.appending(path: "LaunchDaemons/\(FanHelper.plistName)")
        #expect(try Data(contentsOf: tool) == Data("the app".utf8))
        #expect(try Data(contentsOf: job) == FanInstaller.jobData())
        #expect(try FileManager.default.attributesOfItem(atPath: tool.path)[.posixPermissions] as? Int == 0o755)
        #expect(try FileManager.default.attributesOfItem(atPath: job.path)[.posixPermissions] as? Int == 0o644)

        // An app that is not there: failed, and the copy from before stays.
        let broken = harmless(FanInstaller.installScript(executable: root.path + "/gone"), library: library)
        #expect(try run("/bin/sh", ["-c", broken]) != 0)
        #expect(try Data(contentsOf: tool) == Data("the app".utf8))
    }

    @Test func rootIsGivenTheScriptItselfAndNoFileOfTheUsers() {
        let source = FanInstaller.appleScript(FanInstaller.installScript(executable: "/Applications/NotchIsland.app/Contents/MacOS/NotchIsland"), prompt: "Why")
        #expect(!source.contains(FileManager.default.temporaryDirectory.path) && !source.contains("install.sh"))
        #expect(source.hasSuffix(" with prompt \"Why\" with administrator privileges"))
    }
}

/// The agents' files looked at as the app starts.
struct AgentHooksAtStartTests {
    private func file(_ text: String?) throws -> (ClaudeSettingsFile, URL) {
        let root = FileManager.default.temporaryDirectory.appending(path: "ni-hooks-\(UUID().uuidString)", directoryHint: .isDirectory)
        let folder = root.appending(path: "dot", directoryHint: .isDirectory), helper = root.appending(path: ClaudeHooks.helperName)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("#!/bin/sh\n".utf8).write(to: helper)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: helper.path)
        let file = ClaudeSettingsFile(folder: folder)
        if let text { try Data(text.utf8).write(to: file.url) }
        return (file, helper)
    }

    @Test func leftInWithTheSwitchOffTheyAreFoundAndComeOut() throws {
        let before = "{\n  \"model\": \"opus\"\n}\n"
        let (file, helper) = try file(before)
        try file.install(helper: helper)
        #expect(try file.finding(isOn: true, helper: helper) == .asItShouldBe)
        #expect(try file.finding(isOn: true, helper: URL(filePath: "/Applications/Else.app/\(ClaudeHooks.helperName)")) == .moved)
        #expect(try file.finding(isOn: false, helper: helper) == .leftBehind)
        try file.remove()
        #expect(try String(contentsOf: file.url, encoding: .utf8) == before)
        #expect(try file.finding(isOn: false, helper: helper) == .asItShouldBe)
        #expect(try file.finding(isOn: true, helper: helper) == .takenOut)
    }

    @Test(arguments: [nil, "{}\n", "{ \"hooks\": { \"Stop\": [ { \"hooks\": [ { \"type\": \"command\", \"command\": \"say done\" } ] } ] } }"])
    func withNoneOfOursNothingIsTouched(_ text: String?) throws {
        let (file, helper) = try file(text)
        #expect(try file.finding(isOn: false, helper: helper) == .asItShouldBe)
        #expect((try? String(contentsOf: file.url, encoding: .utf8)) == text)
        #expect(!FileManager.default.fileExists(atPath: file.backup.path))
    }

    @Test func aFileThatCannotBeReadIsLeftAlone() throws {
        let (file, helper) = try file("{ not JSON")
        #expect(throws: ClaudeSettingsFile.Failure.unreadable) { try file.finding(isOn: false, helper: helper) }
    }
}

extension FanWriterTests {
    @Test(arguments: [Double.nan, .infinity, -.infinity]) func aSpeedThatIsNoNumberIsRefused(_ rpm: Double) {
        let fans = FakeFanKeys(.m5, fans: 1), writer = fans.writer(fans: 1)
        #expect(writer.set([rpm]) != nil)
        #expect(!writer.isHolding)
    }
}
