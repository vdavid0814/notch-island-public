import Foundation

/// What preferences, permissions and system state currently ask of the long-running features.
///
/// `AppModel` snapshots this whenever one of its inputs changes and applies only the difference
/// (`actions(from:to:)`), so a preference write that does not affect a feature never restarts it —
/// the legacy app re-applied every module on every slider tick.
nonisolated struct FeatureState: Sendable, Equatable {
    var nowPlaying = false
    /// Browser and video-app playback on top of Music and Spotify.
    var webMedia = false
    var levels = false
    /// Swallow the volume/brightness keys (replace the system HUD).
    var interception = false
    /// The user wants interception but Accessibility is not granted yet.
    var needsAccessibility = false
    var dragMonitor = false
    var suspended = false
    /// Watch for full-screen windows: for hiding during full-screen video, and for keeping the
    /// menu bar from sliding down at the notch in any full-screen app.
    var fullscreenMonitor = false
    /// Some full-screen window is on the notch screen.
    var fullscreenPresent = false
    /// ⌘Space is taken over to open Siri in the notch.
    var commandSpace = false
    /// The playing video is in full screen on the notch screen and the island steps aside.
    var hidden = false
    /// The liquid runs out to macOS's volume card, to its AirPods card.
    var liquidVolume = false
    var liquidAirPods = false
    /// Window Anchor runs: the preference is on and Accessibility is trusted. Off, it has no
    /// monitors or observers at all.
    var anchor = false
    /// A window dragged to the notch is anchored.
    var anchorDrag = false
    /// The anchored window is left alone: asleep or locked, a full-screen space, no notch screen.
    var anchorPaused = false
    /// Its live copy is put away: asleep or locked, no notch screen. Not for a full-screen space:
    /// the copy stays over the app there.
    var anchorMirrorPaused = false
    /// The anchored window is copied live while covered (the preference; Screen Recording is
    /// checked where the stream starts).
    var anchorMirror = false
    /// The notch on the Lock Screen: the setting, and the Lock Screen being up to show it on.
    var lockScreen = false
    var lockScreenShown = false
    /// The player is not listened to: suspended, unless the Lock Screen shows the song.
    var mediaSuspended = false

    /// Everything stopped: the state before `start()` and after `stop()`.
    static let off = FeatureState()

    init() {}

    init(
        showNowPlaying: Bool,
        showWebMedia: Bool = true,
        showLevelHUD: Bool,
        levelWidgets: Bool = false,
        replaceSystemHUD: Bool,
        accessibilityTrusted: Bool,
        keyTapsHeld: Bool = false,
        shelfEnabled: Bool,
        suspended: Bool,
        hideInFullscreen: Bool = false,
        fullscreenActive: Bool = false,
        fullscreenPresent: Bool = false,
        commandSpaceOpensSiri: Bool = false,
        liquidVolume: Bool = false,
        liquidAirPods: Bool = false,
        anchorEnabled: Bool = false,
        anchorByDrag: Bool = false,
        anchorMirror: Bool = false,
        anchorPaused: Bool = false,
        anchorAway: Bool = false,
        lockScreen: LockScreenSettings = LockScreenSettings(),
        lockedAwake: Bool = false
    ) {
        nowPlaying = showNowPlaying
        webMedia = showNowPlaying && showWebMedia
        // Levels are only read to drive the HUD or a volume/brightness widget; with neither, nothing
        // consumes them.
        levels = showLevelHUD || levelWidgets
        // Swallowing keys while the level HUD is hidden would leave the user with no HUD at all,
        // and while suspended (locked, asleep) the island is ordered out, so the system HUD has to
        // stay in charge there too.
        fullscreenMonitor = true
        self.fullscreenPresent = fullscreenPresent && !suspended
        // Held while a permission they need is being reset: a key tap left in place as its
        // permission goes stalls every key and click on the Mac (`PermissionCenter.reset`).
        commandSpace = commandSpaceOpensSiri && accessibilityTrusted && !keyTapsHeld && !suspended
        hidden = hideInFullscreen && fullscreenActive && !suspended
        // Hidden for a full-screen video is not such a case: the island still answers the keys there
        // (the level banner is the direct answer to a key press, and shows while hidden).
        interception = showLevelHUD && replaceSystemHUD && accessibilityTrusted && !keyTapsHeld && !suspended
        needsAccessibility = showLevelHUD && replaceSystemHUD && !accessibilityTrusted
        dragMonitor = shelfEnabled
        self.suspended = suspended
        self.liquidVolume = liquidVolume
        self.liquidAirPods = liquidAirPods
        anchor = anchorEnabled && accessibilityTrusted
        anchorDrag = anchor && anchorByDrag
        self.anchorMirror = anchor && anchorMirror
        self.anchorPaused = anchor && (anchorPaused || anchorAway || suspended)
        anchorMirrorPaused = anchor && (anchorPaused || suspended)
        self.lockScreen = lockScreen.isOn
        lockScreenShown = lockScreen.isOn && lockedAwake
        mediaSuspended = suspended && !(lockScreenShown && lockScreen.showsSong)
    }

    /// The side effects that move the features from `applied` (nil = never) to `new`, in the
    /// order they must run: the level reader starts before the interceptor is armed and the
    /// interceptor is disarmed before the reader stops.
    static func actions(from applied: FeatureState?, to new: FeatureState) -> [FeatureAction] {
        let old = applied ?? .off
        var actions: [FeatureAction] = []

        if new.nowPlaying != old.nowPlaying {
            actions.append(new.nowPlaying ? .startMedia : .stopMedia)
        }
        if new.webMedia != old.webMedia {
            actions.append(.setWebMedia(new.webMedia))
        }

        if new.levels != old.levels {
            if new.levels {
                actions.append(.startLevels)
                if new.interception { actions.append(.setInterception(true)) }
            } else {
                if old.interception { actions.append(.setInterception(false)) }
                actions.append(.stopLevels)
            }
        } else if new.interception != old.interception {
            actions.append(.setInterception(new.interception))
        }

        // Rising edge only; PermissionCenter additionally limits the prompt to once per launch.
        if new.needsAccessibility && !old.needsAccessibility {
            actions.append(.requestAccessibility)
        }

        if new.dragMonitor != old.dragMonitor {
            actions.append(new.dragMonitor ? .startDragMonitor : .stopDragMonitor)
        }

        if new.lockScreen && !old.lockScreen { actions.append(.setLockScreen(true)) }
        // Gone from the Lock Screen before the island is back, up there after it went.
        if !new.lockScreenShown && old.lockScreenShown { actions.append(.showLockScreen(false)) }
        if new.suspended != old.suspended {
            actions.append(.setSuspended(new.suspended))
        }
        if new.lockScreenShown && !old.lockScreenShown { actions.append(.showLockScreen(true)) }
        if !new.lockScreen && old.lockScreen { actions.append(.setLockScreen(false)) }

        if new.fullscreenMonitor != old.fullscreenMonitor {
            actions.append(.setFullscreenMonitor(new.fullscreenMonitor))
        }
        if new.hidden != old.hidden {
            actions.append(.setHidden(new.hidden))
        }
        if new.fullscreenPresent != old.fullscreenPresent {
            actions.append(.setFullscreenPresent(new.fullscreenPresent))
        }
        if new.commandSpace != old.commandSpace {
            actions.append(.setCommandSpace(new.commandSpace))
        }
        // A card's liquid turned on: its frames ahead of the first flow (at launch `AppModel.start`
        // works them out once the launch has settled).
        if applied != nil, (new.liquidVolume && !old.liquidVolume) || (new.liquidAirPods && !old.liquidAirPods) {
            actions.append(.prewarmLiquid)
        }
        // The anchor starts before its parts are set and stops after they are cleared.
        if new.anchor && !old.anchor { actions.append(.setAnchor(true)) }
        if new.anchorPaused != old.anchorPaused { actions.append(.setAnchorPaused(new.anchorPaused)) }
        if new.anchorDrag != old.anchorDrag { actions.append(.setAnchorDrag(new.anchorDrag)) }
        if new.anchorMirrorPaused != old.anchorMirrorPaused { actions.append(.setAnchorMirrorPaused(new.anchorMirrorPaused)) }
        if new.anchorMirror != old.anchorMirror { actions.append(.setAnchorMirror(new.anchorMirror)) }
        if !new.anchor && old.anchor { actions.append(.setAnchor(false)) }
        return actions
    }
}

nonisolated enum FeatureAction: Sendable, Equatable {
    case startMedia, stopMedia
    case setWebMedia(Bool)
    case startLevels, stopLevels
    case setInterception(Bool)
    case requestAccessibility
    case startDragMonitor, stopDragMonitor
    case setSuspended(Bool)
    case setLockScreen(Bool)
    case showLockScreen(Bool)
    case setFullscreenMonitor(Bool)
    case setHidden(Bool)
    case setFullscreenPresent(Bool)
    case setCommandSpace(Bool)
    case prewarmLiquid
    case setAnchor(Bool)
    case setAnchorDrag(Bool)
    case setAnchorPaused(Bool)
    case setAnchorMirrorPaused(Bool)
    case setAnchorMirror(Bool)
}
