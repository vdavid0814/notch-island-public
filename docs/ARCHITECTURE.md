# Architecture

## Targets

| Target | What |
|---|---|
| `NotchIsland` (executable) | one line: `NotchIslandApp.main()` |
| `NotchIslandKit` (library) | everything else |
| `NotchIslandKitTests` | Swift Testing suites for every pure piece |

Swift 6 language mode with `defaultIsolation(MainActor)`: everything is on the main
actor unless it says `nonisolated`. Pure value types and the logic worth testing
(resolver, layout, stage geometry, power announcer, level stepper, media-key
decoding, adapter protocol parsing, timer state machine…) are `nonisolated` and
`Sendable`. C callbacks (event tap, CoreAudio, IOKit, DisplayServices) run off the
main actor and hop back explicitly.

## Layers

```
App/            NotchIslandApp (MenuBarExtra scene), AppDelegate, AppModel (composition root),
                AppCommand (URL parser), DemoDirector, FeaturePlan (preference → feature diff)
Island/         the island's brain
  IslandPresentation   idle | compact(activity) | banner(kind) | expanded(page) — KIND only, never data
  IslandResolver       pure: inputs → presentation (priority: expanded > drag > banner > timer > stopwatch > music)
  IslandLayout         pure: sizes, radii per presentation (compact/banner hug the notch, expanded scales)
  IslandModel          presentation, page, pin, hover; apply() brackets willTransition/didTransition
  BannerCenter         the one transient banner, deadlines, hold, pre-empting vs non-pre-empting posts
  IslandController     policy: hover dwell, close grace, never-visited timeout, drag & drop, banner hold
  Window/              IslandPanel (the stage), IslandHostingView (hit test, hover, drops),
                       IslandWindowController (staging, re-anchoring, suspension), StageGeometry,
                       NotchMetrics, PointerMonitor
DesignSystem/   IslandGlass (the material), IslandGlassButtonStyle, IslandLiquidSegment,
                IslandShape, Metrics, Motion
Views/          IslandRootView + Compact/, Banner/, Expanded/, Components/
Features/       Media/, Levels/, Power/, Shelf/, Timers/ — each an @Observable store + services
                Widgets/ — what a widget is, its layouts, how Customize changes it: WIDGET-SYSTEM.md
System/         Permissions, SystemActivity, Haptics, LaunchAtLogin, Log
Settings/       Preferences (UserDefaults, "ni2." keys), SettingsWindowController, SettingsView
```

Data flows one way: services push into feature stores; `IslandController` observes
the stores it needs (re-arming `withObservationTracking`), resolves the next
presentation and calls `IslandModel.apply`; the views read the stores directly.
Because the presentation carries only the *kind* of content, a volume step or a
track change never re-stages the window or restarts a spring.

## The window

The panel is a borderless, non-activating `NSPanel` one level above the menu bar,
on all Spaces and over full-screen apps, never key, transparent, no shadow.

Its frame is a **stage** owned by `IslandWindowController`:

* at rest and idle it is exactly the notch rectangle — nothing of ours covers a
  menu-bar item;
* before a transition it grows to cover both ends plus a margin for spring
  overshoot, `Motion.settleDuration` later it shrinks to the resting frame;
* `IslandPanel.stage(_:)` is the only way to move it: it sets the frame without
  displaying, lays SwiftUI out for the new size, then displays — so the new size
  is a non-animated update of its own, ahead of the animated state change.

Two rules came out of a live crash and are load-bearing:

1. The `NSHostingView` is **not** the panel's content view. As the content view of
   a non-resizable window it resized the window to its SwiftUI content on every
   animation frame (even with `sizingOptions = []`), which moved the window during
   AppKit's constraint passes until AppKit threw. A plain `NSView` is the content
   view and the hosting view fills it; the panel refuses any frame it did not stage.
2. Pointer state is never reported synchronously from inside a frame or rect
   change; it is re-evaluated on the next main-actor turn, coalesced.

Hit testing is scoped to the island rect (the union of both ends while a
transition runs). At idle an almost-transparent fill (alpha > 0) under the notch
lets the window server deliver hover.

## Screens

