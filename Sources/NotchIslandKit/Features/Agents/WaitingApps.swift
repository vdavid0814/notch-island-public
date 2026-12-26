import AppKit
import ApplicationServices

/// Other apps' questions that nobody sees: an alert or a permission macOS asks for behind other windows, a notification that
/// asks for an approval (Live Activities ▸ Permission Requests ▸ Other Apps).
///
/// Read through Accessibility, which the app has already, and only on an event: a window or a sheet opened, an app left for
/// another, a notification come down. A window is looked into only when it is a dialog by its kind; what stands in others is
/// never read. Nothing is pressed in them: `open` brings the window forward (or presses the notification itself, which is what
/// a click on it does). Nothing read is kept or logged.
///
/// Energy: observers cost nothing until an app opens a window; there is no timer at rest. Off, there is nothing.
final class WaitingApps {
    /// Seconds a question must have stood unanswered behind other windows: one answered at once is never told of.
    static let patience: TimeInterval = 3
    /// One in plain sight, as macOS's own always are: only when nobody has answered it for so long.
    static let patienceInSight: TimeInterval = 20
    /// More notifications than this at once is Notification Center opened, not news.
    static let mostBanners = 3

    /// A question found; one gone (answered, closed, or its app come to the front).
    var asks: (WaitingQuestion) -> Void = { _ in }
    var gone: ([UUID]) -> Void = { _ in }

    private let worker = WaitingWorker()
    private var observers: [pid_t: AXObserverRef] = [:]
    private var attaching: Set<pid_t> = []
    private var checks: [pid_t: Task<Void, Never>] = [:]
    private var opened: [pid_t: [AXWindowRef]] = [:]
    /// In sight and unanswered: since when, by app; looked at again as another app comes to the front.
    private var inSight: [pid_t: [(element: AXWindowRef, since: Date)]] = [:]
    private var known: [UUID: (pid: pid_t, element: AXWindowRef)] = [:]
    private var bannerCheck: Task<Void, Never>?
    private var seenBanners: [String] = []
    private var tokens: [any NSObjectProtocol] = []
    private var isRunning = false

    private static let center = "com.apple.notificationcenterui"
    /// Whose windows macOS itself asks in.
    private static let system: Set = ["com.apple.UserNotificationCenter", "com.apple.SecurityAgent", "com.apple.CoreServicesUIAgent",
                                      "com.apple.accessibility.universalAccessAuthWarn", "com.apple.systemevents", "com.apple.AuthenticationServicesAgent"]

