import AudioToolbox
import CoreAudio
import os

/// Output volume state of the default output device, as read from the HAL.
nonisolated struct VolumeSnapshot: Sendable, Equatable {
    var value: Double
    var isMuted: Bool
    /// Virtual main volume (or channel 1/2 scalars) settable: gates swallowing the volume keys.
    var canSetVolume: Bool
    /// `kAudioDevicePropertyMute` settable: gates swallowing the mute key.
    var canSetMute: Bool
    /// The output's own name (the cards over macOS's volume card show it).
    var deviceName: String?

    static let noDevice = VolumeSnapshot(value: 0, isMuted: false, canSetVolume: false, canSetMute: false)

    var reading: LevelReading {
        LevelReading(value: value, isMuted: isMuted, isAvailable: canSetVolume, kind: .volume)
    }

    /// A change a person would notice: more than 0.1 % or a mute flip.
    func differsAudibly(from other: VolumeSnapshot) -> Bool {
        abs(value - other.value) > 0.001 || isMuted != other.isMuted
    }

    func hasSameCapabilities(as other: VolumeSnapshot) -> Bool {
        canSetVolume == other.canSetVolume && canSetMute == other.canSetMute
    }
}

/// A volume of nothing is silence. An output at volume 0 still plays, very quietly (its lowest
/// volume is a gain like any other, not off — a user heard the music go on at 0 %, until the mute
/// key was pressed), so macOS's own keys mute it there, and so does the island: taken down to
/// nothing the output is muted, raised again it is unmuted.
nonisolated enum VolumeSilence {
    /// Under this a volume is nothing: it reads "0 %".
    static let threshold = 0.005

    static func snapped(_ value: Double) -> Double { value < threshold ? 0 : value }

    /// The mute to write with a volume of `target`; nil: left as it is. `unmutes`: the change is one
    /// that unmutes a muted output (the slider raised, the volume-up key).
    static func mute(at target: Double, isMuted: Bool, unmutes: Bool) -> Bool? {
        if target < threshold { return isMuted ? nil : true }
        return isMuted && unmutes ? false : nil
    }

    /// The mute after the mute key: the other one — but never unmuted at nothing.
    static func toggled(isMuted: Bool, value: Double) -> Bool { value < threshold ? true : !isMuted }
}

