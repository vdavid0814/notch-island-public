import Foundation

/// Everything that decides what the island shows, as plain values.
///
/// The controller fills this from the stores; the resolver turns it into a
/// presentation. Keeping the decision a pure function of one value means the
/// priority order is readable in one place and testable without AppKit.
nonisolated struct IslandInputs: Sendable, Equatable {
    /// The playing video is in full screen: nothing shows by itself (no pill, no notice). What the
    /// user opens — pointer, click, file drag onto the notch — still opens.
    var isHidden: Bool = false
    /// The assistant (Siri in the notch) is open: it outranks everything, including hiding.
    var wantsAssistant: Bool = false
    /// Settings is open in the island: below the assistant, above everything else.
    var wantsSettings: Bool = false
    /// How much of the assistant shows (see `AssistantRoom`).
    var assistantRoom: AssistantRoom = .field
    var wantsExpanded: Bool = false
    var page: ExpandedPage = .home
    var banner: BannerKind? = nil
    var isDragInProgress: Bool = false
    /// A window dragged under the notch can be let go there (Window Anchor).
    var isAnchorTargeted: Bool = false
    /// Running, paused, or finished-but-unacknowledged.
    var countdownActive: Bool = false
    /// Running, or paused with time on the clock.
    var stopwatchActive: Bool = false
    /// `MediaController.isActive`, already gated by the Now Playing preference.
    var nowPlayingActive: Bool = false
    /// The screen is being recorded (`ScreenRecorder`).
    var recordingActive: Bool = false
    /// While recording or offering an update, the panel was asked for (a page by name, or from the
    /// card): it opens instead of the card.
    var wantsPanelWhileRecording: Bool = false
    /// A new version is offered in the notch (`AppUpdater.notice`).
    var updateNoticeActive: Bool = false
    /// Files wait on the shelf and its count is to show in the closed notch.
    var shelfCountActive: Bool = false
}

nonisolated enum IslandResolver {
    /// Highest priority wins. What the user asked for beats what the system
    /// wants to say; a drag in flight beats a notice, because the drop banner
    /// is only useful while the drag lasts; ongoing activities come last since
    /// they are always there to fall back to.
    static func resolve(_ i: IslandInputs) -> IslandPresentation {
        if i.wantsAssistant { return .assistant(i.assistantRoom) }
        if i.wantsSettings { return .settings }
        // While recording (or offering an update in the pill), the pointer opens its card; the
        // panel only when asked for.
        if i.wantsExpanded {
            if !i.wantsPanelWhileRecording, let card = i.noticeCard { return .expanded(card) }
            return .expanded(i.page)
        }
        if i.isHidden {
            // Only the direct answer to something the user just did gets through.
            if let banner = i.banner, banner.showsWhileHidden { return .banner(banner) }
            return .idle
        }
        if i.isDragInProgress { return .banner(.dropTarget) }
        if i.isAnchorTargeted { return .banner(.anchorTarget) }
        if let banner = i.banner { return .banner(banner) }
        if i.recordingActive { return .compact(.recording) }
        // It stays until the user closes it (✕ on its card) or installs it: above every other
        // ongoing activity, below only a recording.
        if i.updateNoticeActive { return .compact(.update) }
        if i.countdownActive { return .compact(.timer) }
        if i.stopwatchActive { return .compact(.stopwatch) }
        if i.nowPlayingActive { return .compact(.nowPlaying) }
        if i.shelfCountActive { return .compact(.shelf) }
        return .idle
    }
}

nonisolated extension IslandInputs {
    /// The card the pointer opens instead of the panel: the recording's, or the update's when its
    /// pill is the one showing.
    var noticeCard: ExpandedPage? {
        if recordingActive { return .recording }
        if updateNoticeActive { return .update }
        return nil
    }
}
