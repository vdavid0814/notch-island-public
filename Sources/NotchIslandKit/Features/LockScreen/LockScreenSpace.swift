import AppKit

/// A Space above the Lock Screen for one small window of ours.
///
/// The Lock Screen is a Space of its own that lies over all others: a window of any level below it is not seen. macOS has
/// no public way over it; the window server's own calls make a Space at the level its notifications are shown at there
/// (400; the Lock Screen itself is at 300). They are looked up when needed and nothing is shown on a system without them.
/// Nothing here touches the Lock Screen itself, its password field or the keyboard.
final class LockScreenSpace {
    private struct Calls {
        typealias Connection = @convention(c) () -> Int32
        typealias Create = @convention(c) (Int32, Int32, Int32) -> UInt64
        typealias SetLevel = @convention(c) (Int32, UInt64, Int32) -> Int32
        typealias Spaces = @convention(c) (Int32, CFArray) -> Int32
        typealias Add = @convention(c) (Int32, UInt64, CFArray, Int32) -> Int32
        typealias Destroy = @convention(c) (Int32, UInt64) -> Int32

        let connection: Connection, create: Create, setLevel: SetLevel, show: Spaces, hide: Spaces, add: Add, destroy: Destroy

        init?() {
            let all = UnsafeMutableRawPointer(bitPattern: -2)
            func call<T>(_ name: String, _: T.Type) -> T? { dlsym(all, name).map { unsafeBitCast($0, to: T.self) } }
            guard let connection = call("SLSMainConnectionID", Connection.self), let create = call("SLSSpaceCreate", Create.self),
                  let setLevel = call("SLSSpaceSetAbsoluteLevel", SetLevel.self), let show = call("SLSShowSpaces", Spaces.self),
                  let hide = call("SLSHideSpaces", Spaces.self),
                  let add = call("SLSSpaceAddWindowsAndRemoveFromSpaces", Add.self),
                  let destroy = call("SLSSpaceDestroy", Destroy.self) else { return nil }
            (self.connection, self.create, self.setLevel, self.show, self.hide, self.add, self.destroy)
                = (connection, create, setLevel, show, hide, add, destroy)
        }
    }

    private static let calls = Calls()
    static var isAvailable: Bool { calls != nil }

    static let level: Int32 = 400

    private let calls: Calls
    private let id: UInt64

    init?() {
        guard let calls = Self.calls else { return nil }
        let connection = calls.connection()
        id = calls.create(connection, 1, 0)
        guard id != 0 else { return nil }
        self.calls = calls
        _ = calls.setLevel(connection, id, Self.level)
        _ = calls.show(connection, [id] as CFArray)
    }

    /// `window`, on the screen already, moves here from every other Space.
    func take(_ window: NSWindow) {
        guard window.windowNumber > 0 else { return }
        _ = calls.add(calls.connection(), id, [window.windowNumber] as CFArray, 7)
    }

    /// After its window has been ordered out.
    func close() {
        _ = calls.hide(calls.connection(), [id] as CFArray)
        _ = calls.destroy(calls.connection(), id)
    }
}