/// Owns the CoreAudio HAL for output volume. Output volume needs no permission (TCC covers input only).
///
/// Every HAL call happens on one private serial queue, which is also this actor's executor: property
/// listener blocks are registered on that queue, so they run isolated to the actor, and reads, writes
/// and notification handling are strictly ordered. That ordering is what lets `lastPublished` swallow
/// the echo of our own writes at the source.
actor VolumeService {
    typealias UpdateHandler = @Sendable (VolumeSnapshot, LevelUpdateReason) -> Void

    private let queue = DispatchSerialQueue(label: "com.davidvarga.notchisland.coreaudio", qos: .userInitiated)
    nonisolated var unownedExecutor: UnownedSerialExecutor { queue.asUnownedSerialExecutor() }

    /// Holding a volume key (or dragging Control Center's slider) produces a burst of HAL
    /// notifications, several per change (main volume + each channel). One read per frame is plenty.
    private static let coalescingWindow: Duration = .milliseconds(16)

    private var onUpdate: UpdateHandler?
    private var device = AudioObjectID(kAudioObjectUnknown)
    /// Asked of the HAL as the output changes (or is renamed), not at every change of its volume.
    private var deviceName: String?
    /// Listener blocks can only be removed with the identical block object, so they are kept with
    /// the address they were added for.
    private var systemListener: AudioObjectPropertyListenerBlock?
    private var deviceListeners: [(address: AudioObjectPropertyAddress, block: AudioObjectPropertyListenerBlock)] = []
    private var lastPublished = VolumeSnapshot.noDevice
    private var pendingRead: Task<Void, Never>?

    /// Binds to the current default output, starts listening, and returns the current state.
    /// Idempotent.
    func start(onUpdate: @escaping UpdateHandler) -> VolumeSnapshot {
        self.onUpdate = onUpdate
        if systemListener == nil {
            let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
                // The HAL invokes this on `queue`, our executor; `assumeIsolated` verifies that.
                self?.assumeIsolated { $0.defaultDeviceChanged() }
            }
            var address = HAL.defaultOutputDeviceAddress
            let status = AudioObjectAddPropertyListenerBlock(HAL.systemObject, &address, queue, block)
            if status == noErr {
                systemListener = block
            } else {
                Log.levels.error("default output listener failed (\(status)) — device switches unobserved")
            }
        }
        bind(to: HAL.defaultOutputDevice())
        lastPublished = read()
        return lastPublished
    }

    /// Removes every listener. Idempotent.
    func stop() {
        onUpdate = nil
        pendingRead?.cancel()
        pendingRead = nil
        unbind()
        if let block = systemListener {
            var address = HAL.defaultOutputDeviceAddress
            AudioObjectRemovePropertyListenerBlock(HAL.systemObject, &address, queue, block)
            systemListener = nil
        }
        lastPublished = .noDevice
    }

    /// Island slider. Raising the level of a muted output unmutes it, like Control Center's slider;
    /// taken down to nothing it is muted (`VolumeSilence`).
    func setVolume(_ value: Double) -> VolumeSnapshot {
        let current = read()
        let target = VolumeSilence.snapped(LevelStepper.clamped(value))
        if current.canSetVolume { writeVolume(target) }
        if current.canSetMute, let muted = VolumeSilence.mute(at: target, isMuted: current.isMuted, unmutes: target > 0) {
            writeMute(muted)
        }
        return commit()
    }

    /// Media key. Stepping up while muted unmutes first, the way the hardware key does; stepped
    /// down to nothing the output is muted.
    func step(up: Bool, fine: Bool) -> VolumeSnapshot {
        let current = read()
        let target = LevelStepper.stepped(current.value, up: up, fine: fine)
        if current.canSetVolume { writeVolume(target) }
        if current.canSetMute, let muted = VolumeSilence.mute(at: current.canSetVolume ? target : current.value,
                                                             isMuted: current.isMuted, unmutes: up) {
            writeMute(muted)
        }
        return commit()
    }

    /// The mute key. At nothing the output stays muted: unmuted there it would play, faintly.
    func toggleMute() -> VolumeSnapshot {
        let current = read()
        if current.canSetMute { writeMute(VolumeSilence.toggled(isMuted: current.isMuted, value: current.value)) }
        return commit()
    }

    // MARK: - Private

    /// The state after a write is what the caller gets back; remembering it makes the HAL's
    /// notifications about that same write compare equal and publish nothing.
    private func commit() -> VolumeSnapshot {
        lastPublished = read()
        return lastPublished
    }

    private func defaultDeviceChanged() {
        let newDevice = HAL.defaultOutputDevice()
        guard newDevice != device else { return }
        bind(to: newDevice)
        pendingRead?.cancel()
        pendingRead = nil
        // The new device's state is the current state, not a change: adopt it silently. Its
        // capabilities (and so which keys may be swallowed) may differ — AirPods vs. HDMI.
        lastPublished = read()
        onUpdate?(lastPublished, .silent)
    }

    private func levelChanged() {
        guard pendingRead == nil else { return }
        pendingRead = Task {
            try? await Task.sleep(for: Self.coalescingWindow)
            guard !Task.isCancelled else { return }
            pendingRead = nil
            publishIfChanged()
        }
    }

    private func publishIfChanged() {
        guard let onUpdate else { return }
        let snapshot = read()
        guard snapshot != lastPublished else {
            onUpdate(snapshot, .touched)
            return
        }
        lastPublished = snapshot
        onUpdate(snapshot, .external)
    }

    private func bind(to newDevice: AudioObjectID) {
        unbind()
        device = newDevice
        guard newDevice != kAudioObjectUnknown else { return }
        deviceName = DiagnosticsEnvironment.deviceName(newDevice)
        // Channel scalars only matter (and only cost wakeups) when there is no virtual main volume.
        let volumeAddresses = HAL.has(newDevice, HAL.virtualMainVolumeAddress)
            ? [HAL.virtualMainVolumeAddress]
            : HAL.channelVolumeAddresses
        for var address in volumeAddresses + [HAL.muteAddress] where HAL.has(newDevice, address) {
            let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
                // Runs on `queue`, our executor (see the type comment).
                self?.assumeIsolated { $0.levelChanged() }
            }
            let status = AudioObjectAddPropertyListenerBlock(newDevice, &address, queue, block)
            if status == noErr {
                deviceListeners.append((address, block))
            } else {
                Log.levels.error("volume listener failed (\(status)) on device \(newDevice)")
            }
        }
        var address = HAL.nameAddress
        let renamed: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            self?.assumeIsolated { $0.nameChanged() }
        }
        if AudioObjectAddPropertyListenerBlock(newDevice, &address, queue, renamed) == noErr {
            deviceListeners.append((address, renamed))
        }
    }

    private func nameChanged() {
        guard HAL.isAlive(device) else { return }
        deviceName = DiagnosticsEnvironment.deviceName(device)
        lastPublished = read()
        onUpdate?(lastPublished, .silent)
    }

    private func unbind() {
        // A device that has gone (headphones taken off) took its listeners with it; asking it to
        // remove them logged "no object with given ID" (a tester's log, v0.4.9).
        if HAL.isAlive(device) {
            for var listener in deviceListeners {
                AudioObjectRemovePropertyListenerBlock(device, &listener.address, queue, listener.block)
            }
        }
        deviceListeners.removeAll()
        device = AudioObjectID(kAudioObjectUnknown)
        deviceName = nil
    }

    private func read() -> VolumeSnapshot {
        guard device != kAudioObjectUnknown, HAL.isAlive(device) else { return .noDevice }
        var snapshot = VolumeSnapshot.noDevice
        snapshot.deviceName = deviceName
        if HAL.has(device, HAL.virtualMainVolumeAddress) {
            snapshot.value = Double(HAL.float32(device, HAL.virtualMainVolumeAddress) ?? 0)
            snapshot.canSetVolume = HAL.isSettable(device, HAL.virtualMainVolumeAddress)
        } else {
            // Many HDMI/aggregate devices have no virtual main volume: average the channels that answer.
            let channels = HAL.channelVolumeAddresses.filter { HAL.has(device, $0) }
            let values = channels.compactMap { HAL.float32(device, $0) }
            snapshot.value = values.isEmpty ? 0 : Double(values.reduce(0, +)) / Double(values.count)
            snapshot.canSetVolume = channels.contains { HAL.isSettable(device, $0) }
        }
        snapshot.value = LevelStepper.clamped(snapshot.value)
        if HAL.has(device, HAL.muteAddress) {
            snapshot.isMuted = (HAL.uint32(device, HAL.muteAddress) ?? 0) != 0
            snapshot.canSetMute = HAL.isSettable(device, HAL.muteAddress)
        }
        return snapshot
    }

    private func writeVolume(_ value: Double) {
        let level = Float32(value)
        if HAL.isSettable(device, HAL.virtualMainVolumeAddress) {
            HAL.setFloat32(device, HAL.virtualMainVolumeAddress, level)
        } else {
            for address in HAL.channelVolumeAddresses where HAL.isSettable(device, address) {
                HAL.setFloat32(device, address, level)
            }
        }
    }

    private func writeMute(_ muted: Bool) {
        HAL.setUInt32(device, HAL.muteAddress, muted ? 1 : 0)
    }
}

