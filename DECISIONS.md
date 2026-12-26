# DECISIONS.md

Decisions that shape the code, newest first, with when they were made. Add a line when you make
or learn one; never rewrite an old one — add a newer line that replaces it.

Format: `YYYY-MM-DD hh:mm` — the decision. *Why.*

---

- **2026-11-28 20:48** — The Camera widget's picture is one `AVCaptureVideoPreviewLayer` for the app
  (`CameraCenter.previewLayer`), moved between the widget and the island's camera stages, never one
  per view; the camera runs only while a view of it is shown (`attach`/`detach`), stopping 0.4 s after
  the last one goes. *With a layer per view, the session rebuilt its capture graph at every add and
  remove, and crossing the widget's and the island's it failed: the picture stayed black (seen live).*

- **2026-11-24 11:54** — Withdraws today's liquid-card animation lines (black in place, fading with macOS's card,
  the hold and stand-in, the drop home, the pill-end flow): put back to the flow as it was, keeping only the timing
  and bug fixes (measured lifetimes, 150 ms gone, volume touches, leaving with macOS's card, sticky handover under
  the notch, hover hold only with the pointer on the card). *Asked for: set aside for now; the animation work is
  kept outside the code (`LiquidCard.swift.animated` in the session's scratchpad) if it is taken up again.*
- **2026-11-24 11:36** — Replaces the line below: nothing of macOS's card may show, ever (asked for, Nov 24). The
  liquid runs out of the notch while the cover's glass comes up at once where it lands, ahead of macOS's card; at the
  end it holds, untouched, while macOS's card fades under it (~0.3 s, measured at 60 fps with NotchIsland quit), then
  leaves on macOS's own measured curve. A 5 % white stand-in under the glass puts back the light macOS's card gives
  as it comes and goes. All of it timed on the render server. *Measured: the cover now changes ±0.1 of 255 while
  macOS's card goes under it (1.2 without the stand-in); `Task.sleep` timing held the liquid black for 0.4 s.*
- **2026-11-24 11:04** — Replaces 10:45: the liquid still runs out of the notch to macOS's card and back, but the
  cover's glass and content come and go as macOS's card does, at the same moments, over it: up from 93 % and clear
  over 0.35 s as it comes up (~0.09 s after the change), down to 90 % and clear over 0.5 s as it fades (0.53 s before
  its window goes, evenly, never ahead of macOS's), then a small drop left in the card's middle runs home. *Turned
  black in place it looked wrong (asked for); faded on macOS's own 0.4 s curve, the end of macOS's fade still showed
  alone for 0.25 s; a big drop gathering during the fade read as ours leaving first.*
- **2026-11-24 10:45** — Away from the notch the cover leaves in step with macOS's card's fade: it turns to black liquid
  in place over 0.22 s from 0.6 s before the card's window goes (as macOS's shrinks and fades under it), then runs
  home 0.12 s before, when nothing of macOS's card is left. *Run home 0.33 s before, a 30 fps screen video showed a
  faint ghost of macOS's icon and bar for 0.1 s after the cover had gone; now none.*
- **2026-11-24 10:31** — The cover over macOS's card also shows over a full-screen app (macOS's card comes up there
  too), counts macOS's card gone only after 150 ms missing (it swaps its window for 30–50 ms when its content
  changes), restarts its time on a volume touch that moves nothing (a swipe at the end of the range), and leaves
  with macOS's card rather than at the banner's own time. *Each was seen in the window list with the user: a bare
  card in Safari's full screen, the noise-control cover gone 2 s early, covers leaving 0.7–1.5 s before the card.*
- **2026-11-24 10:11** — macOS's volume card changed (368 × 150 window at level 2005, a 308 × 66 capsule with the
  output's picture and 16 segments): the island finds both window sizes, covers at 2006, draws the new card. How long
  each card stays is the median of the last seven seen, kept across launches (`SystemCardLifetimes`), from measured
  defaults (volume 1.56 s, connection 4.48, noise control 4.55). *The old 3.0 s took the cover off the connection card
  1.5 s early, and a running average let a card kept up by swipes that moved no volume (2.7–2.9 s) stretch the next.*
- **2026-11-24 09:21** — The island's content grows out of the notch as it opens (and Siri out of the panel) and
  draws back into it as it closes: additive scale, move and fade on the items' own layers, the first
  update's items only (`IslandRevealMotion`). *Faded by replacing opacity, or on layers SwiftUI swaps in
  later, it flickered; additive keeps SwiftUI's own fades. On the render server, so no frame is lost.*