    func start() {
        guard !isRunning else { return }
        isRunning = true
        let workspace = NSWorkspace.shared.notificationCenter
        func on(_ name: Notification.Name, _ act: @escaping @MainActor (WaitingApps, NSRunningApplication) -> Void) {
            tokens.append(workspace.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
                MainActor.assumeIsolated { if let self, let app { act(self, app) } }
            })
        }
        // It may have asked before it was listened to.
        on(NSWorkspace.didLaunchApplicationNotification) { watch, app in
            watch.attach(app)
            if Self.isWatched(app) { watch.check(app.processIdentifier) }
        }
        on(NSWorkspace.didTerminateApplicationNotification) { $0.quit($1.processIdentifier) }
        on(NSWorkspace.didActivateApplicationNotification) { watch, app in
            watch.attach(app)
            // Its user is there now.
            watch.forget(where: { $0.pid == app.processIdentifier })
            // It may cover what was in sight.
            for pid in Array(watch.inSight.keys) where pid != app.processIdentifier { watch.check(pid) }
        }
        on(NSWorkspace.didDeactivateApplicationNotification) { watch, app in if Self.isWatched(app) { watch.check(app.processIdentifier) } }
        NSWorkspace.shared.runningApplications.forEach(attach)
    }

    func stop() {
        guard isRunning else { return }
        isRunning = false
        tokens.forEach(NSWorkspace.shared.notificationCenter.removeObserver)
        tokens = []
        checks.values.forEach { $0.cancel() }
        bannerCheck?.cancel()
        observers.values.forEach(Self.detach)
        (observers, attaching, checks, opened, inSight, seenBanners, bannerCheck) = ([:], [], [:], [:], [:], [], nil)
        contexts = [:]
        forget(where: { _ in true })
    }

    /// The app's window comes forward, or the notification does what a click on it does.
    func open(_ question: WaitingQuestion) {
        let element = known[question.id]?.element
        Task { [worker] in
            switch question.origin {
            case .window: if let element { await worker.raise(element, pid: question.pid) }
            case .notification(let id):
                guard let center = NSRunningApplication.runningApplications(withBundleIdentifier: Self.center).first else { return }
                await worker.press(banner: id, in: center.processIdentifier)
            }
        }
    }

    // MARK: Watching

    private static func isWatched(_ app: NSRunningApplication) -> Bool {
        let bundle = app.bundleIdentifier ?? ""
        guard app.processIdentifier != getpid(), bundle != Bundle.main.bundleIdentifier else { return false }
        return switch app.activationPolicy {
        case .regular: true
        case .accessory: !bundle.hasPrefix("com.apple.") || system.contains(bundle)
        default: system.contains(bundle)
        }
    }

    private func attach(_ app: NSRunningApplication) {
        let pid = app.processIdentifier, isCenter = app.bundleIdentifier == Self.center
        guard isRunning, pid > 0, observers[pid] == nil, isCenter || Self.isWatched(app), attaching.insert(pid).inserted else { return }
        let context = Context(self, isCenter: isCenter)
        Task { [worker] in
            let observer = await worker.observe(pid, isCenter ? [kAXWindowCreatedNotification, kAXLayoutChangedNotification] : [kAXWindowCreatedNotification, kAXSheetCreatedNotification],
                                                context: context)
            attaching.remove(pid)
            guard let observer else { return }
            guard isRunning else { return Self.detach(observer) }
            contexts[pid] = context
            observers[pid] = observer
            CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer.observer), .commonModes)
        }
    }

    private var contexts: [pid_t: Context] = [:]

    private static func detach(_ observer: AXObserverRef) {
        CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer.observer), .commonModes)
    }

    private func quit(_ pid: pid_t) {
        observers.removeValue(forKey: pid).map(Self.detach)
        contexts[pid] = nil
        opened[pid] = nil
        inSight[pid] = nil
        checks.removeValue(forKey: pid)?.cancel()
        forget(where: { $0.pid == pid })
    }

    /// What an observer calls with; it outlives neither the watch nor its app.
    fileprivate final class Context: Sendable {
        nonisolated(unsafe) weak var watch: WaitingApps?
        let isCenter: Bool
        init(_ watch: WaitingApps, isCenter: Bool) { (self.watch, self.isCenter) = (watch, isCenter) }
    }

    /// From `waitingCallback`, on the main run loop.
    fileprivate static func called(_ element: AXWindowRef, _ name: String, _ context: Context) {
        guard let watch = context.watch, watch.isRunning else { return }
        if context.isCenter { watch.bannersChanged() } else { watch.windowChanged(element, isGone: name == kAXUIElementDestroyedNotification) }
    }

    private func windowChanged(_ element: AXWindowRef, isGone: Bool) {
        if isGone { return forget(where: { $0.element == element }) }
        var pid: pid_t = 0
        guard AXUIElementGetPid(element.element, &pid) == .success else { return }
        opened[pid, default: []].append(element)
        check(pid)
    }

    private func check(_ pid: pid_t, after seconds: TimeInterval = WaitingApps.patience) {
        checks[pid]?.cancel()
        checks[pid] = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled, let self else { return }
            checks[pid] = nil
            let new = opened.removeValue(forKey: pid) ?? []
            // In front, it is seen; left later, it is looked at then.
            guard let app = NSRunningApplication(processIdentifier: pid), !app.isActive else { return }
            let found = await worker.windows(pid, also: new)
            guard isRunning, !app.isActive else { return }
            Log.agents.info("dialogs behind: \(found.count), in sight \(found.filter(\.window.isInSight).count)")
            // Each by itself: a question answered leaves none of its time to the next one.
            let seen = inSight.removeValue(forKey: pid) ?? []
            var next = Self.patienceInSight
            forget(where: { known in known.pid == pid && !found.contains { $0.element == known.element } })
            for (element, window) in found where !known.values.contains(where: { $0.element == element }) {
                let isSystem = Self.system.contains(app.bundleIdentifier ?? "")
                guard let question = window.question(pid: pid, app: isSystem ? "macOS" : app.localizedName ?? "") else { continue }
                let since = seen.first { $0.element == element }?.since ?? .now
                let left = Self.patienceInSight - Date.now.timeIntervalSince(since)
                if window.isInSight, left > 0.1 {
                    opened[pid, default: []].append(element)
                    inSight[pid, default: []].append((element, since))
                    next = min(next, left)
                    continue
                }
                known[question.id] = (pid, element)
                if let observer = observers[pid], let context = contexts[pid] { await worker.watch(element, observer, context: context) }
                asks(question)
            }
            // The one that stands longest says when to look again.
            if inSight[pid] != nil, checks[pid] == nil { check(pid, after: next) }
        }
    }

    private func forget(where isGone: ((pid: pid_t, element: AXWindowRef)) -> Bool) {
        let ids = known.filter { isGone($0.value) }.map(\.key)
        guard !ids.isEmpty else { return }
        ids.forEach { known[$0] = nil }
        gone(ids)
    }

    // MARK: Notifications

    private func bannersChanged() {
        guard bannerCheck == nil else { return }
        bannerCheck = Task { [weak self] in
            // Its text is there a moment after its window.
            try? await Task.sleep(for: .seconds(0.4))
            guard let self, !Task.isCancelled else { return }
            bannerCheck = nil
            guard let center = NSRunningApplication.runningApplications(withBundleIdentifier: Self.center).first else { return }
            let banners = await worker.banners(center.processIdentifier).filter { !self.seenBanners.contains($0.id) }
            guard isRunning, !banners.isEmpty else { return }
            seenBanners = (seenBanners + banners.map(\.id)).suffix(200)
            guard banners.count <= Self.mostBanners else { return }
            for banner in banners where banner.asks {
                guard let name = banner.app, let app = Self.app(named: name), !app.isActive, app.processIdentifier != getpid(),
                      !WaitingBanner.isTalk(bundle: app.bundleIdentifier ?? "", category: Self.category(app)) else { continue }
                asks(WaitingQuestion(pid: app.processIdentifier, app: name, headline: banner.title, texts: banner.body.isEmpty ? [] : [banner.body], buttons: [], origin: .notification(banner.id)))
            }
        }
    }

    private static func app(named name: String) -> NSRunningApplication? {
        let apps = NSWorkspace.shared.runningApplications.filter { $0.localizedName == name }
        return apps.first { $0.activationPolicy == .regular } ?? apps.first
    }

    private static func category(_ app: NSRunningApplication) -> String {
        app.bundleURL.flatMap(Bundle.init(url:))?.object(forInfoDictionaryKey: "LSApplicationCategoryType") as? String ?? ""
    }
}

