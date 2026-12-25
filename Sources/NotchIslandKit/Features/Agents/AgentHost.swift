import AppKit
import Darwin

/// The app an agent runs in: a terminal, an editor, Claude's own.
struct AgentHost: Equatable {
    var pid: pid_t
    var name: String

    /// Up from Claude Code's process to the first app with windows; else (inside tmux, say) the app macOS says it was started from.
    init?(process: pid_t, bundle: String) {
        var pid = process
        for _ in 0..<16 where pid > 1 {
            if let app = NSRunningApplication(processIdentifier: pid), app.activationPolicy == .regular { self.init(app); return }
            guard let parent = Self.parent(of: pid) else { break }
            pid = parent
        }
        guard !bundle.isEmpty, let app = NSRunningApplication.runningApplications(withBundleIdentifier: bundle).first(where: { $0.activationPolicy == .regular })
        else { return nil }
        self.init(app)
    }

    init(pid: pid_t, name: String) { (self.pid, self.name) = (pid, name) }

    private init(_ app: NSRunningApplication) { self.init(pid: app.processIdentifier, name: app.localizedName ?? "") }

    var isInFront: Bool { NSWorkspace.shared.frontmostApplication?.processIdentifier == pid }

    func open() {
        guard let app = NSRunningApplication(processIdentifier: pid) else { return }
        if app.isHidden { app.unhide() }
        // The island is never the app in front, and macOS ignores `activate()` from one that is not: opened, as the Dock does it.
        guard let url = app.bundleURL else { app.activate(); return }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.addsToRecentItems = false
        NSWorkspace.shared.openApplication(at: url, configuration: configuration)
    }

    /// Started by a program inside an app (T3 Code, an editor's extension), which shows its questions: not by a script.
    nonisolated static func isRunByApp(_ pid: pid_t) -> Bool {
        guard let parent = parent(of: pid), parent > 1 else { return false }
        var buffer = [CChar](repeating: 0, count: 4096)
        guard proc_pidpath(parent, &buffer, UInt32(buffer.count)) > 0 else { return false }
        return buffer.withUnsafeBufferPointer { String(cString: $0.baseAddress!) }.contains(".app/Contents/")
    }

    nonisolated static func parent(of pid: pid_t) -> pid_t? {
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size else { return nil }
        return pid_t(bitPattern: info.pbi_ppid)
    }
}