- **2026-11-10 12:00** — The tour keeps the settings as it starts, not at launch, and every tour from its
  first step does (`AppModel.startTour`: after an update and About's Take the Tour); a step opened by its
  link keeps nothing. A tour the app quit in puts them back at the next launch
  (`AppSettingsStore.applyPending` reads `ni2.tour.restore`); a tour ended before it changed anything puts
  nothing back, and its copy goes. *Kept at launch, the copy waited where no tour ran (a permission
  missing) and a later tour put weeks-old settings back; quitting in the tour left the island empty; Take
  the Tour emptied the island with nothing kept.*
- **2026-11-07 18:10** — In the tour, Now Playing's title and artist are as wide as its progress line
  (179), and a step with an outline has an It Fits button, the part left as the user put it. *The user could
  not get a button to count as on its outline; a hand does not hit a point or two on a small part.*
- **2026-11-07 18:00** — The tour's Largest step counts the size the text comes to, not the number
  stored. *A box too low for more leaves the slider at its top, which stores nothing: the step stood
  at 15 pt and never went on (the user saw it).*
- **2026-11-07 17:30** — The tour's last steps take Now Playing, Timer and Screen Recording (System
  is as it comes) from as they come to the
  developer's version by hand in Customize, every change a step of its own and nothing set for the user
  (`TourBlueprint.look`; a step's link sets the steps before it, only to try it). A part to move or size
  has its place outlined in the editor. *Asked for: nothing left out, no presets, after the rest of the
  tour.* Left out as nothing shows: the cover's own place (To Edges decides it), lines set under Auto
  lines, a colour kept for a plate or a symbol at Auto.
- **2026-11-03 16:00** — A user from before (diagnostics' first launch or a Home board already stored)
  who has not had this version of the tour (`SettingsTour.version`, `ni2.tour.version`) gets it at the
  next launch, in What's New's place: every setting is saved first as "Before the Tour" and opened again
  once the tour ends (last step, End Tour or Settings closed), the app restarting with it. A new user
  gets neither. The tour's two keys are no settings, so putting the backup back keeps the tour had.
  *Asked for: the tour rebuilds the island, and someone updating should end up with their own again.*
  Raise `SettingsTour.version` when the tour changes and users should see it again.
- **2026-11-03 15:45** — The tour's dim cuts its parts out as one even-odd path. *As a shape each in an
  overlay, with several parts a hole was drawn lower down (a band of Top Bar's list left clear).* No view
  of the focus layer but its host may take a hit: an extra holder view under the host swallowed the
  clicks the host lets through, and Settings' buttons stopped working.
- **2026-11-03 14:45** — The tour's island step shows its panel even when the island's board has not
  drawn the widget's anchors (after 1.2 s, without the ring; the island then takes the clicks), and a
  switch by the widget's own title counts too. *A tester's run got no panel at all and was stuck until
  the widget's own title was clicked; it could not be reproduced here.*
- **2026-11-03 14:25** — The colour mixer's recent colours are one row under the hex code (in a narrow
  panel still under the basic colours); the spectrum keeps its size. *As a grid under the basic colours
  they made Button Colour's box scroll.*
- **2026-11-03 14:05** — That light blur is the system's within-window blur turned down (its
  backdrop's Gaussian alone, radius 1, sampled at full pixels instead of an eighth), masked off the part;
  replaces 13:40's masked variable blur. *That one softened the part too (the user saw it); a filter of
  the app's own and a layer's background filters were not drawn by the window server at all.*
- **2026-11-03 13:40** — A hands-on tour step blurs Settings a little round its part (a masked
  variable blur, the part left clear to click), not only dims it. *Asked for; the part must stay sharp
  and live, so a whole-layer blur would not do.*
- **2026-11-03 13:20** — The tour's Usage and Energy step runs on the island itself: Settings closes,
  the island opens on the tour's page and stays, the screen round it is blurred by a panel's material
  (masked off the island with a soft edge), and the island blurs itself less, by its own views,
  Usage by App excepted. *The user wanted the screen blurred and the island less so; the material's mask
  only mixes the blur with the sharp screen, which read as a haze, not as a lighter blur.*
- **2026-11-03 13:20** — The tour no longer changes Settings' page itself: it rings the page's row and
  waits for the click (a step's link still opens the page). *The user wanted that part done by hand too.*
- **2026-11-03 13:20** — A step opened by its link (`notchisland://tour/…`) is set up to be done
  (what it asks for undone first) instead of passed over as done already. *For trying any one step.*
- **2026-11-02 23:25** — Size's Reset Size puts the page back at the size every page shares (its own
  size taken away), not at what Size mode found when it was opened. *That was the size last used, so a
  page made too tall stayed too tall.*
- **2026-11-02 23:25** — Top Bar mode shows a page at the shared size: the page shown if it has it, else
  the first that does, else the shelf, else a blank page (`WidgetStudio.showsBlankPage`); leaving the
  mode shows the page from before. *A taller page pushed Top Bar's cards below the window: editing the
  bar should never need scrolling.*
- **2026-11-02 22:40** — The tour ends only by its End Tour button (Settings' corner) or its last step: a
  click beside a step's part just nudges the part, and a card dragged and let go counts as its Add.
  *Testers ended the tour by mistake with a stray click while dragging widgets.*
- **2026-11-02 10:40** — Usage by App's sweeps run on the charger too (replaces 10-13 15:18's "no timer
  on the charger"): every 5 min from launch, each sweep's joules kept by day for Energy by App (its
  title, a glass button, switches; `WidgetConfig.energy`). A day's percents are scaled down to Daily
  Usage's figure when more were counted. `AppEnergyRecorder.defaultURL` is nil outside the `.app`.
  *BatteryTests started a `BatteryCenter` whose recorder wrote the user's real file: the tests' made-up
  drops went to Claude Code, which ran them (Nov 1: 34 points counted for 10 used). ~12 ms a sweep.*
- **2026-11-01 21:00** — A new track's title (Live Activities ▸ New Track) is a banner nobody asked
  for: it buries no other notice, shows only for a title other than the last one played (no pause,
  resume or gap between tracks), not for what already plays at launch, and waits up to 0.8 s for the
  cover so it shows in the cover's colour. Its glide is one Core Animation move on a pre-drawn title.
  Listen Again keeps only Music's last song (on disk, cover decoded only when shown) and opens Music at
  it by Apple Event without playing it (asked for): Music's current track, else the library by title
  and artist, else Music's search for it.
  *Asked for; the energy rules: no SwiftUI frames for motion, nothing decoded unseen.*
- **2026-11-01 19:00** — The island's screen is the user's choice (Live Activities ▸ Displays: Automatic,
  MacBook or a monitor, kept by vendor-model-serial since display ids change at every plug-in); a choice
  that cannot be met falls back, never hides the island. A monitor plugged in beside another screen
  brings a notice with the screens as the island's choice bar (1–30 s, off in Settings); none for 15 s
  after a wake. A screen picked while Settings is open is moved to once it closes. On a screen without
  a notch the island at rest is a faint grey line, not nothing. *Asked for: MacBook + monitor use, and
  the M1 Air / MacBook Neo, which have no notch.*
- **2026-11-01 19:40** — Settings' page scroll views use `.scrollIndicators(.never)`, not `.hidden`: with a
  mouse connected macOS's always-on scroller came back beside the edge scroller (two bars). The panel
  kept at rest draws no surface at all (`isHiddenAtRest`): the opacity round it did not reach the glass
  container's black, a black notch on a monitor. *Both seen by the user on an external display.*
- **2026-11-01 19:15** — On a screen without a notch the island opens and closes with the same move out
  of the notch's shape and back into it, fading in over the first 40 % of the way out and out over
  the last 40 % of the way in (`IslandOutlineMotion`, on the render server with the outline), so no
  black notch is left where there is none. *Asked for: a sliver-shaped rest outline was rejected.*
- **2026-11-01 19:30** — The rest line is the island window's own view (`IslandStageView.showRestLine`), over
  the content and outside the outline's mask: shown as a close begins and kept through it, faded as an
  open begins. *Inside SwiftUI it faded with the island and flashed back when the mask went (asked for).*
- **2026-11-01 19:40** — Live Activities ▸ Screens Without a Notch opens on a drawn picture (`RestLinePicture`):
  a monitor's top with the line as the sliders have it, drafts included, like Now Playing's width
  picture. *Asked for; a photograph could not follow the sliders.*
- **2026-11-01 19:50** — A Settings section headed by a feature's switch reads: the switch, its picture,
  then its options; while the switch is off the options fold up out of sight (`settingsFolded`, an
  animated `SettingsFold` layout on `StudioStageSpring.unfold`, the Size room's spring) and the picture
  stays. A choice drawn as pictures (volume style, anchor size) stays, dimmed. *Asked for, on General,
  Live Activities and Spotlight.*
- **2026-11-01 18:00** — Storage shows System Data's places outside the home folder: Time Machine's
  snapshots (counted; deleted in Disk Utility, which it opens: their size is not readable), Simulator
  runtimes, macOS downloads, temporary files, swap, system logs, iPhone updates, purgeable space, and with
  Full Disk Access apps' containers over 1 GB (Docker's and virtual machines' disks). macOS's own are shown,
  never cleared. *Asked: a Mac with hundreds of GB of System Data nobody could delete.* What's New from
  Settings comes in only once the panel is shown. *With Settings kept (battery, or in use), the step came
  a moment before the panel showed, the fade was left at its start and the page stayed empty.*

- **2026-11-01 14:05** — Storage measures four places at once (one lane per efficiency core, at most four),
  folders read in bulk (`getattrlistbulk`). *54 s → 18 s for 8.9 → 9.4 J (asked: quicker loading); the
  bulk read alone gave 6 %.* Its overview lists as many places as the box holds, then "Everything else".

- **2026-11-01 12:10** — About's Storage page (the drive beside ⓘ) clears only to the Trash, the Trash
  itself excepted, and asks on the card, not in a dialog. `com.apple.…` folders are never opened.
  *Reading Caches' Apple Music folder brought up a media-library prompt; Messages' leftovers and the Trash need Full Disk Access.*
  Every card says Safe to delete / You'd notice / Leave alone and its Storage row (System Data…). A page's
  scroll content is at least the room's height (`SettingsFormScroll`). *What About opens below a short page's
  end took no clicks: clicks reach only the scroll view's content.*
  Only About's page fills its room (every page switch paid the extra pass). The info pages' frame is
  rounded as the room's foot and their cards concentric inside it (8 pt gap, as the sidebar's). While
  Storage measures, "Loading" and a green line round the notch show it (`StorageLoadingBand`, a host
  that takes no clicks). Your own files are measured only with Full Disk Access: without it macOS asks per folder.
  Storage walks with `fts` in one background task nobody awaits, and keeps a report 10 minutes. *An awaited
  task is lifted to its awaiter's priority: the walk went to the performance cores (68 J → 10 J, ENERGY-LOG).*
- **2026-11-01 (later)** — What's New opens on its highlights (`WhatsNewHighlights`): seven tiles of
  pictures drawn from the release's true numbers and its cards' symbols, round the title, with More Details
  leading to the cards by topic and a back button returning. A topic may have up to 15 cards, the 16th only
  "And many more…" (4×4). *Asked for: a home screen in the look of a bento of pictures, and 15 + 1.*
- **2026-11-01 01:30** — The `whats-new` skill is used at every commit and push, enforced by the hook
  `Scripts/release-guard.py` (it brings the skill up and refuses when the versions disagree). *Asked for:
  in no situation left out.* 0.8.8's Performance and most of its Fixes keep 0.8.7's, compared with 0.8.6:
  it went out a day before, and nothing new was measured.
- **2026-11-01 01:10** — The header menus' lists (Open Notch Styles, Open App Settings) lie over the page,
  not in its header (`HeaderMenuBox`). *The header became the page's bar (`safeAreaBar`), and what stood
  out of it drew but took no clicks: Open and Delete did nothing.* What's New has 4–12 cards a topic, in
  full rows (2×2, 3×2, 4×2, 3×3, 4×3), its window as high as the rows, unfolding on Size's spring. *Asked for.*
- **2026-11-01 00:40** — General has Save App Settings and Open App Settings, placed and drawn as Widgets'
  notch style buttons. A save keeps every `ni2.` choice (boards and top bar too); saved lists, the shelf,
  records and diagnostics stay out. Opening restarts the app and applies them first thing at launch
  (`AppSettingsStore.applyPending`): every part reads its settings as it starts, and reloading each live
  would be easy to get wrong. What was set before is kept in the list. *Asked for.*
- **2026-11-01 00:10** — No outline round widget texts any more (`ClearTextEdge` removed): grey texts and
  own-colour texts are drawn plainly on every surface. Replaces 2026-10-14 17:50. *Asked for.* The grey
  bars' edge in Light Mode stays: it is on bars, not text.
- **2026-10-31 23:50** — What's New from About stays the island's own window under the notch: Settings
  changes into it, its cards coming in as How NotchIsland Works's do, and two fingers go between the
  two (`AppModel.openWhatsNewFromSettings`). Opened after an update, it has no gesture. *Asked for.*
- **2026-10-31 03:00** — What's New has the look and voice of How NotchIsland Works (`InfoPageShell`,
  `InfoCardGrid`): big numbers, then a short card per change, by topic. On the island's own surface, 0.8 of Settings' width and as high as its rows (no gap below), tabs as on GitHub (Features,
  Performance, Fixes, Good to Know), full rows of three. Every release writes it with the `whats-new` skill. *Asked for: the info page's build, style and wording were liked.*
- **2026-10-31 02:20** — The anchored window's raise tab comes only after 0.2 s on the window's very top
  edge (2 pt) beside the notch, see-through, and says "Move window up"/"Move window down". *Asked for:
  a zone over the whole title bar brought it up at every pass, and white stood out.*
- **2026-10-31 02:00** — Now Playing's picture in Live Activities follows the Width slider: drawn in
  the pill's real sizes (`NowPlayingPicture`), not a photograph. *Asked for; a photograph cannot change
  width, the one exception to the photographed pictures, as Spotlight's pictures are.*
- **2026-10-31 01:30** — How NotchIsland Works changes topic only from its bar; two fingers sideways
  are Settings' back and forward there too, and the page is a place of its own in that history
  (`SettingsPlace.showsInfo`). The App Gallery has Recent and Apps titles, Recent in the middle. *Asked for.*
- **2026-10-31 21:30** — Settings cut down, values kept: the switches taken out (Spotlight's Opening,
  Suggestions, Files, Actions; drag to the notch; up to the top) keep what each user had saved. Named
  Spotlight sizes became sliders, a saved name becoming its value. *Asked for; nobody's Mac should
  change by itself because a row is gone.*
- **2026-10-31 21:30** — The anchored window's name and Release are always beside the notch; a tab at
  the window's top, shown by the pointer, raises the picture by the old bar's 22 pt and drags back down
  (`ni2.anchor.raised`). A saved "under the window" is not carried over. *Asked for; without the way
  back down the raise could not be undone.*
- **2026-10-31 21:30** — The Now Playing width slider moves each ear by −10…+20 % of its own width
  (34–46 pt on a 32 pt notch), not of the whole pill: 10 % of the pill would put the cover on the notch.
  The cover and bars keep their size. *The request's "10 % in, 20 % out" read so; to change: `nowPlayingWidthRange`.*
- **2026-10-31 21:30** — Update checks are fixed at twice a day, the old setting removed. *Asked for.*
- **2026-10-31 00:40** — Replace macOS Spotlight on: the app list, every icon and the read lists stay
  in memory until the app quits (the lists are read again at an opening over 30 min after the last);
  off: all of it goes, the disk apps and Siri's pictures too; on again: read ahead again. *Asked for.*
- **2026-10-30 23:40** — Of Settings only General is built ahead and kept; every other page, Widgets
  too, is built when the user goes to it and let go a minute after they leave it, also with Settings
  open (`unkeptPagesLinger`). *Asked for; replaces the 30 s after closing and the kept Widgets.*
- **2026-10-30 23:40** — A reopen with Siri AI in front counts only from Finder, the Dock or
  Spotlight. *The sender check never matched: every reopen's sender read "unknown" (helpers and gone
  processes are no `NSRunningApplication`), so Siri AI's reopens opened Settings on a tester's Mac.*
