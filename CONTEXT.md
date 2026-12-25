# CONTEXT.md

All the context on the app in one page. Where files live: [AGENTS.md](AGENTS.md). Why things are
as they are: [DECISIONS.md](DECISIONS.md). The details: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

## What it does

**NotchIsland** turns the MacBook's notch into a Dynamic-Island-style surface made of Liquid Glass.
On a screen without a notch (a monitor, a MacBook Air M1) it comes out of a notch's shape at the top.

- **At rest** it is exactly the notch — nothing of it covers a menu-bar item. Without a notch, a faint
  line (can be turned off) shows where it comes out.
- **Compact / banners**: music playing, timers and stopwatches, screen recording, battery and charger
  events, volume and brightness changes hug the notch.
- **Calendar**: a notice a few minutes before an event, with Join for a call (Zoom, Google Meet, Teams,
  Webex, FaceTime, …); the time left stays beside the notch until then.
- **Lock Screen** (off until turned on): the song with its controls, a timer and the battery charging, at the notch
  while the Mac is locked. Nothing else of the user's ever shows there.
- **Lyrics** (off until turned on, for each song's title, artist and length go to lrclib.net): the line being sung under the
  notch, all of them in the Lyrics widget and, where switched on, in Now Playing.
- **Permission requests** (off until turned on; Claude Code's and Codex's add hooks to their settings): when an agent works, is done, or
  waits for a permission; all of what it asks is shown, and Allow and Deny are the user's click and nothing else's. Other apps' and
  macOS's own questions waiting behind other windows, or in a notification, are told of and led to, never answered from the notch.
- **Hover to open**: rest the pointer on the notch and it grows into a panel of pages (Home, Battery,
  Shelf and the user's own) filled with **widgets** — Control Center controls, levels, Now Playing,
  Lyrics, clocks, calendar, Up Next, battery charts, System stats, Chip Temperature, Fan Control (MacBook Pro), …
- **Shelf**: drop files on the notch to keep them there.
- **Spotlight** (the Assistant): search apps, files, actions and the clipboard from the notch.
- **Settings** opens inside the island: appearance (Liquid Glass / Fade / Black), size, widgets with
  a per-widget editor (Customize), the top bar, permissions, updates, What's New.
- **Updates in place** (Settings ▸ About ▸ Update Now), keeping the user's permissions.
- **Diagnostics** (on by default; Settings ▸ About ▸ Send Diagnostics turns them off): crashes, hangs
  and errors to Sentry, hourly numbers to Mixpanel, under an anonymous id. Detailed Diagnostics is off
  by default.
- **Bug reports and feature requests**, only when the user sends one: to Sentry and Discord.

## Who it's for

- **MacBook owners with a notch** first of all, who want the notch to be useful and the Mac to feel
  like an iPhone's Dynamic Island. A notch is not required: it works on other screens too. It needs
  Apple silicon and macOS 27.
- People who care about **looks**: it must feel native — Apple's glass, concentric corners, system
  controls, nothing overflowing — and smooth: dropped frames are noticed at once.
- People on **battery**: it runs all day, so its energy use (Activity Monitor's Energy Impact) is
  watched as closely as its look.
- Distributed as a free **DMG from GitHub releases** (vdavid0814/notch-island-public); users talk to
  the developer through Discord and the in-app reports.

## How it works

- **Swift 6 + SwiftUI + AppKit**, one SwiftPM package: `NotchIsland` (executable) and `NotchIslandKit`
  (everything else); everything on the main actor unless marked `nonisolated`.
- **The window**: a borderless, non-activating `NSPanel` above the menu bar, on every Space and over
  full-screen apps. Its frame is a "stage" that grows before a transition and shrinks back after.
- **One-way data flow**: system services push into feature stores → `IslandController` resolves the
  presentation (`idle | compact | banner | expanded`) → `IslandModel` applies it → views read stores.
  The presentation carries only the *kind* of content, so a volume step never re-stages the window.
- **Energy**: no repeating timers; animations on the render server (Core Animation); Settings built
  once ahead of time in its own window and frozen while closed; deferred work on the efficiency cores.
- **System hooks**: MediaRemote (Now Playing), CoreAudio, IOKit/SMC (battery, temperature, fans via a
  privileged helper), event taps (media keys), ScreenCaptureKit, EventKit, Spotlight queries.
- **Build & ship**: `Scripts/build.sh` → `build/NotchIsland.app`; `Scripts/make-dmg.sh` →
  `NotchIsland.dmg`, signed by the one pinned certificate; release notes in README.md and in-app.
- **Testing**: Swift Testing suites + widget snapshots (`Scripts/test.sh`), `notchisland://demo/…`
  URLs to show any state, `Scripts/perf/` to measure energy and frame rate.

## Where it stands (2026-12-25)

- Latest release: **0.9.5 (61)**, from `main`.
- Open energy items: the panel's page picker is ~30 % of every notch opening; Settings' first open
  after launch, Customize and the widget studio's clicks are still costly (see docs/ENERGY-LOG.md).