/// Thin, typed wrappers over the AudioObject C API. Only ever called from `VolumeService`'s queue.
nonisolated enum HAL {
    static let systemObject = AudioObjectID(kAudioObjectSystemObject)

    static let defaultOutputDeviceAddress = AudioObjectPropertyAddress(
        mSelector: kAudioHardwarePropertyDefaultOutputDevice,
        mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain)

    /// The volume the system's own slider and keys drive (AudioToolbox's virtual main volume).
    static let virtualMainVolumeAddress = AudioObjectPropertyAddress(
        mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
        mScope: kAudioDevicePropertyScopeOutput,
        mElement: kAudioObjectPropertyElementMain)

    static let muteAddress = AudioObjectPropertyAddress(
        mSelector: kAudioDevicePropertyMute,
        mScope: kAudioDevicePropertyScopeOutput,
        mElement: kAudioObjectPropertyElementMain)

    static let nameAddress = AudioObjectPropertyAddress(
        mSelector: kAudioObjectPropertyName,
        mScope: kAudioObjectPropertyScopeGlobal,
        mElement: kAudioObjectPropertyElementMain)

    /// Fallback for devices without a virtual main volume: the left/right channel scalars.
    static let channelVolumeAddresses: [AudioObjectPropertyAddress] = [1, 2].map {
        AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyVolumeScalar,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: $0)
    }

    static func defaultOutputDevice() -> AudioObjectID {
        var address = defaultOutputDeviceAddress
        var device = AudioObjectID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        let status = AudioObjectGetPropertyData(systemObject, &address, 0, nil, &size, &device)
        return status == noErr ? device : AudioObjectID(kAudioObjectUnknown)
    }

    /// Still among the system's devices: asking a device that has gone anything logs a HAL error.
    static func isAlive(_ object: AudioObjectID) -> Bool {
        guard object != kAudioObjectUnknown else { return false }
        var address = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDevices, mScope: kAudioObjectPropertyScopeGlobal,
                                                 mElement: kAudioObjectPropertyElementMain)
        var size: UInt32 = 0
        let system = AudioObjectID(kAudioObjectSystemObject)
        guard AudioObjectGetPropertyDataSize(system, &address, 0, nil, &size) == noErr, size > 0 else { return false }
        var devices = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(system, &address, 0, nil, &size, &devices) == noErr else { return false }
        return devices.contains(object)
    }

    static func has(_ object: AudioObjectID, _ address: AudioObjectPropertyAddress) -> Bool {
        // No device (between two, as headphones come and go): asking logs a HAL error.
        guard object != kAudioObjectUnknown else { return false }
        var address = address
        return AudioObjectHasProperty(object, &address)
    }

    static func isSettable(_ object: AudioObjectID, _ address: AudioObjectPropertyAddress) -> Bool {
        guard has(object, address) else { return false }
        var address = address
        var settable: DarwinBoolean = false
        return AudioObjectIsPropertySettable(object, &address, &settable) == noErr && settable.boolValue
    }

    static func float32(_ object: AudioObjectID, _ address: AudioObjectPropertyAddress) -> Float32? {
        get(object, address, as: Float32(0))
    }

    static func uint32(_ object: AudioObjectID, _ address: AudioObjectPropertyAddress) -> UInt32? {
        get(object, address, as: UInt32(0))
    }

    static func setFloat32(_ object: AudioObjectID, _ address: AudioObjectPropertyAddress, _ value: Float32) {
        set(object, address, value)
    }

    static func setUInt32(_ object: AudioObjectID, _ address: AudioObjectPropertyAddress, _ value: UInt32) {
        set(object, address, value)
    }

    private static func get<T: BitwiseCopyable>(_ object: AudioObjectID, _ address: AudioObjectPropertyAddress, as initial: T) -> T? {
        var address = address
        var value = initial
        var size = UInt32(MemoryLayout<T>.size)
        return AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value) == noErr ? value : nil
    }

    private static func set<T: BitwiseCopyable>(_ object: AudioObjectID, _ address: AudioObjectPropertyAddress, _ value: T) {
        var address = address
        var value = value
        let status = AudioObjectSetPropertyData(object, &address, 0, nil, UInt32(MemoryLayout<T>.size), &value)
        if status != noErr {
            Log.levels.error("HAL write '\(address.mSelector)' failed (\(status)) on device \(object)")
        }
    }
}
