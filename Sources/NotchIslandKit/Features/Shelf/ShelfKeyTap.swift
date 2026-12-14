import AppKit
import ApplicationServices
import os

/// Esc for the shelf's preview, while the app is not active (it never is when the pointer is on the
/// island: the keys go to the app in front). (Space opened it until Dec 14; now a click does.)
///
/// A session event tap for key presses at the head, as `CommandSpaceTap`: it swallows a plain Esc
/// (the preview closes), so the app in front never gets it; every other key passes straight
/// through. It runs only while it is wanted — the pointer on the island while a preview is open —
/// on its own thread (a tap must never wait for the main thread), and needs Accessibility, which
/// the app already asks for. Without it nothing is created and Esc goes where it always went.
@MainActor final class ShelfKeyTap {
    nonisolated enum Key: Sendable, Equatable { case escape }

    /// Called on the main actor for each press.
    var onKey: ((Key) -> Void)?

    private let shared = ShelfKeyTapShared()
    private var generation: UInt64 = 0
    private var isRunning = false

    /// Starts or stops the tap. Idempotent.
    func setWanted(_ wanted: Bool) {
        wanted ? start() : stop()
    }

    private func start() {
        guard !isRunning, AXIsProcessTrusted() else { return }
        isRunning = true
        generation &+= 1
        let generation = generation
        shared.begin(generation: generation)
        let deliver: @Sendable (Key) -> Void = { [weak self] key in
            Task { @MainActor in self?.onKey?(key) }
        }
        let thread = Thread { [shared] in
            ShelfKeyTapThread.run(generation: generation, shared: shared, deliver: deliver)
        }
        thread.name = "com.davidvarga.notchisland.shelfkeys"
        thread.qualityOfService = .userInteractive
        thread.start()
    }

    func stop() {
        guard isRunning else { return }
        isRunning = false
        generation &+= 1
        shared.end()
    }

    /// The decision for one key event. Pure, for tests: Esc with no Shift, Option, Control or
    /// Command; a swallowed press's repeats and key-up go with it.
    nonisolated static func swallows(keyCode: Int64, isDown: Bool, flags: CGEventFlags,
                                     pressed: inout Int64?) -> Key? {
        guard keyCode == 53 else { return nil }
        let key = Key.escape
        if !isDown {
            defer { if pressed == keyCode { pressed = nil } }
            return pressed == keyCode ? key : nil
        }
        if pressed == keyCode { return key }
        guard flags.intersection([.maskCommand, .maskShift, .maskAlternate, .maskControl]).isEmpty else { return nil }
        pressed = keyCode
        return key
    }
}

/// State shared between the main actor and the tap thread.
nonisolated private final class ShelfKeyTapShared: Sendable {
    private struct State {
        var activeGeneration: UInt64?
        var runLoop: CFRunLoop?
    }

    private let lock = OSAllocatedUnfairLock(uncheckedState: State())

    func begin(generation: UInt64) {
        lock.withLockUnchecked {
            $0.activeGeneration = generation
            $0.runLoop = nil
        }
    }

    func end() {
        let runLoop = lock.withLockUnchecked { state -> CFRunLoop? in
            state.activeGeneration = nil
            defer { state.runLoop = nil }
            return state.runLoop
        }
        if let runLoop {
            CFRunLoopPerformBlock(runLoop, CFRunLoopMode.commonModes.rawValue) { CFRunLoopStop(CFRunLoopGetCurrent()) }
            CFRunLoopWakeUp(runLoop)
        }
    }

    func attach(_ runLoop: CFRunLoop, generation: UInt64) -> Bool {
        lock.withLockUnchecked { state in
            guard state.activeGeneration == generation else { return false }
            state.runLoop = runLoop
            return true
        }
    }

    func isActive(_ generation: UInt64) -> Bool {
        lock.withLockUnchecked { $0.activeGeneration == generation }
    }
}

/// Confined to the tap thread.
nonisolated private final class ShelfKeyTapSession {
    let deliver: @Sendable (ShelfKeyTap.Key) -> Void
    let shared: ShelfKeyTapShared
    var port: CFMachPort?
    var pressed: Int64?

    init(deliver: @escaping @Sendable (ShelfKeyTap.Key) -> Void, shared: ShelfKeyTapShared) {
        self.deliver = deliver
        self.shared = shared
    }

    func handle(_ type: CGEventType, _ event: CGEvent) -> Unmanaged<CGEvent>? {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            if let port, CommandSpaceTap.mayReenable(after: type) { CGEvent.tapEnable(tap: port, enable: true) }
            return Unmanaged.passUnretained(event)
        case .keyDown, .keyUp:
            let isDown = type == .keyDown
            let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
            guard let key = ShelfKeyTap.swallows(keyCode: keyCode, isDown: isDown, flags: event.flags,
                                                 pressed: &pressed) else {
                return Unmanaged.passUnretained(event)
            }
            let isRepeat = event.getIntegerValueField(.keyboardEventAutorepeat) != 0
            if isDown, !isRepeat { deliver(key) }
            return nil
        default:
            return Unmanaged.passUnretained(event)
        }
    }
}

nonisolated private enum ShelfKeyTapThread {
    static func run(generation: UInt64, shared: ShelfKeyTapShared, deliver: @escaping @Sendable (ShelfKeyTap.Key) -> Void) {
        let session = ShelfKeyTapSession(deliver: deliver, shared: shared)
        let callback: CGEventTapCallBack = { _, type, event, refcon in
            guard let refcon else { return Unmanaged.passUnretained(event) }
            return Unmanaged<ShelfKeyTapSession>.fromOpaque(refcon).takeUnretainedValue().handle(type, event)
        }
        withExtendedLifetime(session) {
            let mask = (CGEventMask(1) << CGEventMask(CGEventType.keyDown.rawValue))
                | (CGEventMask(1) << CGEventMask(CGEventType.keyUp.rawValue))
            guard let port = CGEvent.tapCreate(
                tap: .cgSessionEventTap,
                place: .headInsertEventTap,
                options: .defaultTap,
                eventsOfInterest: mask,
                callback: callback,
                userInfo: Unmanaged.passUnretained(session).toOpaque()
            ) else {
                Log.shelf.notice("shelf key tap refused")
                return
            }
            guard let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0),
                  let runLoop = CFRunLoopGetCurrent(),
                  shared.attach(runLoop, generation: generation) else {
                CFMachPortInvalidate(port)
                return
            }
            session.port = port
            CFRunLoopAddSource(runLoop, source, .commonModes)
            CGEvent.tapEnable(tap: port, enable: true)
            while shared.isActive(generation) {
                let result = CFRunLoopRunInMode(.defaultMode, .greatestFiniteMagnitude, false)
                if result == .finished || result == .stopped, !shared.isActive(generation) { break }
            }
            CGEvent.tapEnable(tap: port, enable: false)
            CFRunLoopRemoveSource(runLoop, source, .commonModes)
            CFMachPortInvalidate(port)
        }
    }
}