- **2026-10-15 20:45** — Settings opened without a page (the gear, the menu, `settings`) opens on
  General, not on the page it was closed on; links to a page still go there. *Asked for.*
- **2026-10-15 19:30** — Window Anchor's live copy runs at the screen's rate (60 at least) and stays
  on every space, over full-screen apps too; there its app is not brought forward by a click. A frame
  the same as the shown one (the whole frame compared) is left out. Over a full-screen app, while
  only unchanged frames come, the stream is asked for 10 a second, the full rate at the first change.
  *Asked for. The real window cannot join a full-screen space (SIP blocks the private calls), only
  our copy can. The copy fed itself through the window server (60 frames a second of a still
  window): 2.0 mW at rest instead of ~33. A window on another space is sent 60 a second, changed or
  not: 80.7 → 36.7 mW with the quiet rate, its first change still on screen in ~16 ms.*
- **2026-10-15 18:40** — With "Replace macOS Spotlight" off, nothing of Siri is read ahead or kept:
  the app list, the gallery's icons and the lists go 10 s after Siri closes, and at once when the
  setting is turned off. *Asked for: Siri is not opened then (34 → 26 MB after a use, 23 → 18 MB
  after launch); an opening costs more (~0.4–0.5 J).*
- **2026-10-15 17:05** — About, Spotlight and Live Activities are built only when the user goes to
  them in Settings, and let go once Settings has closed; General and Widgets are built ahead and
  kept (`IslandSettingsPane.isKept`). *Asked for, to get under 150 MB at rest (186 → 136–141 MB);
  going to those pages costs ~1 J more than when they were kept.* They stay 30 s after Settings
  closes (`unkeptPagesLinger`): closed to look at the island and opened again, they are there at once.
- **2026-10-15 04:20** — The report's energy, CPU and wakeups set against the reference (and sent
  as `metric_powerMW`, `metric_recentPowerMW`, `metric_cpuPercent`, `metric_wakeupsPerSecond`) are
  the stretches at rest: no change of the island in them, no report collected. The report still
  shows since launch and the last hour as they were. *Measured since launch, every report of a Mac
  in use read as tens of times the idle reference (Sentry NOTCHISLAND-10/Z/V/12 on both Macs).*
- **2026-10-15 03:30** — Siri AI is read only inside its conversation view (`innerChatSessionView`,
  found once, kept while it answers to its identifier), and the clipboard is looked at every thirty
  seconds once nobody has typed or clicked for ten minutes (the list looks again as it shows).
  *A whole-window walk was ~900 Accessibility calls every 300 ms during an answer; at rest the look
  was the app's only wake-up (rest −17 % against 0.8.6). Skipping file searches narrower than an
  empty one was measured and dropped: no difference.*
- **2026-10-14 21:40** — No message to another process waits on the main thread: Siri AI's
  Accessibility walks (`SiriHandoff`, `@concurrent`, 1 s per read) and the pasteboard's change count
  (`PasteboardWatch`, a queue of its own) moved off it. Settings is built ahead only after a calm
  that doubles with each memory warning in six hours (5 min → 1 h). Diagnostics leave out readings
  taken while the island was in use, and what was said to Siri AI is no app search.
  *A tester's Mac (October 13–14): App Hangs in `SiriHandoff.submit` and `ClipboardHistory.check`;
  Settings built and given up three times (~5 J each); "unusual behaviour" for clicking Settings.*
- **2026-10-14 17:50** — On Liquid Glass, grey widget texts and own-colour texts low in contrast with
  the glass (WCAG < 4.5) get a 100 % black/white 0.5-pt sharp edge (`ClearTextEdge`), drawn by the
  text itself (`ClearTextEdgeRenderer`: offset glyphs in one layer, the glyphs cut out of it). *Eight
  view copies per text made the island lag, and showed through see-through grey (heavy black letters).*
  The page picker is made anew when a page's symbol changes (`PickerLook`), as when its colour does.
- **2026-10-14 17:20** — The macOS default wallpaper's resting frame ships with the app
  (`Support/Wallpapers`, 1800 px, dark and light) and is the previews' desktop where the video is not
  downloaded (`WallpaperSource.systemDefault`; `NI_WALLPAPER=bundled` to see it). *The system's own
  preview, the fallback before, is 214 × 130 px: blurred and pixelated on the widget studio's stage
  (a tester's M5 MacBook Pro).*
- **2026-10-14 17:10** — System grows into Fan Control's graph and dials (asked for): from two rows and
  150 pt of room (timer size) its loads are a graph made on Fan Control's code (`LoadGraph` on
  `FanGraphLayers`, reach 10 s–10 min on the timer's ruler, percentages as the battery chart's) and,
  switched on, `ReadingDial`s (memory in GB, two decimals); GPU is IOKit's "Device Utilization %",
  read only while shown. Dial/graph texts and lines follow the colour scheme (black in Light Mode).
  *One graph code for both widgets; widgets saved before (version < 5) get the graph switched on.*
- **2026-10-14 16:20** — Siri's answer is shown as Siri lays it out (`SiriReplyReader` → `SiriBlock`s →
  `SiriAnswerView`): paragraphs with its semibold runs and links (tapped: pressed in Siri AI), source
  chips, file/app cards with Siri's own icons (opened by name through the file search), a photo grid,
  a message card, its buttons. The answer room is as tall as the answer (measured, 8-pt steps) up to
  55 % of the screen. *Siri AI hands over no pictures but icons through Accessibility: a picture of a
  thing is Wikipedia's for its title (only the title is sent), a photo is found in the library by the
  minute Siri reads out (Photos permission asked from the answer).*
- **2026-10-14 15:35** — "Use Siri AI" asks the system's Siri AI unseen and shows its answer in the
  island (`SiriHandoff`): all through Accessibility with Siri AI hidden and never in front — its
  window's New Conversation button, the question set into the Ask Siri field and read back,
  `AXConfirm`, the prompt seen in the conversation (else once more), the reply read as it comes;
  Siri's buttons mirrored in the island and pressed in Siri AI. *Dropped on the way: `siri://` and
  `spotlight://` carry no question; the Spotlight bar takes no synthetic keys; typing into Siri AI's
  window needed it in front — AppKit then pulled its window on screen however far it was moved, and
  handed the front to another app. Reopens NotchIsland gets during a handoff are ignored.*
- **2026-10-14 14:05** — Two fingers sideways are back/forward: in Siri out of a suggestion and into
  the last one (`swipeBack`/`swipeForward`), in Settings a browser-like history of page + Customize
  (`SettingsHistory`); not where something under the fingers scrolls sideways. *Asked for.*
- **2026-10-14 14:00** — Memory macOS counts twice is counted once (`AliasTrim`: a place wholly
  covered by another kept mapping of the same memory is mapped onto itself); memory mapped once
  is never touched that way. *The same call takes singly mapped memory out of Activity Monitor's
  number while it stays in RAM: a number that lies.*
- **2026-10-14 14:00** — The closed panel is kept at rest too, for ten minutes (the content stack
  stays, unseen). *Taken away at rest, every opening from an empty notch built the panel and its
  page picker again: 50 → 15 mJ an opening; a banner costs ~4 mJ more, ~6 MB.*
- **2026-10-14 14:00** — Siri's file search is stoppable: gathered in steps and stopped when the
  user types on. *A synchronous Spotlight query for one letter ran ~460 ms in Spotlight's daemons,
  ~1 J billed to the app, for rows nobody saw.*
- **2026-10-14 14:00** — Openings' energy (own + billed) is part of every diagnostics report.
  *The user judges the app by Activity Monitor's spikes at an opening, not by its average.*
- **2026-10-13 22:42** — Released as 0.8.5.4.
- **2026-10-13 21:40** — Siri's field, list and gallery stay SwiftUI's animation. Tried again on the
  render server (the outline's mask with the glass body's own layers given the outline's frames):
  the glass went and the content sat wrong; the fade style's black is drawn for the held outline
  besides. *Not the same picture, so not shipped (`refs/backup/siri-glass-experiment`).*
- **2026-10-13 21:30** — The content's swap on the island (pill, banner, panel) is faded by the render
  server where it is a plain cross-fade (on battery, Low Power Mode, into Siri): SwiftUI swaps at
  once and keeps what leaves, unseen, until its layers have faded (`IslandModel.contentSwap`,
  `ContentSwapMotion`). On the charger the blur-replace stays SwiftUI's. *Half the main thread's
  turns of an opening and closing; the energy about the same (174.8 against 178.0 mJ a cycle).*
- **2026-10-13 20:40** — The panel's page switch runs on the items' own layers (`PanelPageMotion`):
  held as they were until the shown page has drawn itself, then all started together, late items
  joining in step. SwiftUI makes the change at once (`IslandModel.show`). *83–98 → 37 ms of main
  thread a switch, 187 → 156 mJ for two; SwiftUI's own animation had waited for the page the same way.*
- **2026-10-13 19:30** — Nothing is moved to background quality of service on a busy Mac
  (`MainThrift.canLower`: `SystemLoad`), and every lowered stretch is watched from another thread
  (`ThriftWatch`): starved, blocked, met by the pointer or by a key, the main thread gets its
  priority back at once. Settings' first preparation step builds the shell and sidebar only; it is
  not built ahead while memory is tight, and is built at the thread's own priority on a Mac that is
  only busy. *16 hang reports from one Mac (builds on every core, 150–390 MB free): a lowered turn
  of 0.1 s took 2 s and more; reproduced with ten cores taken — the main thread stood for 28 s.*
- **2026-10-13 18:30** — Released as 0.8.5.3.
- **2026-10-13 18:20** — Settings ▸ Widgets ▸ Size sets the page it shows (`Preferences.pageSizes`: its cells
  and its ready-made size); Apply to All Pages makes it every page's; General's Size when Open is every
  page's. The island is at the size of the page it shows. *The user: one page sized, not all.*
- **2026-10-13 17:50** — Fan Control's animations on the render server: the dials as layers (`RingLayers`),
  the graph drawn once a reading and glided 0.35 s (soft) by Core Animation (`FanGraphLayerView`).
  SwiftUI per-frame animation on the island cost 300–600 ms of main thread per 0.8 s (debug build).
  *The user picked the short glide over a continuous slide (window server 250 → 156 mW).*
- **2026-10-13 17:20** — Fan Control has no pointer read-out (removed after it lagged on the island:
  SwiftUI state per move came in bursts; an NSTrackingArea of the widget's own got no moves, as the
  panel takes no mouse-moved events). *The user asked to take it out.*
- **2026-10-13 16:00** — Fan Control redesigned from the proposal the user chose: one graph (heat line,
  the fans as strokes whose spacing is the speed, `FanRhythm`), colours by reading green → yellow → red,
  a dotted line at the lowest temperature, words on the dials, Manual the button back to automatic;
  reach 10 s–10 min on the timer's ruler (minutes and seconds, haptics), seconds below 10 only once a
  minute is set. The speed graph went (its looks are left out of saved widgets).
- **2026-10-13 15:50** — Usage by App counts percent of the battery, not energy shares (replaces 15:18's
  shares): each percent the battery drops goes to the apps by the energy they used since the drop
  before (a sweep at each drop, plus every 5 min between), so a day's rows add up to Daily Usage's
  figure; what no app was measured for is a "Not measured" row. Calendar days, from midnight.
  *The user: the apps must add up to what the day really used.*
- **2026-10-13 15:43** — Battery Chart's hours (replaces 15:33's "23"): 00, 06, 12, 18, 24, each centred on its
  line, the plot inset by half an hour's text on each side for the ends; every other one, or the ends
  alone, where they would touch. *The user: evenly spaced, so the bars show to the hour when it ran down.*