private nonisolated func waitingCallback(_: AXObserver, _ element: AXUIElement, _ name: CFString, _ pointer: UnsafeMutableRawPointer?) {
    guard let pointer else { return }
    let element = AXWindowRef(element: element), name = name as String, context = Unmanaged<WaitingApps.Context>.fromOpaque(pointer).takeUnretainedValue()
    MainActor.assumeIsolated { WaitingApps.called(element, name, context) }
}

/// The Accessibility calls, off the main thread and each with a quarter second's patience: an app that hangs holds up this
/// queue, never the island.
actor WaitingWorker {
    private let queue = DispatchSerialQueue(label: "notchisland.waiting.ax", qos: .utility)
    nonisolated var unownedExecutor: UnownedSerialExecutor { queue.asUnownedSerialExecutor() }

    private func application(_ pid: pid_t) -> AXUIElement {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.25)
        return app
    }

    private func value(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
    }
    private func text(_ element: AXUIElement, _ name: String) -> String { value(element, name) as? String ?? "" }
    private func elements(_ element: AXUIElement, _ name: String) -> [AXUIElement] { value(element, name) as? [AXUIElement] ?? [] }

    /// More than one of its attributes for one question to the app; nil for one it does not have.
    private func values(_ element: AXUIElement, _ names: [String]) -> [CFTypeRef?] {
        var found: CFArray?
        guard AXUIElementCopyMultipleAttributeValues(element, names as CFArray, AXCopyMultipleAttributeOptions(rawValue: 0), &found) == .success,
              let values = found as? [CFTypeRef], values.count == names.count else { return names.map { value(element, $0) } }
        // (What it does not have comes as an error in its place, or as nothing.)
        return values.map { value in
            if CFGetTypeID(value) == CFNullGetTypeID() { return nil }
            return CFGetTypeID(value) == AXValueGetTypeID() && AXValueGetType(value as! AXValue) == .axError ? nil : value
        }
    }

    func observe(_ pid: pid_t, _ names: [String], context: any AnyObject & Sendable) -> AXObserverRef? {
        var observer: AXObserver?
        guard AXObserverCreate(pid, waitingCallback, &observer) == .success, let observer else { return nil }
        let app = application(pid), pointer = Unmanaged.passUnretained(context).toOpaque()
        let added = names.filter { AXObserverAddNotification(observer, app, $0 as CFString, pointer) == .success }
        return added.isEmpty ? nil : AXObserverRef(observer: observer)
    }

    func watch(_ window: AXWindowRef, _ observer: AXObserverRef, context: any AnyObject & Sendable) {
        AXObserverAddNotification(observer.observer, window.element, kAXUIElementDestroyedNotification as CFString, Unmanaged.passUnretained(context).toOpaque())
    }

    /// The app's dialogs, with what stands in them. `also`: ones it said it opened (a sheet is in no list of windows).
    func windows(_ pid: pid_t, also: [AXWindowRef]) -> [(element: AXWindowRef, window: WaitingWindow)] {
        let app = application(pid)
        var candidates = also.map(\.element) + elements(app, kAXWindowsAttribute).prefix(40)
        if let focused = value(app, kAXFocusedWindowAttribute), CFGetTypeID(focused) == AXUIElementGetTypeID() { candidates.append(focused as! AXUIElement) }
        var result: [(element: AXWindowRef, window: WaitingWindow)] = []
        for element in candidates {
            let ref = AXWindowRef(element: element)
            guard !result.contains(where: { $0.element == ref }) else { continue }
            AXUIElementSetMessagingTimeout(element, 0.25)
            var window = WaitingWindow()
            // (Asked of every window of an app each time it is left.)
            let asked = values(element, [kAXSubroleAttribute, kAXRoleAttribute, kAXModalAttribute]), kind = asked[0] as? String
            window.isSheet = asked[1] as? String == kAXSheetRole
            window.isDialog = kind == kAXDialogSubrole || kind == kAXSystemDialogSubrole
            window.isModal = asked[2] as? Bool ?? false
            guard window.isSheet || window.isDialog || window.isModal, value(element, kAXMinimizedAttribute) as? Bool != true else { continue }
            window.canBeClosed = value(element, kAXCloseButtonAttribute) != nil
            window.title = text(element, kAXTitleAttribute)
            window.isInSight = isInSight(element, of: pid)
            var left = 80
            read(element, into: &window, depth: 0, left: &left)
            result.append((ref, window))
        }
        return result
    }

    /// Most of it is on the screen with no other app's window over it.
    private func isInSight(_ element: AXUIElement, of pid: pid_t) -> Bool {
        guard let position = value(element, kAXPositionAttribute), let size = value(element, kAXSizeAttribute),
              CFGetTypeID(position) == AXValueGetTypeID(), CFGetTypeID(size) == AXValueGetTypeID() else { return false }
        var frame = CGRect.zero
        AXValueGetValue(position as! AXValue, .cgPoint, &frame.origin)
        AXValueGetValue(size as! AXValue, .cgSize, &frame.size)
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        let windows = list.compactMap { info -> (pid: pid_t, frame: CGRect)? in
            guard let owner = info[kCGWindowOwnerPID as String] as? pid_t, let bounds = info[kCGWindowBounds as String] as? NSDictionary,
                  let frame = CGRect(dictionaryRepresentation: bounds), info[kCGWindowAlpha as String] as? Double ?? 1 > 0.5,
                  // The menu bar's, the Dock's and the notch's own windows are mostly clear.
                  info[kCGWindowLayer as String] as? Int ?? 0 == 0 || owner == pid else { return nil }
            return (owner, frame)
        }
        return WaitingWindow.isInSight(frame, of: pid, among: windows)
    }

    private func read(_ element: AXUIElement, into window: inout WaitingWindow, depth: Int, left: inout Int) {
        guard depth < 7, !window.hasContent else { return }
        for child in elements(element, kAXChildrenAttribute) {
            left -= 1
            guard left > 0 else { window.hasContent = true; return }
            switch text(child, kAXRoleAttribute) {
            case kAXButtonRole:
                let title = text(child, kAXTitleAttribute)
                if !title.isEmpty, text(child, kAXSubroleAttribute).isEmpty { window.buttons.append(title) }
            case kAXStaticTextRole: window.texts.append(text(child, kAXValueAttribute))
            case "AXWebArea", kAXTextAreaRole, kAXOutlineRole, kAXTableRole, kAXBrowserRole, kAXListRole, kAXTabGroupRole, kAXToolbarRole, kAXSliderRole:
                window.hasContent = true
                return
            case kAXSplitGroupRole:
                window.isPanel = true
                read(child, into: &window, depth: depth + 1, left: &left)
            default: read(child, into: &window, depth: depth + 1, left: &left)
            }
        }
    }

    private func bannerElements(_ pid: pid_t) -> [AXUIElement] {
        var found: [AXUIElement] = [], left = 120
        func look(_ element: AXUIElement, _ depth: Int) {
            guard depth < 9, left > 0 else { return }
            for child in elements(element, kAXChildrenAttribute) {
                left -= 1
                if ["AXNotificationCenterBanner", "AXNotificationCenterAlert"].contains(text(child, kAXSubroleAttribute)) { found.append(child) } else { look(child, depth + 1) }
            }
        }
        for window in elements(application(pid), kAXWindowsAttribute) { look(window, 0) }
        return found
    }

    func banners(_ pid: pid_t) -> [WaitingBanner] {
        bannerElements(pid).compactMap { element in
            var texts: [String: String] = [:]
            for child in elements(element, kAXChildrenAttribute) where text(child, kAXRoleAttribute) == kAXStaticTextRole { texts[text(child, kAXIdentifierAttribute)] = text(child, kAXValueAttribute) }
            let id = text(element, kAXIdentifierAttribute)
            guard !id.isEmpty, let title = texts["title"] else { return nil }
            return WaitingBanner(id: id, label: text(element, kAXDescriptionAttribute), title: title, body: [texts["subtitle"], texts["body"]].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: "\n"))
        }
    }

    func press(banner id: String, in pid: pid_t) {
        guard let element = bannerElements(pid).first(where: { text($0, kAXIdentifierAttribute) == id }) else { return }
        AXUIElementPerformAction(element, kAXPressAction as CFString)
    }

    func raise(_ window: AXWindowRef, pid: pid_t) {
        AXUIElementSetAttributeValue(application(pid), kAXFrontmostAttribute as CFString, kCFBooleanTrue)
        AXUIElementPerformAction(window.element, kAXRaiseAction as CFString)
    }
}