`IslandScreenPicker` picks the island's screen from every screen (`ScreenLocator.candidates()`, each
named by vendor-model-serial, which outlives a reconnection) and the user's `IslandScreenChoice`:
automatic (the notch, else the menu bar's screen), the MacBook's, or a monitor (that one, else any).
`IslandWindowController` re-anchors when the screens change and when the choice does — after the island
has closed if it is open, since Settings' window lies over its screen. `DisplayCenter` reads the
screens a moment after they settle and posts `BannerKind.displays` when a monitor appears (not for 15 s
after a wake). A screen without a notch gets a drawn one (`NotchMetrics.synthesizedWidth`), and at rest
only `RestLineView`, a faint line, over the invisible hover target. `DisplayProfile` also knows the
notch-less MacBook panels (13.3-inch Air/Pro M1–M2, MacBook Neo), so the open island keeps its size.

## Glass

One material, defined in `IslandGlass`, taken from the CAD app: smoked clear glass
(`.clear.tint(.black.opacity(0.5))`), `.interactive()` under controls, accent-tinted
for active controls, fully clear for the sliding selection thumb. The panel is
pinned to `darkAqua`. The glass exists only while something is visible and extends
above the window top (clipped) so its top edge never draws a rim against the bezel.

The island is drawn on a canvas the size of its window, which changes only when the
window is re-staged. A transition animates the drawn outline (`IslandSurface`, an
animatable modifier that is also the insertion/removal transition), never a frame, and
the content inside keeps its size and place, so a morph neither re-lays it out nor
re-renders it. The surface glass is the island's body as a system rounded rectangle
(`IslandGlassBody`): Liquid Glass draws that analytically, while any other path is
rasterised again for every size (~100 MB of window-server textures per open). The two
small concave shoulders beside it are filled with the glass's smoke, and the outline
clip around the container gives the exact silhouette.

## Energy

Every signal is pushed by the system; there are no repeating timers. One-shot
deadlines (banner expiry, hover dwell, timer completion) are cancellable tasks
owned by exactly one object each. The equaliser is four `CABasicAnimation`s on the
render server, and so is the Now Playing progress line (`PlayedLine`, one linear
animation at 2 fps); the running times tick once a second, only while on screen.
Island springs end once they are visually settled (`LeanSpring`), and state set as a
view appears inside an open never rides its spring (`withoutAnimation`). Settings'
looping animation picture is Core Animation, and the widget studio's live preview has
a view graph of its own (`IsolatedHosting`), so neither updates all of Settings.

Work nobody waits on within the frame (Settings built ahead, a close's teardown) runs with the main
thread at background quality of service, on the efficiency cores (`MainThrift`). That is safe only
on a Mac with room for it: with the cores or the memory taken, a lowered thread gets almost no
processor, and the island — on the same thread — stands still. So nothing is lowered while the Mac
is busy or short of memory (`SystemLoad`: the load average past 90 % of the cores, or macOS's memory
warning), and a thread of its own watches every lowered stretch (`ThriftWatch`): it reads the main
thread's CPU time every 30 ms and, when the thread is starved or blocked — or, for work nobody is at
the Mac for, when the pointer reaches the notch or a key the island answers is pressed — gives it an
override to user-interactive at once and keeps anything from being lowered for a while. The main
thread cannot do that for itself: whatever would raise it runs on the thread that is not running.
Settings is not built ahead while macOS is short of memory or was lately — five minutes after one
warning, doubled for each other one in six hours, an hour at most (`SettingsWindow.isMemoryTight`);
on a Mac that is only busy it is, at the thread's own priority.

SwiftUI draws the island's content as one flat list of layers, an item each. Where a change is only
"these items fade, those glide in" — the panel's page switch, the content's swap between a pill, a
banner and the panel where it is a plain cross-fade — SwiftUI makes the change at once and the
items' own layers carry it on the render server, on the same curves (`LeafLayerMotion`: two empty
marker views bound a piece of content's stretch of the list; `PanelPageMotion`,
`ContentSwapMotion`). The items, their order and what takes a click stay SwiftUI's. Where the
layers cannot be found, SwiftUI animates as before.

The panel's last page is kept for ten minutes after a close (`IslandContentStack.keptPage`), also at
rest: there the content stack stays in the tree, unseen (opacity 0, the rest's own hit target over
it), so an opening from an empty notch only shows the page (system page picker included) instead of
building it.

Memory macOS counts twice is counted once (`AliasTrim`, at rest, off the main thread): SwiftUI's
graph table leaves its old places mapped as it grows, and a page touched through two mappings is
charged twice. Such a place, wholly covered by another mapping of the same memory, is mapped onto
itself (the same memory, no page touched through it yet); memory mapped once is never touched.

Settings is built once and kept for as long as the app runs, in a window of its own
(`SettingsWindow`) that lies over the island's page area and is ordered in only while Settings is
open: built a few seconds after launch, unseen, on the efficiency cores (sidebar, then General, then
General drawn once in the window at no opacity). Each page has a view graph of its own
(`SettingsPageDeckView`); the pages not shown are hidden and lay nothing out (`DeferringHostingView`).
Every page but General is built when gone to and let go a minute after it is left (`unkeptPagesLinger`).
The island's SwiftUI only holds an empty anchor (`SettingsSurfaceAnchor`) that puts the window over
its place. The window is cut by the island's lower corners at rest and by the island's moving outline
while Settings closes (`IslandOutlineMotion` hands it the same keyframes). While closed, Settings'
pictures stand still: their clocks and monitors wait (`PanelTimelineView`, `whileShown`), and the
level widgets and header pictures keep their last reading (`PictureReadings`, `SettingsPresence`).
Kept anywhere else it cost the island: in the island's window every resize and key change went over
the hidden pages; moved in and out of a window, every page was laid out again.
A trackpad scroll of a Settings page moves only the clip view's layer while it lasts, and the scroll
view itself once it stops (`ScrollCoalescer`): scrolled by AppKit at every event, every hosting view
in the page was told its place changed and SwiftUI updated the whole page, hover included. The pages
are built whole for it (no lazy grids: `GalleryGrid`, `SwatchGrid`). The ends stretch and spring
back on the layer too, with AppKit's rubber-band curves (measured).

**A gallery card shows its widget at each of its sizes** (`GalleryPages`, `IslandWidgetKind.gallerySizes(on:)`: its
smallest, its own, and the steps up to 6 × 3 that fit the board; eight at most), its own to begin with. Dots under the picture say how many there are; two
fingers sideways, the arrows under the pointer or a click on a dot turn them, and Add or a drag takes the one shown. Only that
one is built; under the pointer the row it is scrolled in, with its two neighbours (all 57 rows at once took 46 MB more, this
8 MB). A scroll goes the way it set out until the fingers lift (`ScrollAxis`): down the page over a card, a few steps sideways
do not turn its picture. In these pictures a widget shows made-up content where this Mac may have none (`isWidgetSample`: a
song with its cover, a level).

## Window Anchor's stage

The live copy's stage (`StageView`, `AnchorStageLayout`) has one frame whether raised or not: the name
and Release beside the notch, the picture exactly over the real window. The pointer at the picture's
top brings a tab; dragged, it moves only the picture's layer, one way, by up to 22 pt, and the black
band left under it covers the real window's bottom edge. Clicks are sent `offset` lower to match.

## Browser playback

Commands to the system's Now Playing are checked (`AdapterCommandCheck`): a browser suspends a
background tab that has been paused for a few minutes, and the page then answers no command (play,
toggle, seek, the keyboard's play key — measured with YouTube in Safari). An unanswered command to a
browser is sent again with the browser brought forward for a moment, then the focus goes back to the
app the user was in. Play/pause from the island is always the explicit command, never a toggle. A
next or previous the page did not register falls back to the end (the page's autoplay moves on) or
the start of the video.

## Diagnostics

`notchisland://demo/state` logs the presentation, staged frame, island rect and the
island's measured position (offset from the notch centre). Transitions, stage
frames, banner changes, feature start/stop and permission changes log at
`.notice`, so `log show` finds them.

### Reports to the developer

`Features/Diagnostics/`. Off until the user turns it on in About; bug reports and feature requests
(About's two buttons) work either way.

* **What is read.** `DiagnosticsProbes` (the Mac, the bundle, permissions, Spotlight against the disk,
  the log, crash/hang reports, System Information), `BatteryProbe` (the gauge, the top energy users,
  power assertions), `DiagnosticsAppState` (the island, screens, features, preferences, copies,
  running apps), `DiagnosticsHistory` (launches, versions, runs that did not end with a quit,
  presentations since launch).
* **Openings.** `OpeningMeter` reads the app's energy plus what the system billed to it around every
  opening (panel kept or built, Siri, Settings, closing) and every Siri search: count, median, worst
  tenth in the report, and metrics against the reference. `DiagnosticsMemory`: the heap against what
  the allocator holds, what `AliasTrim` corrected, the footprint floor's growth an hour (a leak).
* **Energy.** `EnergyMeter` reads `proc_pid_rusage` (energy in nJ, CPU, wakeups, footprint) for the
  app and its helper processes every 10 minutes while diagnostics are on; the report has averages
  since launch, the last hour, on battery and on the charger, the worst 10 minutes and a timeline.
* **The reference.** `docs/diagnostics-baseline.json` holds the developer's Mac's numbers for the
  published version (`Scripts/publish-baseline.sh`, only on a Mac with `ni2.diagnostics.reference`).
  Every copy fetches it from GitHub, with the latest release, and flags a metric past both the
  rule's minimum and its factor times the reference (`DiagnosticsMetric.Rule`; the file's `rules`
  override the defaults without a release). Two 10-minute samples in a row past it send a report at
  once, at most every 6 hours.
* **Sentry and Mixpanel** (`Features/Telemetry/`, both in the EU). `Support/telemetry.json`
  (git-ignored; keys in `Support/telemetry.example.json`) goes into Info.plist (`NITelemetry`) at
  build time; without it no reports are sent. `Telemetry` starts with the About switch (on unless
  the user turned it off; and for one delivery when the user sends by hand with it off), in one of
  two modes:
  * **Standard** (default): nothing of Sentry's runs between reports; each delivery starts the SDK
    without its crash handler, sends (the flow's last steps as breadcrumbs, typed text left out)
    and closes it. Crashes and hangs come from macOS's own records, the crash reporter's `.ips`
    and MetricKit, rebuilt as native events (`NativeCrash`: threads of instruction addresses,
    binaries by UUID and load address) that Sentry symbolicates with the uploaded dSYM. The same
    crash from both goes once (`.ips` first). At rest 0.25 wakeups/s, as before Sentry.
  * **Detailed** (About ▸ Detailed Diagnostics, off by default): the SDK runs with its crash
    handler, App Hang watcher, system breadcrumbs and the flow with what was typed; every report
    is full and goes whole to Sentry (hourly); energy readings every 2 minutes, one reading past
    the reference is an anomaly, problems checked every 15 s.
  * `notchisland://demo/crash` crashes on purpose, only on the developer's Mac
    (`ni2.diagnostics.reference`), to check a crash reaches Sentry symbolicated.
  * **Sentry** (the `sentry-cocoa` SDK, static): crashes from its crash handler, hangs from
    MetricKit's diagnostics, every likely cause (`DiagnosticsVerdict.Check`) as an issue grouped by
    its id, NotchIsland's own error lines grouped by category and wording, macOS's crash and hang
    reports as attachments, the whole report (report.txt, report.json, log.txt) for a report sent
    by hand, a crash, an anomaly or a problem, the user's flow as breadcrumbs with typed text left
    out (`TelemetryMapping.redacted`), and bug reports and requests as user feedback. A cause or
    an error line goes at most once a day per Mac. No tracing, swizzling or automatic breadcrumbs;
    the SDK's crash handler and App Hang watcher only in detailed mode (together 0.25 → 3.7 wakeups/s
    at rest).
  * **Mixpanel** (`MixpanelClient`, no SDK): "App Launched", "Update Installed", and per report a
    "Health Snapshot" (the metrics, each feature's state, the verdict's counts; no paths, nothing
    typed). Events wait in `Application Support/NotchIsland/Mixpanel/queue.json` and go with the
    report cycle (`/track`, `ip=0`), so no timer of its own.
  * Release builds write `build/NotchIsland.app.dSYM`; with `sentry-cli` and `SENTRY_AUTH_TOKEN`
    it is uploaded so Sentry symbolicates crashes.
* **Discord** (bug reports and requests, besides Sentry). `Scripts/discord-setup.py` builds the
  forums and writes `Support/diagnostics-webhooks.json`, which `Scripts/build.sh` puts in Info.plist
  (`NIDiagnosticsConfig`); bugs and requests get a post in their forum with a pointer in the Mac's
  post. A failed delivery waits in the outbox. Automatic reports no longer go there.