- **2026-10-13 15:33** — Battery Chart writes its percentages at every size (was only 220 pt wide and 60 pt tall
  and up); the plot narrows for them, a low chart writes only 0 and 100 %. The hours too, at every size, the last one
  (23) at the axis's end; a chart a row tall writes both at 8 pt. *The user: they must stay.*
- **2026-10-13 15:18** — Usage by App (`appUsage`, the iPhone's Battery Usage by App): every user process's
  energy counter (`proc_pid_rusage`) read every 5 min on a background queue, only while on battery
  (no timer on the charger), attributed to the responsible app's outermost `.app`; macOS's own parts
  as one "macOS" row. An exception to "no repeating timers": nothing pushes per-process energy.
  *~12 ms of CPU a sweep; root's processes (WindowServer, kernel) cannot be read without the helper.*
- **2026-10-13 12:50** — Released as 0.8.5.2. Since Light Mode's approval: Dark Mode's clearest
  glass is 20 % black, growing to 40 % along the slider; the notch-height pill is solid black on
  Liquid Glass in both Modes (its black fading in while the island closes); each Mode has its own
  automatic widget background (Light #B5B5B5 50 %, Dark black 40 %), announced in Settings ▸
  Widgets with Revert Changes; Settings' after-launch preparation waits while the Mac is busy or
  short of memory (`SystemLoad`). *A user's Mac stuttered after an update under heavy load.*
- **2026-10-13 11:54** — Light Mode on Liquid Glass approved as it is (replaces 10:30 and 09:40 for Light
  Mode): the island and its content in the light appearance (black texts and symbols); the system's
  clear glass with white frost growing evenly along the Liquid Glass slider, 30 % → 55 %, and the
  system's frosted glass with 55 % white at its very end; a thin black edge round the island and
  the volume/AirPods card (35 %, 0.5 pt); grey chart bars edged in 60 % black; sliders black on a
  15 % black track; the battery with a black edge, nub and number; the page picker on 30 % white
  with 5 % frost. Every widget gets Colour #B5B5B5 at 50 % as Light Mode on Liquid Glass begins
  (whatever it had), kept over the whole slider, given back on leaving; the user's changes meanwhile
  stay until then. *Tuned with the user step by step on October 13; Dark Mode is next.*
- **2026-10-13 10:30** — The clearest Liquid Glass has 10 % white frost in the glass and 10 % black
  under it. Light Mode's automatic black widget background follows the slider: on only while the
  glass is clear. Only the user's own background edits opt a widget out; a board put back whole
  (⌘Z, a notch style) no longer does. *Asked for; the Home widgets had been opted out that way.*
- **2026-10-13 09:40** — Liquid Glass follows the system's Liquid Glass slider as the system's
  own glass does ("C4", picked from 17 photographed variants): clear glass with its white veil
  taken out below ¼ of the slider, the frosted `.regular` glass from ¼, with 40 % black in it past
  ¾. The same in Light and Dark Mode; the old 20 % Light Mode black and the 0–50 % black under the
  glass are gone. *The user liked it best of the variants; tuning continues from here.*
- **2026-10-13 06:59** — On the charger Settings stays built while the Mac is in use, and is freed
  2 min into lock/display sleep or on memory pressure (no timer-based give-up while in use).
  *Reopening a given-up Settings spiked Activity Monitor to ~3900; memory still comes back when away.*
- **2026-10-13 02:09** — Settings' ahead-of-time build (frames, wallpapers) stays on the efficiency
  cores. *Work nobody waits on must not show up in Activity Monitor.*
- **2026-10-12 04:15** — Tests never change the real output volume; volume banners go through
  `notchisland://demo/…`. *A test made the user's music loud.*
- **2026-10-11 18:58** — Fan Control: a speed set by hand is held until the user gives it back;
  only the chip at 105 °C hands the fans back to macOS automatically. Fans may go down to 0 rpm.
  *95 °C was reachable under normal heavy load and undid the user's setting.*
- **2026-10-11 17:48** — Memory on the charger, energy on battery: Settings kept built only on
  battery (27 MB at rest on the charger instead of ~220). *Superseded on the charger by 10-13 06:59.*
- **2026-10-11 14:51** — Island pictures in Settings are real photographs of the island
  (`Scripts/settings-pictures.sh`), never drawings; Settings pages stay one column.
  *Drawn versions were rejected three times — proportions, corners and glass never matched.*
- **2026-10-11 14:51** — Liquid Glass is plain clear glass (no tint, white veil cancelled) and
  follows System Settings ▸ Appearance ▸ Liquid Glass. Fade's glass stays as it was.
  *Its slider-following replaced by 10-13 09:40.*
- **2026-10-11 12:26** — The scroll pacer was removed. Energy savings must come from less work per
  frame or moving motion to the render server, never from fewer updates.
  *It halved the ruler to 30–40 fps; the user noticed within minutes.*
- **2026-10-10 12:04** — `make-dmg.sh` refuses a release without the Sentry, Mixpanel and Discord
  addresses. *0.8.2 shipped without them: no reports from any 0.8.2 install.*
- **2026-10-05 19:07** — Widgets rebuilt from scratch on a few bases (button, slider, label, live
  number, composite, chart); every other kind comes back on top of those. New widget kinds are
  added after the base ones in `IslandWidgetKind`. *The user wants to design the basic elements
  first. Order matters: snapshots drawn earlier shift later ones by 1/255.*
- **2026-10-03 11:55** — Deferred main-thread work runs from a run-loop timer at background QoS,
  not `Task {}`. *A Task brings its own priority onto the P cores; Settings prep 5.0 → 2.35 J.*
- **2026-10-03 00:07** — Every release is signed by one certificate, pinned in
  `Support/release-requirement.txt`; the in-app updater installs only a download that satisfies it.
  *Releases signed by two different certificates made users lose Accessibility and Input Monitoring.*
- **2026-10-02 03:28** — Settings is built once after launch and kept in a window of its own, each
  page its own hosting view; kept hosting views are never moved to another superview.
  *Laying the pages out was ~1.2 s per open; inside the island's window every resize went over them.*
- **Since the start** — No repeating timers: every signal is pushed by the system; one-shot deadlines
  are cancellable and owned by one object. The `NSHostingView` is never the panel's content view, and
  the panel refuses any frame it did not stage. *Both came from a live crash; see ARCHITECTURE.md.*
- Dec 1: "…" only on a button that asks something more (a confirmation, a file picker, macOS's prompt) and the menu bar's Settings…; a button that opens a page or System Settings has none. A choiceBar given a width is framed by SwiftUI at the probe's measured width (AppKit's invalidation alone was ignored at a page's first opening).
- Dec 1: Clear in Dark Mode is Control Center's look: the island's body only what is behind it blurred (`CABackdropLayer`, 3.8 pt, 8 % black, no glass), each widget on SwiftUI's private `controlCenter` glass role (set on a copy of `.regular`, checked by its description, falls back to `.regular`), 5 % black, neutral grey. Chosen over lettered backgrounds beside Control Center itself; the public `regular` glass blurred letters away, `clear` left them sharp. Fade, Black, Light Mode, Settings pictures and widget snapshots unchanged.
- Dec 1: the settings tour is a beta: it never starts by itself (the after-update start for users from before is gone), only Settings ▸ About ▸ Take the Tour, marked Beta (`BetaBadge`).
- Dec 1: Clear in Dark Mode's look is adjustable without losing the glass: the plate's strength makes the widget glass smokier or more frosted, a tinted widget's colour goes into the glass's own tint (`plateGlass`, `tintedGlass`); Settings ▸ General ▸ Background blur (`ni2.islandBlur`, 0…1, squared to 0…60 pt, default 0.25 = the tuned 3.75 pt), shown only where it applies.
- Dec 1: Background blur sits with a widget's Background settings (plate, colour, opacity), not under General: it is the whole island's, shown where it applies. Settings' Clear pictures retaken with the new look.
- Dec 1: Clear is the same in Light and Dark Mode, as Control Center is: Light Mode's white frosted glass with black content, its black edge and edged grey bars (Oct 13) are gone (`appearsLight` false); Settings' light Clear pictures retaken.
- Dec 1: Background blur also sits under General ▸ Appearance, shown while Clear is picked (the same setting as beside a widget's background).
- Dec 1: on Clear a Colour background's automatic colour is black at 15 % (`centerAutomaticColour/Opacity`), a set colour or strength stays the user's. A change of the system's icon style empties the in-memory app icon caches (Spotlight, Usage by App) and the views draw them again; until then they stayed in the old style until a relaunch.
- Dec 1: on Clear the volume, brightness and AirPods cards (banner, pill, over macOS's card, the liquid card) are drawn in Fade's look (`IslandGlassStyle.onLevelCards`).
- Dec 1: picking Clear in Settings sets its own defaults: Background blur 20 %, every Colour background back to its automatic strength (20 % on Clear).
- Dec 1: Liquid Glass's widget background (`LightGlassBackdrop`) is black at 20 % in both Modes (was a light grey at 50 % in Light, black at 40 % in Dark): it set itself over the Clear defaults at every switch. Info and What's New cards lie on the widgets' Control Center glass on Clear (`infoTileBackground`).
- Dec 1: Light Mode on Clear keeps the island's text white and grey as in Dark Mode (dark text was tried and taken back at the user's word). On Clear, Spotlight's icon tiles take the icon style's light or dark variant by the Mac's mode; Clear's light one is mid grey with a white symbol.
- Dec 1: on Clear in Light Mode, Spotlight (field, quick picks, gallery, lists, clipboard) and the shelf page are drawn in the light scheme (`lightClearText`): their text black; the widgets' and the rest of the island's text stays white and grey.
- Dec 1: Clipboard keeps pictures (≤10, PNG files named by their hash in `Clipboard Images`), files (paths) and RTF (≤400 KB) beside text; pinned copies are outside the 50 limit and expiry; the source app is the front app when the copy is seen (the island itself is never named). Pictures are read off the main thread. No new wake-ups: the pasteboard is still read only when its change count moves.
- Dec 1: the shelf makes a file of a dropped link (.webloc), picture (.png) or text (.txt) in `Shelf Files`, and deletes only those with their entry. The drop banner comes for files, links and pictures, not plain text (every text selection dragged would bring it). Quick actions write next to the first file (the shelf's folder when that one is read-only) and never overwrite.
- Dec 1: the shelf count is the lowest compact activity (`.compact(.shelf)`), under Now Playing; pointing at it opens the shelf. Timed clearing: a 10 min timer with 2 min leeway that does nothing while the shelf is empty.
- Dec 1: the shelf count in the closed notch is off by default (asked for); Spotlight's field has the system's … (View content as Grid / List) where the microphone was (dictation left out, as the system's has none there); the list gallery's chips are the App Store categories (`kMDItemAppStoreCategoryType`) in the system Apps' groups, apps without one only in the full list.
- Dec 2: Settings ▸ Widgets' stage wears Clear as the island does (asked for): `widgetsOnCenterGlass` and `islandBlurAmount` set on the stage too, so its widgets sit on Control Center's glass over the blurred body, not on plates. Gallery and offscreen pictures keep the plates.
- Dec 2: Now Playing's accent is the neutral grey on Control Center's glass too, even on a Colour background (its tile is black there): Listen Again had come out in the cover's brown.
- Dec 2: Settings ▸ Spotlight's Window picture shows the whole screen, as the App Gallery's does (asked for): the window's size reads against the desktop's.
- Dec 2: Background blur has a colour (`Preferences.islandBlurColor`, General and a widget's Background): nil is the tuned black at 8 %; a picked colour lies over the blur at 30 % (`IslandGlassStyle.blurColorOpacity`), since 8 % hardly showed a colour.
- Dec 2: General's Clear picture draws the island's body live over its photograph (`ClearBodyLive`: the bare desktop's photo blurred and coloured, cut to the photographed outline, the notch band over it), so Background blur (its slider's value while dragged) and its colour show at once; its blur is as many points in the picture as on the island (shrunk with the picture it was under a pixel). The other photographs stay as taken.
- Dec 2: System's memory is Activity Monitor's "Memory Used" as macOS 27 counts it: physical − (free − speculative) − cached files, not app + wired + compressed (0.65–0.73 GB too little on a 16 GB M5: the kernel's, compressor's and memory tags' pages sit on no queue). Its dial shows the swap in use under the value whenever there is any (`vm.swapusage`, read at every sample), yellow/red at macOS's memory-pressure warning/critical; "Memory pressure" before anything is swapped. CPU (all cores' ticks over the interval) and GPU ("Device Utilization %") already matched top and ioreg.
- Dec 2: the island's context menus (shelf, file tile, widgets, home board, Spotlight's clipboard rows) are the island's own (`islandMenu`, `IslandMenus`), not the system's: with NotchIsland in the background the system menu's highlight trailed the real pointer by a second and more (posted moves, screen recording and an active app all hid it; panels taking mouse moves did not help). The island menu reads the pointer every display frame while open (nothing runs while closed), is Liquid Glass with the panel's active-appearance override, opens at the pointer on right-click or ⌃-click, picks on click or drag-release, closes on Esc, a click elsewhere or the island closing.
- Dec 2: New Track turns Music's own song-change notification off while the island shows new titles (asked for: the song showed twice): `MusicNotifications` writes `com.apple.Music` `userWantsPlaybackNotifications` = false (Music ▸ Settings ▸ "When song changes") and keeps what Music had (`ni2.musicNotifications.saved`: true/false/unset) until the switch, the new title or Now Playing goes off, or the app quits, then puts it back. Spotify and other players' own notifications are not touched. New Track ▸ "Browser videos too" (on by default) leaves YouTube and other browser media out of the new title (`SystemPlayers.isBrowser`).
- Dec 4: New Track has two looks side by side (`TrackTitleStyle`, asked for): Title (the title alone, one line, as before) and Details (a 52 pt row, 64 pt wider each side: the whole title in the cover's colour at 15 pt, "Artist — Album" under it at 12.5 pt in white 62 %; each line glides if too long). `IslandLayout.trackTitleDetailed` sizes the banner; Settings' picture draws both.
- Dec 4: Background blur's colour lies stronger the darker it is (asked for: black hardly darkened Clear): 30 % for a light colour, rising with the square of its darkness to 60 % for black (`IslandGlassStyle.blurColorStrength`). Automatic (no colour) keeps the tuned 8 % black.
- Dec 10: Out of the notch and back the island moves as the iPhone's does (asked for, from a video of Music's): the widgets stay seen all the way and are scaled with the outline itself (width over the open width, about the top centre, frame for frame with its keyframes, `IslandRevealMotion.Track`), blurred at the notch and sharp when open; closing they shrink, blur and fade by 65 % of the way. Springs: bounce 0.28 out (overshoot drawn), 0.2 back in. All on the render server. The blur never goes over glass layers (backdrop/portal) and comes off as soon as the content is sharp: left on, the glass clicked back in after landing and the text shifted 2 px (seen frame by frame). While the island is held in its glass style the whole way (Clear stays clear).
- Dec 10: the open/close reveal blurs the widgets with the render server's own `CAFilter` gaussianBlur, not `CIGaussianBlur`: CI's cost 2–4 dropped frames in every open and close (60 fps recordings, back to back against no blur); the native one drops no more than no blur at all, or a plain Core Animation box (the recorder's own ~1 a move).
- Dec 10: Settings' preparation steps wait while the pointer moves (0.8 s still) or rests near the notch: a step is one turn the main thread cannot leave (General ~530 ms at background QoS), and a hover open in it waited for its end. Real-pointer hovers in the 30 s after launch, three seeded rounds A B: without the guard 2 of 29 not open within 1.1 s and one 146 ms late; with it all 29 within 22 ms, Settings still built (in the still moments).
- Dec 11: the open's overshoot is shown by stretching the window's content on the render server (about the island's top centre, mask and widgets drawn that much smaller), not by holding the surface at the peak: redrawn at its own size on landing, Fade's glass clicked into place (seen with a full-frame diff over a checkerboard; the earlier diff looked at the top 300 px only and missed it).
- Dec 11: Settings' preparation steps wait for 1.5 s without any input (keys, modifiers, media keys too), not only a still pointer: ⌘Space or a volume key could land in a step as well.
- Dec 11: Settings' pages join the growing island (window clipped to the moving outline, `SettingsWindow.joinFlight`) at a quarter of the growth instead of after 90 % of it: the island stood empty and black for ~0.25 s before the pages came.
- Dec 11: Spotlight's app gallery: `IslandNotchBand`'s 65 strips share one arc (`NotchBandArc`, ~75 ms of each SwiftUI-driven growth before), the gallery's grid is rehearsed unseen after launch with Siri's view, and its first opening no longer lowers the main thread (every frame of the growth took 50–80 ms on the efficiency cores).
- Dec 14: volume and brightness come out of the notch and go back into it as the panel does (asked for): open/close springs, content scaled with the outline, blurred, with the bounce (`IslandPresentation.notchGrowth`). Not the banner over macOS's own volume card: it keeps that card's pace. The reveal looks for the new content for a few more frames: SwiftUI drew it without a layout pass in one opening of six.
- Dec 14: Settings' pages grow out of the notch with the island from its first frame and shrink back into it (their own window scaled about the island's top centre, `SettingsWindow.reveal`). It needed: the window placed from the notch's metrics (the view's place was off by hundreds of points while the island's window grew), its outline clip flipped only once (flipped twice it cut the pages from the window's bottom), and the close's fade left to finish when SwiftUI tears the view down.
- Dec 14: Settings' sliders: every row is one `SliderValueRow` (track 240 pt, then the value in a right-aligned column at least as wide as "1,500 ms", `ReservedWidthText`), so tracks start and end at one x (Hover delay's "800 ms" column had put its track 12 pt right of the others). Every slider of the app moves in steps and clicks the trackpad once per step (asked for, several rounds): its own step (10 ms on a delay, 1 pt on a size), or 1 % where it has none (volume, brightness, fans, the scrubber, colour brightness). Settings' sliders are `StepSlider`, AppKit's own `NSSlider` driven by us: knob, value and click come from one decision (`SliderTicks.settled`), a neighbouring step only once the pointer is 0.75 of a step past the middle between them, so a finger creeping along a step's edge does not flip the value and buzz (felt: "vibrates more often than it clicks"; with it: "now it felt good"). Not SwiftUI's stepped `Slider`: it draws a comb of tick marks whatever its `tick:` says (130 under Animation length, unevenly pixel-rounded) and AppKit clicks at each tick of its own, on top of ours; not SwiftUI's smooth `Slider` rounded behind the scenes: its knob glided while the value jumped. Drawn sliders (the volume picture, level ring, fan dial, volume card, colour bar, scrubber) use the same rule through `SliderTicks.settle`; the island's live volume slider is `StepSlider` too. Its bar is drawn by its own cell (`FilledBarCell`): AppKit greys the filled part in any window that is not the key one, and Settings and the island never are (theme grey 167 drawn 103); drawn as AppKit draws it when key, measured side by side (6 pt / 4 pt capsule, `quaternaryLabelColor` track, the colour as is), knob still AppKit's glass. A trackpad pressure event mid-drag is ignored: outside the window its place is wrong (−47 for a pointer at 392) and AppKit moved the knob there, so past a level card's edge the value flipped 0 ↔ 100 % (user's video; scripted drags have no pressure events, so they never showed it). Slider clicks have their own 16 ms limit (`Haptics.Event.step`); a value set from elsewhere never clicks. Settings' header and row buttons (Save/Open App Settings, Save/Open Notch Styles, Mix, Automatic) are the system's small glass buttons (`settingsGlassButton`, `MixButton`), not the hand-drawn black capsule (`HeaderOutlineButtonStyle`, removed).
- Dec 14: the volume and brightness cards go by themselves (asked for): after their time untouched; 3 s later once the pointer has been on the card (`BannerSchedule.cardLinger`, once per card, not held); kept only while the pointer is on the slider or drags it (`IslandModel.isOnLevelSlider`, `BannerHold.isHeld(isLevel:)`), then their time left (at least 1 s) + 3 s. Other banners are still held by the pointer anywhere on them. Measured with a demo brightness card at a 1 s level time: 1.0 s untouched, 4.1 s with the pointer on it, held 8 s on the slider and gone 4.0 s after it left. The card over macOS's own volume card elsewhere on screen (`LiquidCard`) still follows macOS's card.
- Dec 14 (later): every pill and banner grows out of the notch and goes back into it the same way (asked for: "everywhere"): `growsFromNotch` is everything but idle and the banner over macOS's volume card (that one keeps the card's pace). Between two pills or banners the island still morphs, without the reveal.
- Dec 14: every button of the app is the system's Liquid Glass one (asked for: "minden gomb natív liquid glass"): `.glass`, Done `.glassProminent`, one control size a row; Settings' forms, Customize, Size and Top Bar set `.glass` as their default, explicit `.bordered`/`.borderedProminent` replaced. Not: borderless icon buttons (chevrons, row actions), the gallery's pictures (`.bordered` keeps ~130 MB of glass buffers off), the animation session's files.
- Dec 14 (evening): Settings' pictures follow the new motion and look (asked for: "update every animation and the Clear picture everywhere"). General's opening picture (`GrowthLoopView`, also in the tour) moves as the island does: the outline on `notchOpenSpring`/`notchCloseSpring` (overshoot out, dip back in, same length both ways), worked out here as 60 keyframes a second so the content's scale is the outline's own at every frame; the content — a photograph of the island open with its widgets (`content-<desktop>-<style>-<size>.jpg`, a made-up track in Now Playing: the user's own music was in the first try and the pictures ship in the app) — grows about the island's top centre, blurred at the notch (`IslandRevealMotion`'s blur, radius scaled to the picture), and blurs and fades on the way back. New Track's picture uses the island's own pill ↔ banner spring (`Motion.morphSpring`). Every photograph retaken with today's look (`Scripts/settings-pictures.sh`).
- Dec 14 (evening): Settings' AppKit controls look active though its window is not key (asked for, screenshots: switches grey until the first click, then in colour). The window still is not made key as it opens (energy, see `show`); it answers AppKit's `_hasActiveControls` with yes (`SettingsWindow`), as `appearsActive` already told SwiftUI's own. And `StepSlider`'s AppKit slider draws whole, in view or not (`visibleRect` = bounds): Settings scrolls by moving the page's layer until the scroll ends (`ScrollCoalescer`), and AppKit had drawn nothing of a slider out of view, so every slider coming up during a scroll was an empty row until a moment after it stopped (seen on a 54 fps recording before and after; `prepareContent(in:)` on the page did not help).
- Dec 14 (evening): Settings ▸ Spotlight's pictures show what Spotlight shows today, with its own views (`SearchTiles`, `PickBox`, `AppListRow` opened up for them): Window = a typed query ("ma") with its rows and Use Siri AI / Search the Web / Ask ChatGPT tiles (the category rows are gone from Spotlight), the field's … instead of the mic; App Gallery = Applications' field, the Recent row (Apple's own apps, never what this Mac used) and Apps, or the List view with its chips. Live, not photographed: the sliders have no steps. The island in them wears the island's own glass (`islandSurfaceShade` + `islandGlass` + the notch band, as Widgets' stage), not the old smoked imitation (blurred desktop under 55 % black), which the user saw did not look like the real one.
- Dec 14 (evening): General ▸ Opening and Animation has a Bounce slider (asked for: 0–100 %, default 80 %, the maximum only about a fifth more than today's so it does not spoil the open). The percent moves the overshoot that is seen, in a straight line — none at 0 %, the standard 0.28 spring (~4 % over) at 80 %, 1.2 × that overshoot at 100 % (bounce ~0.30) — not the spring's bounce number, which overshoots five times as far when doubled (`Motion.openBounce(level:)`). Only the open; the close's dip stays. `Motion.open` is built when asked for; General's picture restarts with the new bounce. In that section: the picture a fifth wider than each of Appearance's (`CenteredColumn`), then Animation length and Bounce, then the two delays (asked for).
- Dec 14 (evening): the shelf page (asked for, screenshots). Its menu has no Compress, Convert to JPEG/PNG or Make Half Size (the tools stay in `ShelfTools`). The tile plate follows the pointer, not a plain click (⌘/⇧-click still pick files); the pointer is read from the window server every frame while it is over the row (`PointerFollower`, the way `IslandMenu` follows it), as SwiftUI's hover trails it while the app is inactive. The row is no ScrollView: two fingers turn the panel's page over it too, and nothing moves while every file fits; once it overflows, a small scroller rides on a one-pixel line (white 7 %) under the files, as wide as the count and buttons — dragged, or a click on the line glides there — and the row fades out at the side with more files. New files bring the row to its end.
- Dec 14 (evening): the shelf's own preview (asked for, a drawing): Space on a hovered file shows it under the shelf's buttons, the panel growing for it (`IslandLayout.shelfPreview`: three fifths of the panel's width high, within the screen); the shelf above stays as it is. A click on another file or Space on it swaps the picture; Space elsewhere on the island or Esc closes it; it goes when the island closes or the page changes. A picture fits the box whole in its own proportions, rounded; beside it nothing, only the island's glass with the blurred backdrop (the user's word, after a try with the picture itself blurred there); every file is shown by the system's `QLPreviewView` (a picture's view exactly its proportions), so its right-click is Quick Look's own menu, drawn by the system's service. Not VisionKit's overlay in our process: its menu had no Ask Siri, because VisionKit adds that (analysis type 0x40, visual intelligence) only when `isRichAnalysisAvailableForRequestType:bundleID:` says yes, and it said no for this app — and for a probe bundled as com.apple.Preview too (an entitlement, not the bundle ID). The tile menu's Quick Look stays the system's window. The keys come from a session event tap (`ShelfKeyTap`, Accessibility) that runs only while the pointer is on a file, or on the island with a preview open, and swallows only plain Space and (preview open) Esc: the island's panel is never key, so the keys would go to the app in front. `demo/shelfpreview?index=` opens it without keys.
- Dec 14 (evening): the top bar's battery is the menu bar's exactly (asked for: "very much not the same"): `BatteryGlyph(look: .menuBar)`, drawn at 77 % (9.2 pt) to sit with the header's symbols, proportions from 12 pt, from a 2× screenshot of the real one measured column by column — body 23 × 12 with a 3.6 pt radius (rounder than the measured 2.4, asked for), nub 1.5 × 4 a point away, digits SF expanded regular at 0.84 × the height with −0.5 pt tracking (each 11 px wide, 15 high), a `bolt.fill` light at 0.62 × the height (10 × 16 px), the empty part white 48 %. The bolt shows whenever the Mac is on power, charging or held at its limit, as the menu bar does (it showed one at "AC attached; not charging"). The widgets keep the standard look (now with that bolt too).
- Dec 14 (evening): the shelf's preview opens with a plain click on a file (not Space, asked for); while it is open the count's place holds a Close button (blur-replace from the leading edge), a click on another file swaps it, Esc still closes (the key tap now takes Esc alone). Pictures are back on VisionKit's overlay (aspect-sized, glass round it): the Quick Look view showed no right-click menu on the island at all, VisionKit's shows Copy/Share Subject and Copy/Share Image — Ask Siri stays the system apps' own.
- Dec 14 (evening): a page turned by two fingers is a real page turn (asked for over three rounds: "clicks over", no flash, the next page's widgets seen while the fingers move, as if one row were scrolled), all on the items' own layers: each page is bounded by its own layer marks (`LayerMark.Slot.pageBegin/End`); before the turn the shown page follows the fingers one to one, gliding 70 ms to each scroll event (set per event it stuttered), with the neighbour beside it a page's width away (rubber-banded where there is none, springing back if they stop short of 85 pt — 60 felt early); at the turn the trackpad clicks and both pages slide the rest of the way at once on a spring (stiffness 300, its overshoot from Settings ▸ General ▸ Bounce: at the top the first one shown, damping 24, ~4.9 % — "this is the maximum" — less in a straight line below, none at 0; the island's opening is not changed), both seen the whole way, without waiting for SwiftUI's update (that wait was a stop mid-move). The page's charts that draw only once shown fade in as it arrives. The click is the trackpad's own actuator (MultitouchSupport's `MTActuatorActuate`, loaded at run time): mid-swipe `NSHapticFeedbackManager` gave nothing. The picker's switch is unchanged. `demo/pageswipe?dir=next|back&short=1` shows it without a trackpad.
- Dec 14 (evening): volume and brightness bounce visibly (asked for: "szép pattogós", following Bounce). They already came out of the notch on the open's spring, but an overshoot is a share of the move and a banner moves about a third as far as the panel: ~1–2 pt, unseen. `Motion.levelOpenSpring` overshoots 2.5× as far (Bounce 80 %: bounce ~0.40, the 380 pt banner peaks at ~396 pt and swings back once; 0 % still none), also out of a pill (Now Playing's), where it was a plain morph, with the overshoot stretched as the open's is; level → pill leaves on the close spring. The banner over macOS's own volume card (AirPods, Control Center) keeps that card's pace: bouncing, it would uncover the card.
- Dec 22: the widgets rebuilt from the ground up (asked for: one system, native, glass on its own, text boxes that work; how much can be customized and Customize's menu stay). What a widget draws, what Customize outlines and what it writes now come from one thing (docs/WIDGET-SYSTEM.md): a pure layout per kind (`WidgetLayouts`), its parts with the changes applied (`WidgetPlacement`), and one text and one button for all kinds (`WidgetText`, `WidgetButton`). The measure was the Timer the user had made by hand: round parts in corners as far from the side as from the bottom, letters on one margin, Liquid Glass on every button with the main one tinted. A text fills the box it is given, in width and height, and is never cut where smaller letters, a shorter wording or a second line would do. Widgets customized before keep every part where it was (`LegacyPlacement`), until Customize changes them. A part has one placed size: placed again at a size laid out another way, the first placing is gone (keeping one per arrangement was left out).
- Dec 22: the graphs' key redone (asked for: always seen which line is CPU, GPU and RAM; nothing superfluous; a nicer button; short settings). The names of two or three lines never go: at a narrow graph the time is written shorter, then the letters a little smaller, then the names on a row of their own (`GraphKeyWay`), where they used to be the first to be left out; a graph under its dials, too low for a row of them, has them one under another beside its lines. "now" and "ago" are gone: "Last 10 min" says both. The time is a glass capsule concentric with the widget's corner, hit 6 pt round it. Customize has one Colours section for all of a chart's colours (which one, then its colour) instead of one each, and a Key section: names, the time on glass, as text or off, under the graph or over it (`ChartLook.showsNames`, `time`, `keyPlace`; older boards read as names, glass, under).
- Dec 22: the text boxes redone (asked for: right on their own for short and long texts, never tiny on many lines nor huge, no needless settings). A text has one size — Auto, or a number — and one count of lines; "Largest", "Smallest", "Auto lines", "Try how … would look" and the lines' own fill are gone, and what they had saved is turned into the one size (`LegacyText`). A long text gets smaller only down to about 70 % of its size (`TextSlot.least`), then takes its next line, then is cut; a short one in a large box stops at `TextSlot.most`. A size its box has no room for makes the box larger, so the slider always does something. Now Playing's title takes a second line where there is room (88, 84 or 80 % of its size), growing up from the artist's name, and its rows stand no more than 12 pt apart (`NowPlayingLayout`). The band under the editor shows the picked text short, as it is and long. A figure is never cut, at any setting; in its own box a text is set up to 15 % smaller still before it is cut. W, H, X and Y are those of the box a text would get (with what hangs under it), so one point more never makes its letters smaller. Units (PM, GB, W) stay as large as the figure: smaller ones would change every such widget's look, which is the owner's to decide.
- Dec 23: shrinking and lines redone (asked for: "set to Smaller, yet it does not get as small as it takes and … is there"; new lines by itself; steadier; nicer defaults). Shrink now means whole: a text goes down to 7 pt (8.5 on three lines and more it took by itself) before anything is cut — it used to stop at about 75 % of its size and cut. Another line is taken from 12 % larger letters (was 20 %). "Smaller" is called Shrink. Lines set size the letters for that many lines, whatever the text: a short name no longer leapt up. Now Playing's title and artist share their room by how long they are, instead of a fixed size and one line for the artist; moved or sized by hand, both have fixed places (the ones before this, so saved widgets stay as they are) and are held where they were seen as that happens (`IslandWidget.held`: marked, so Put Back gives both back). This gives up "a layout never knows what a text reads" for these two only, through the room (`WidgetRoom.whole`). Previous/next (and back/forward) are low capsules beside a round Play by default, as the owner's own. Centres dropped or aligned on a centre are exactly on it, not on the nearest whole point: a lower button was 1 pt off its neighbour's middle. Parts moved together move by exactly the same. The Lines bar counts each click from before the first one, so trying numbers leads back.
- Dec 23 (later): widgets resized (asked for: "adapt far more cleverly", texts cut or over one another, "easy to ruin Now Playing", back at a size as it was set, one added fits the room there is, wide ones use theirs). Each size keeps its own arrangement (`WidgetArrangement`), so what is changed at one never changes another, and back at a size it is exactly as left; a size nothing was set at takes the nearest one along, whichever way it came there. Parts are taken along by their own slots, never by the widget's stretch, and the whole goes back towards the layout together where a part would come over another (`WidgetCarrying`) — one part alone used to be left behind, the artist beside its title. An added widget is as large as the room allows, down to one cell. Now Playing comes as the user had made theirs by hand; from twice as wide as high its title, artist and buttons stand in the middle, larger. Every kind was gone over at every size: no size shows less than a smaller one, room is used by larger type, not by wider gaps. A test holds each of these for every kind, part and size, because no eye goes over 58 kinds at up to 36 sizes twice.
- Dec 23 (evening): Now Playing redone from the ground up (asked for, eight screenshots: "never … again", uneven gaps, an artist larger than the title, guides on letters instead of boxes, boxes that leave room unused, all buttons at a size with room for one). One rule for every gap, five points (`NowPlayingLayout.gap`; two between title and artist on one row, where five would cost the letters a fifth); parts give way in one order until title and Play are left (previous and next from seven cells on one row); a slot is exactly as large as what is drawn in it, so no hole stands round a smaller button. The title and the artist have boxes from the start (`TextSlot.box`), all the room there is, and what is outlined, measured and snapped to is the box, never the letters; the letters go by the song (`SongTexts`): every number of lines for one against every number for the other, the title first, the artist never larger. "…" is gone there altogether: smaller letters (to 4 pt, for a word as long as the widget), then a shorter name, then the artist's room. A box made too small for a longer title reaches into free room for that title only. Drags and handles hold five points from the neighbours and the edge too. A text moved by hand goes along with its room when something else on the widget is switched or made larger (`arrangedLook`, `WidgetCarrying(refitting:)`) — it stood where it was put, and the cover or a larger Play came over it — and back exactly when that is undone. Other widgets are as they were (their 487 reference pictures did not change).
- Dec 23 (night): short titles on Now Playing were set far too large ("surreal": 28 pt over 13 on 7×3), its previous and next were bars as wide as the room, and lowering the title's box made the artist smaller. The title is now at most a tenth larger than the artist at every size (asked for: "the same size, or minimally larger"), in the same two boxes with every song; a box made taller has letters up to half again as large. The buttons beside Play are capsules 1.5 as wide as tall. The artist's size no longer follows the title's drawn size: whatever is done to one text, the other stays, unless it is covered. A song too long for the shared boxes still gets the room shared out for it.
- Dec 23: a Settings page does not scroll under the open popover of one of its buttons (`PageHold`; new page, edit page, remove page), as nothing does under an open menu. A scroll, or its last momentum as the button was clicked, took the + away and left the popover standing over the gallery (reproduced: 300 pt of scroll, popover 0). Not closed by the scroll instead: a typed name would be lost. Reported from one tester's Mac only ("nothing can be clicked"); whether this is all of it is theirs to confirm.
- Dec 23 (night, all widgets): Now Playing's kind of text box on every widget (asked for, a picture: "M5 Chip 35 °C" packed at the start of a 3×1 capsule, half of it empty; every kind tested at every size in every state). A text's box is worked out in one place for all kinds (`WidgetLayout.boxed(in:)`): the layout says where the letters stand, the box is as tall as their neighbours leave it, whatever the text. On one row a readout has its caption at the start and its value large at the end, on two and more the value fills the width; captions are said in fewer words before they get small ("Free", "of 494 GB"); one size of name for every control at a size; units ("%", "h", "°C") small and grey everywhere. A figure with a unit stands in the middle with it, moved after it by no more than 1.5 pt. Boards arranged in version 5 are drawn as they were, checked against the code before for every kind at every size: what today's layouts draw another way (System's loads on a row, the shelf's files, whole units) is kept by `WidgetConfig.drawsAsBefore`.
- Dec 23 (night): a widget's card in the gallery shows it at every size (asked for: "a little scroller in the preview … before choosing"): dots under the picture, swiped, clicked or stepped through with arrows, and Add puts it down at the size shown (`GalleryPages`). Only the picture shown is there until the pointer comes; the row with its neighbours is built 80 ms after that and let go 4 s after it leaves: all 57 cards as rows took 134 MB, so 96 (88 before). A scroll in Settings keeps to the way it set out, across or down, so swiping a card does not move the page.
- Dec 23 (night): Settings' pictures of the open island show a board of their own (`WidgetBoard.pictured`: a made-up track, Timer, Record Screen, System) on Home, at 9:41, whatever the user has and wherever the island was left. Until now they showed the Mac's own page: retaken with the island left on Battery, they had the user's apps and energy on them, and the pictures ship in the app.
- Dec 23 (night): Energy by App counts in one unit all through a list, its largest's ("0.4 Wh" under "6.1 Wh"). "355 mWh" beside it looked like more, and took "NotchIsland" the room for its last letters.
- Dec 24: What's New for 0.9.5 shows the widgets themselves (`WidgetPictureView`: `IslandWidgetView` with the gallery's made-up content), not drawings or photographs, so its pictures cannot fall behind the widgets. A widget set up in code for a picture needs its `designSize`: without it a text size belongs to the kind's own size and does nothing at another (the text slider moved, the letters did not; found by a test).
- Dec 24: 0.9.5 is build 61. Build 60 (public for a quarter of an hour, not downloaded) could end as What's New closed and opened again: its tile had no room for a moment, the picture was scaled to zero, and AppKit asserts on a SwiftUI scroll view under a transform that cannot be turned back. A scale worked out from a view's room never goes to zero (`WhatsNewPicturesTests`).
- Dec 24: `Support/AppIcon.icon` is the editable icon. Xcode builds the light, dark and monochrome layers for macOS and exports the same build’s ICNS for the disk image. Settings uses Finder’s icon so it follows Clear and Tinted changes.
- Dec 24 (night, code review): what this version cannot read of the user's saved values (styles, app settings, pages, boards, widgets from a newer version) is written back as it was, or copied to `ni2.unreadable.….backup`; before, the next save dropped it. `WidgetPages.sync` deletes only the boards of pages taken away since launch.
- Dec 24 (night): no names and no paths in the log or the reports. The anchored window's live copy starts again by itself when macOS stops it, except after Stop Sharing. A report's pictures that were not delivered are kept, never deleted.
- Dec 24 (night): the kept panel does not notice being hidden or shown. The hidden flag is an object read by what pauses (`PanelHiding`), the surface's style is set on each content of its own (`ContentGlass`), a `.geometryGroup()` lessens what the glass's change of material does to it, its other pages stay with it, and the hosting view keeps its size while the window changes (`StageContentView`). Tried and dropped: keeping it at a near-zero opacity so its layers stay in the tree, freezing its environment (no gain, measured); the glass beside the content instead of round it, in the same glass container or one of its own (the system then draws the glass over the content).
- Dec 24 (night): the panel is made ready on hover from a delay of 0.04 s (it was 0.1, so the shortest delay in Settings never got it), and once after launch with Settings' own preparation.
- Dec 24 (night): pages of Settings let go while its window is out need the window ordered in and out once (`forgetLetGoPages`): without that the window server kept ~10 MB of them until Settings was next opened.
- Dec 24 (night): the menu bar's icon is an AppKit status item (`MenuBarItem`), not SwiftUI's `MenuBarExtra`: that
  one updated the whole app, ~30 ms on the main thread, each time the app came forward or went back (Siri and Settings
  opening and closing). The same menu (`NSHostingMenu`), icon and place.
- Dec 24: the header's page picker is an `NSSegmentedControl` of our own (`PageBar`), set up as the one SwiftUI's `Picker`
  makes (the same pixels, a test compares the two): SwiftUI's was measured again and again at every page turn though its size
  follows from its pages alone. It slides for a page asked for in code and is there at once for the fingers' turn, as before.
- Dec 24: while two fingers turn a page, one glide per page and step is shared by all of the page's layers (it was one
  animation for each), and the hidden panel animates nothing (`.transaction` in `IslandContentStack`): the battery's change as
  the charger went in was drawn frame by frame, unseen, all through the charging card.
- Dec 24: tried no further: Siri's list growing and shrinking stays SwiftUI's animation (~5 ms of the main thread a frame, most
  of a search's cost), as decided on October 13: on the render server the glass went.
- Dec 24: a notice before an event, with Join (asked for). On from the start, but it reads nothing and costs nothing until the user allows the calendars, and only an explicit click asks for them (turning the switch on, Allow…, the Up Next widget). It says itself once a few minutes before and, for a call, once more as it starts: a call's link is looked for then. In between the minutes left stand beside the notch, above music and an offered update, under a recording and a timer the user set. ✕ means nothing more of that event. Only the services' own addresses open (`MeetingLink`, exact hosts and joining paths), never whatever link an invitation holds: anyone can send one. Zoom and Teams open in their app where it is installed, by the address their own page uses, so no tab is left behind.
- Dec 24: the Lock Screen has a small window of its own (`LockScreenNotch`), not the island raised over it (asked for: nothing private there, never in the way of unlocking): the island can show files, events and copied texts, this window has no case for them and never takes the keyboard. Off until turned on, as anyone at the Mac sees it. macOS has no public way over the Lock Screen; the window server's own calls are used, looked up, and without them nothing shows. Always black there, whatever the look, as the iPhone's island is.
- Dec 24: lyrics from LRCLIB, off until turned on (asked for). macOS hands Apple Music's own to no other app, and the licensed services are paid. LRCLIB is free and needs no key, but states no licence for its texts and has no terms of use. The page itself says what is sent and where to, not only its ⓘ; browsers are a second switch, for there every video's name would go. In two places, a line under the notch and a widget of its own, not in Now Playing, whose arrangement at every size the user settled. Under the notch only while a line is sung: in a rest the pill is as it was.
- Dec 24: the line sung goes from grey to white word by word, as in Apple Music on the iPhone (the user's film): a soft edge, words that rise, a held one that shines, the other lines dimmer and out of focus. Only where LRCLIB has the words' own times; made-up times would be seen to be wrong, so other lines are lit whole.
- Dec 24: coding agents, Claude Code first, off until turned on (asked for). Through its own hooks, not by reading its files or its terminal. Only a click allows anything: no time-out, no key, no "always allow", nothing in the first 0.6 s, and what a card cannot show in full cannot be allowed on it. The terminal keeps asking meanwhile, so the app missing or hanging changes nothing. A bare `claude -p` is left alone: a hook waiting for a click would hold it up. A question comes over a full-screen video too (the user's word: work stands still until it is answered). No copy of a rival's code (several are open, GPL among them).
- Dec 24: a click is felt once (the user felt two): the trackpad clicks by itself, so `Haptics` leaves out a pulse for what a click did within 0.4 s of it; hovering, swiping, dragging and keys keep theirs.
- Dec 24: a line of lyrics stays until its last word is sung (the next comes 0.25 s ahead only where there is a breath, else 0.1), and 0.4 s longer before a rest: LRCLIB's word files end a line as its last word begins, so that word's length is reckoned from the pace of the others.
- Dec 24: the MediaRemote adapter is run with `--micros`: without it the time a position was true is cut to a whole second, and the player's clock ran 0–1 s ahead (lyrics, the progress bar).
- Dec 24: permission requests of more than Claude Code (asked for): Codex, also in ChatGPT, and other apps' and macOS's own questions waiting unseen; each a switch of its own, all off until turned on. Codex waits for its hook before it asks, so a question is held only while its card is seen, then Codex asks itself. Its "review the hooks" step stays the user's: the app says so and does not forge it. Other apps' questions are only led to, never answered from the notch: what a button of theirs does only they know, and macOS's permissions are for macOS to ask.
- Dec 24: the calendar keeps 120 timed events and 24 whole-day ones a week ahead (it was 36 of all): a full calendar, even one switched off, could push the user's own meeting out of the list. It is read again on waking, on another time zone, and when the user comes back from System Settings.
- Dec 24: a pointer left lying where a notice comes up holds nothing until it moves (`PointerRest`): one resting under the notch kept a question up for over 100 s and would have held back a meeting's notice.
- Dec 24: macOS's "Do you want to keep this new document?" counts as a waiting question, a plain save panel does not: a panel needs a text that ends in a question mark. Each visible question has 20 seconds of its own; the next one from the same app used to inherit the time of the one before.
- Dec 25: a question left waiting beside the notch no longer keeps the next one silent: with no card in sight, the new one comes first with a card of its own. Under a card that is seen nothing changes places, so that no click lands on another question. Found with the real Claude Code, one request left waiting while a second came.
- Dec 25: the terminal beside the notch leads somewhere (the user: "I can't do anything" with it): the pointer on it or on the dot opens the agents at work, each with its time and ↗. The notch itself still opens the panel, because agents work for hours. A question coming meanwhile takes the card's place; its buttons keep their 0.6 s.
- Dec 25: what is going on stands under the open panel's widgets (`LiveStrip`, the user's drawing): a faint line, then a row each (three at most) with its symbol, title, text and button, the panel that much taller. It takes the place of the cards the pointer opened for a recording, a call, an update and the agents at work: the terminal beside the notch was too small to hit (five openings, five times the panel). An agent's question keeps its card, all of it is to be read before Allow; its row only leads there. A timer and music have no row, they have their widgets.
- Dec 25: the playback line and its times count from one moment, the track's start (`ScrubTrack.startedAt`). The line had a stored position dated when it was drawn: when the player told the length again a little differently, it fell back to where the last seek or track change had left it while the times went on.
- Dec 25: what Claude's app asks itself (which apps it may use, the whole screen) is only led to from the notch: its dialog ignores a hook's "allow" (the user pressed Allow twice for nothing). Told by the tool's name (`AgentRequest.isAskedInItsApp`). ChatGPT's own chats run at OpenAI and call no hooks; only its Codex mode is seen.
- Dec 25: the strip's rows lie on a tile of the widgets' glass: over a calendar what was behind ran into their words. They slide and fade with the outline (`IslandController.liveAnimation`), as the page's own size is set without a move.
- Dec 25: an island that became smaller under the pointer was not left by it (`IslandController.shrankAt`): a row that went, or a question's card in the panel's place, used to close it at once. It closes after the never-visited time instead.
- Dec 25: an agent's app is brought forward by opening it, as the Dock does: macOS ignores `NSRunningApplication.activate()` from an app that is not in front, which the island never is, so ↗ did nothing.
- Dec 25: a click on a slider is felt once too (the user felt two on Now Playing's line): the trackpad clicks for the press, so the jump to it plays nothing and a drag's steps are felt from 0.2 s on (`Haptics.isFelt`, `SliderTicks.settle`). An alert, an opening, a closing or a drop within 0.25 s of another are one pulse (`HapticThrottle.moments`), and opening and closing are played by `IslandController` alone. Every pulse goes through `Haptics`, so the switch in Settings stops them all.
- Dec 25: `demo/…`, `tour/…` and `diagnostics/…` links work only with `ni2.diagnostics.reference` set, or in a debug build: any web page can open a link.
- Dec 25: what root runs for the fan helper is a script handed over as text, its launchd job inside it: a file of the user's could be swapped while the password is asked for.
- Dec 25: a report leaves without who the user is (`DiagnosticsPrivacy`, at the end of `makeReport`, so for every receiver and the preview): no home folder, account, Mac or device names, no song. What was typed into Spotlight and the Shelf's files stay, as README's Privacy says.
- Dec 25: a switch just made shows its target for up to 5 s while the Mac still reads as before (`SystemControls.settling`): Bluetooth fell back to Off and the next click did nothing.
- Dec 25: release builds have the hardened runtime (`NO_HARDENED=1` leaves it off, for `sample` and `leaks`).
- Dec 25: the song's words are in Now Playing after all (four layouts were turned down earlier that day): the player is not laid out another way for them. It stays as it is at six cells wide, and the words are a column beside it of two cells or more, so from 8 × 2 on; smaller, the switch cannot be turned on. A song without words gives the room back; a double click on the title puts them away for now.
- Dec 25: the Lyrics widget goes down to two cells wide (asked for), its letters at 11.5 pt there and nearer the edge, for a word more on each row.
- Dec 26: the list of lyrics takes all the scrolling over it, sideways too (the user could push the words left and right: it was the panel's page, following the fingers), and goes back to the line being sung 5 s after the last of it. So a swipe over the words turns no page.
- Dec 26: what comes after 0.9.5 is noted in `docs/NEXT-RELEASE.md` until a release is asked for: 0.9.5's own notes are out and stay true to it.
- Dec 26: the live row's pulsing dot is drawn in a small window of its own above the island while the panel stands still (`FloatingDot`), as anything that changes in the island's window has all of its glass rendered again. Fewer frames for it were not an option; it is the island's own before anything moves.
- Dec 26: 0.9.6 (62) carries everything after 0.9.5. What’s New counts as performance only what users of 0.9.5 can notice: the savings on the new live row and agents’ questions were measured against builds nobody had.
