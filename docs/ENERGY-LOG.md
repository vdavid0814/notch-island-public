# NotchIsland energy log

Reference numbers for how much CPU, GPU and battery NotchIsland takes, per animation and at rest.
Every copy carries this file (the repository, the `.dmg` and `NotchIsland.app/Contents/Resources/`), so any
later version can be measured the same way and compared with it.

## 2026-12-24: Permission requests of other apps

Release build without reports, on the charger, `demo/quiet`, no input, 25 s of rest settled for 25 s, the same process with the switch
"Other apps" on and off in turn (Claude Code and Codex on all through).

| | EI median (mean), mW | CPU median (mean), ms/s |
|---|---|---|
| on | 0.010 (0.045), 0.000 (0.067) | 0.09 (0.50), 0.06 (0.79) |
| off | 0.000 (0.052), 0.000 (0.046) | 0.00 (0.61), 0.00 (0.53) |

It waits for Accessibility's events and asks nothing by itself; no difference that can be told from the single high seconds. Not
measured: an app that opens windows all the time.

## 2026-12-24: Coding agents at the notch

Release builds without reports, on the charger, `demo/quiet`, no input, the app's coalition (own + GPU + billed), 30 s of rest
settled for 40 s, old (0.9.5) and new in turn. The agents are made up (`demo/agent`); the hooks led to a folder of their own.

| Scenario | Old | New |
|---|---|---|
| Rest, median (mean) | 0.090 (0.320), 0.090 (0.361) mW; 0.91, 0.89 ms CPU/s | switch off 0.095 (0.608) mW, 0.86 ms; on 0.100 (0.086) mW, 1.06 ms |
| At work: the terminal and its fading dot, 25 s | – | 0.100 (0.090) mW; 0.90 ms CPU/s |
| A question comes down, 6 s; answered, 3 s | – | 83, 28 mJ; 68, 53 mJ |
| "Done", come and gone, 8 s | – | 32, 24 mJ |

- Off there is no socket; on, one that nobody speaks on. The dot is the render server's: at work the app rests.
- The means differ by single high seconds, in old and new alike. Once, with the switch turned off in Settings half a minute before,
  the new one rested at 0.000 mW; what had stopped then was not looked into.
- Not counted here: Claude Code starts the helper once per tool used, a process of 80 kB without Foundation.

## 2026-12-24: Lyrics

Release builds without reports, M-series MacBook, on the charger, `rest.py` (mW of the app's coalition, ms of CPU a second), 30 s
each, the made-up song (`demo/lyrics?at=112`: a line about every four seconds, its words lit one by one). Three rounds of each in
turn, at rest old/new/new/old, the Mac left alone all through. (Measured again: the first numbers here were of a debug build,
which `Scripts/build.sh` makes unless told `CONFIG=release`; about 4 times these with a song at the notch.)

| | EI median | EI mean | CPU median | CPU mean |
|---|---|---|---|---|
| rest, 0.9.5 | 0.100 / 0.090 | 0.461 / 0.307 | 0.95 / 0.86 | 1.86 / 1.81 |
| rest, with Lyrics built in, off | 0.090 / 0.090 | 0.337 / 0.305 | 0.88 / 0.89 | 1.83 / 1.72 |
| song at the notch, no line | 0.130 / 0.140 / 0.145 | 1.01 / 0.14 / 0.13 | 0.75 / 0.74 / 0.79 | 5.4 / 0.8 / 0.8 |
| song at the notch, the line under it | 0.180 / 0.185 / 0.165 | 1.53 / 1.53 / 1.50 | 1.10 / 1.15 / 1.17 | 8.0 / 8.0 / 7.5 |
| island open, words standing still | 0.630 / 0.625 / 0.575 | 0.63 / 0.64 / 0.58 | 7.1 / 6.8 / 6.9 | 7.1 / 6.6 / 6.8 |
| island open, words lit as they are sung | 0.690 / 0.680 / 0.695 | 2.54 / 2.37 / 2.33 | 7.7 / 7.8 / 7.9 | 14.8 / 14.8 / 14.9 |

Off it costs nothing that can be measured. The app wakes at a change of line (the lines near it drawn, sharp and soft) and sleeps
between. The moving is WindowServer's. With something else moving on the screen it could not be told apart (`top`, twice each,
without 39.6 / 40.4 %, with 38.5 / 38.6 %; open 42.6 / 42.5 and 38.9 / 38.1 %). With a still screen, earlier in the day, the app
then a debug build, whose layers WindowServer moves just the same:

| WindowServer | without | with |
|---|---|---|
| song at the notch: the line under it | 23.9 / 23.5 % | 25.1 / 25.1 % |
| island open: words lit | 19.2 / 19.6 % | 37.5 / 37.9 % |

At the notch the music's bars move anyway. In the open island something now moves at every frame of the screen: left out one
after the other, no part of it is dear by itself (all 40.9; without the masks 40.4, without rising and shining 37.8, without
the edges' fade 40.6; without any moving 24.7). Only while the island is open on a Lyrics widget and somebody sings.

## 2026-12-24: The notch on the Lock Screen

Release builds without reports, on the charger, `demo/quiet`, no input, the app's coalition (own + GPU + billed). The lock notch over
the desktop by `demo/lockscreen`, with a made-up song: the same window, not a locked Mac. (Measured again: the first numbers here
were of a debug build. Its rest seemed 0.02 mW over the old one's; built for release it is not.)

| Scenario | |
|---|---|
| Rest, 30 s, median, the switch off, on, off, on | 0.09, 0.09, 0.09, 0.09 mW; 0.95, 0.87, 0.88, 0.87 ms CPU/s |
| The same, mean, with their single high seconds | 0.38, 0.33, 0.32, 0.30 mW; 1.84, 1.64, 1.73, 1.78 ms CPU/s |
| Rest, 0.9.5 beside it (as under Lyrics above) | 0.10, 0.09 mW; 0.95, 0.86 ms CPU/s |
| The song beside the notch, 25 s, mean | 0.13 mW (and 0.39 with one second of 6.8 mW) |
| Its card opened; closed | 47 mJ; 36 mJ |

- The switch costs nothing at rest: on, there are two observers for the screen saver and no window.
- On a Mac really locked (debug build), the user moving the pointer over the card and pressing its buttons: 5–56 mJ a second of the
  app's own. A locked Mac left alone with music on was seen for two or three seconds at a time only (2–5 mJ a second).

## 2026-12-24: A notice before an event, with Join; the Up Next widget

Release builds without reports, on the charger at 90 %, old (0.9.5, HEAD) and new in turn, calendars allowed, the notice on. The
app's coalition (own + GPU + billed), by URL, no pointer. Only steps the log shows were on screen count: a first round was thrown
away, since a video in full screen had hidden the island all through it.

| Scenario | Old | New |
|---|---|---|
| Rest, 20 s, settled, the same state in turn (new, old, new, old) | 0.085, 0.079 mW; 0.81, 0.80 ms CPU/s | 0.087, 0.074 mW; 0.83, 0.77 ms CPU/s |
| Home opened, 3 s | 390 mJ | 378, 392 mJ |
| Home closed (the round thrown away: 52 and 52, 54) | 48 mJ | 56, 58 mJ |
| AirPods' notice, come and gone | 96, 99 mJ | 87, 96 mJ |
| The event's notice, come (9.5 s) and gone, three times | – | 74, 63, 78 mJ |
| The minutes left beside the notch, 62 s | – | 29 mJ, about 24 of it in the two seconds the minute changed in |

- Nothing of the calendar runs at rest: a sample of the resting app has none of it. It reads once at launch and as the calendars
  change, and sleeps until the next moment it has something to say.
- The minutes were measured once with the pill in sight; the second time a full-screen app hid it (0.084 mW, as at rest).
- Seen on the way, in old and new alike: with Settings closed but kept, General's opening picture (`GrowthLoopView`) goes on adding
  its moves about once a second. It is most of what is left at rest (0.8 ms CPU/s). Not changed here: its fix is in the
  performance work of the same day.

## 2026-12-24, noon: Page turns, and what the main thread need not do

Release builds on the charger at 90 %, by URL, no pointer: 0.9.5 (6be93d0), the night's build (below) and this one, one
after the other, medians of 2–3 rounds (14–16 page turns). The panel opened and closed once before, so it is kept in each;
the app's rest (measured just before) taken off. Instructions executed by all of the app's threads, which neither the kind
of core nor what else the Mac does changes much; own energy and CPU time beside them.

| Scenario | 0.9.5 | The night's build | This one |
|---|---|---|---|
| A page turned by two fingers (panel pinned) | 262 M, 19.9 mJ, 84 ms | 271 M, 20.1 mJ, 70 ms | **180 M, 11.8–14.0 mJ, 57 ms** |
| Charging card | 976 M, 69 mJ, 297 ms | 927 M, 72 mJ, 289 ms | **591 M, 47 mJ, 177 ms** |
| Volume card, four steps | 1300 M, 146 mJ, 415 ms | 938 M, 131 mJ, 253 ms | **559 M, 57 mJ, 200 ms** |
| Siri opened and closed | 1251 M, 193 mJ, 263 ms | 954 M, 129 mJ, 254 ms | **762 M, 101 mJ, 228 ms** |
| Settings opened and closed | 1538 M, 230 mJ, 362 ms | 1131 M, 144 mJ, 309 ms | **922 M, 86 mJ, 289 ms** |
| Siri, a word typed ("smile") | 4152 M, 733 mJ, 799 ms | | 4204 M, 783 mJ, 833 ms (one build earlier) |

- Page turns: the header's bar is our own `NSSegmentedControl` (SwiftUI's measured itself again all through a turn, a fifth
  of it), and the fingers' glide is one animation for all of a page's layers instead of one for each (another quarter).
- The charging card: the kept panel, unseen, animated its battery widgets frame by frame under it. Hidden, it animates
  nothing now: 26 turns of the main thread while the card stands → 3, 27 after it → 1 (`NI_TRACE=1`).
- Off the main thread: Contacts' permission (a question to the privacy daemon) and the default wallpaper's catalogue. Done
  once instead of each time: the typed text's patterns, Siri's mark (~10 ms an opening), the volume card's shade after Siri
  or Settings (~17 ms).
- Not better: a search in Siri. Most of it is the list growing and shrinking with the results, which SwiftUI animates on the
  main thread (~5 ms a frame); on the render server the glass went (October 13).
- How to measure: a panel opened by URL closes by itself after ~8 s; pin it (`notchisland://pin`) before measuring in it, and
  give both builds the same history (a panel never opened is not kept, and costs a card nothing).

## 2026-12-24: A night of code review and energy work (what is unseen does nothing)

Release builds, the user's own boards, on the charger at 90 %, old (0.9.5, 6be93d0) and new in turn (A B A B), two
rounds, both given as their mean. Claude's window full screen under the island. The app's coalition (own + GPU + billed).

By URL (`demo/…`, `siri`, `settings`, each opened and closed):

| Scenario | Energy, old | New | Main thread, old | New | Longest turn, old | New |
|---|---|---|---|---|---|---|
| Panel opened by the pointer and closed (warm) | | | 410 ms | 126 ms | | |
| Volume card, four steps | 123 mJ | 93 mJ | 494 ms | 427 ms | 77 ms | 69 ms |
| Charging card | 72 mJ | 59 mJ | 372 ms | 423 ms | 57 ms | 44 ms |
| Siri | 169 mJ | 114 mJ | 291 ms | 242 ms | 159 ms | 86 ms |
| Settings | 136 mJ | 99 mJ | 315 ms | 243 ms | 136 ms | 89 ms |

With the real pointer (`stress.py`):

| Gesture | Old | New |
|---|---|---|
| First opening after a launch, once | 426 mJ, 694 ms CPU | 258 mJ, 1200 ms CPU |
| 10 quick openings and closings | 430 mJ, 1332 ms CPU | 280 mJ, 1160 ms CPU |
| 5 openings, left open a while | 578 mJ, 2005 ms CPU | 163 mJ, 756 ms CPU |
| 4 page swipes | 480 mJ, 2149 ms CPU | 509 mJ, 2264 ms CPU |
| Settings by the gear, twice | 904 mJ, 1736 ms CPU | 540 mJ, 1428 ms CPU |
| Pointer passing the notch 8 times | 168 mJ, 716 ms CPU | 90 mJ, 583 ms CPU |
| At rest after an opening, 15 s (Energy Impact, mean) | 0.079, 0.91 ms/s CPU | 0.008, 0.15 ms/s CPU |

- What made it so: the kept panel no longer notices being hidden or shown (it was gone through twice at every opening); its
  other pages stay with it (built again 0.8 s after each opening before); SwiftUI lays the island out on a canvas that stands
  still while the window grows and shrinks; a hover of 0.04 s and more makes the panel ready; the closed Settings window no
  longer builds a slider for each volume change; and the menu bar's icon is an AppKit status item (SwiftUI's updated the whole
  app each time it came forward or went back: ~30 ms in the middle of Siri's and Settings' opening).
- Not better: the charging card's main-thread time (372 → 423 ms, though fewer of its turns are longer than a frame: 13 → 9;
  solved the next morning, see above), and page swipes. Those looked ~6 % dearer, but were not: by instructions executed,
  with the panel pinned open, a turn takes 290 M in the old build and 291 M in the new one. A panel opened without the
  pointer closes by itself after ~8 s, and part of the turns measured here fell on a closing panel.
- Memory (footprint) is unchanged: 28 → 29 MB fresh, 163 with the Widgets page just closed, 77 → 78 MB 72 s later. What stays
  is mostly the allocator's fragmentation (31 MB), the General page kept on purpose, and one decoded picture of 8.7 MB.

## 2026-12-22: The widgets rebuilt (one layout, one text and one button for all kinds)

Release builds without reports, the user's own boards, on the charger at 90 %, old (0.9.4, HEAD) and new in turn (A B A B),
three rounds, medians. The app's coalition (own + GPU + billed), by URL, no pointer.

| Scenario | Old | New |
|---|---|---|
| Panel opened and closed, once (`abcpu.py`) | 219 mJ, 449 ms CPU | 213 mJ, 423 ms CPU |
| Home opened and closed 5 times | 522 mJ | 517 mJ |
| Battery page opened and closed 5 times | 842 mJ | 823 mJ |
| Home left open, 25 s | 24 mJ | 19 mJ |
| Home left open, a track playing, 25 s | 72 mJ | 63 mJ |
| Rest, closed, 15 s | 1 mJ | 1 mJ |
| Window server, home 5 times | 4.2 J, 3043 ms | 4.5 J, 3086 ms |
| Window server, battery page 5 times | 7.9 J, 3279 ms | 7.3 J, 3309 ms |

- The app and the window server: unchanged within the noise. (The window server's numbers with the panel left open and at
  rest are not given: something else on the screen moved during rounds 2 and 3, old and new alike.)
- One update's main-thread work, offscreen, in million instructions, old → new. Cheaper: a board's very first drawing
  458 → 278, a battery ring 138 → 2.7 (it no longer animates for 350 ms), a battery change on a board 135 → 7, a track
  change 16.1 → 13.5, fans 9.5 → 9.0. Dearer: a stopwatch's second 2.3 → 2.7, the timer's 2.1 → 2.5, Now Playing's
  2.5 → 3.6, System's dials 7.6 → 10.6, a board of ten opened 134 → 155. Still one frame a tick, none at rest.
- One step of a drag in Customize: a cover 64 → 48, a line 134 → 49, a play button 83 → 54, the fan's dial 132 → 52. A step of
  the title's size slider 208 → 166.
- What made it so: a time is measured once for all its figures (`TextFit`'s key has "00:00"), a readout's symbol
  changes at once (it drew itself into the next at every threshold), System's loads and the clock's face update on their own,
  and Customize's inspector goes over only the rows that show the part's size and place (`InspectorLive`).
- Play/Pause on Now Playing draws itself into the other symbol, as the Timer's button does: 25 → 80–100 million
  instructions, at a click or when playback stops.

## 2026-12-01: Clear in Dark Mode like Control Center (backdrop blur under the island)

Clear in Dark Mode now draws the island's body as what is behind it blurred (a `CABackdropLayer` with a
Gaussian blur, under the glass), the widgets on Control Center's own glass. Measured on an earlier
step of the same change (the body still glass, a 4.5 pt blur under it): ten hover openings and closings
(`ws/ws_bench.py … keep:<app> opens`, 66 s), the same release build with the blur on and off, A B A,
stopped after three runs at the user's word.

| Run | App | WindowServer |
|---|---|---|
| Blur on | 2.09 J | 164 mW (12.0 J) |
| Blur off | 2.00 J | 139 mW (10.2 J) |
| Blur on | 1.99 J | 157 mW (11.5 J) |

- The app's own energy is unchanged; the window server works ~20–25 mW (13–18 %) more while the
  island is open, blurring behind it every frame. At rest, closed, the blur layer is hidden with no
  filter and costs nothing. Only Clear in Dark Mode has it; Fade, Black and Light Mode are as before.
- Not measured again for the final look (body blur 3.8 pt, no body glass, glass on each widget): the
  body lost its glass and the blur is smaller, the widgets gained theirs.

## 2026-11-01: Monitors and screens without a notch, Settings rearranged

What this round added: the island's screen chosen (MacBook, a monitor, Automatic), the notice when a
monitor connects, the faint rest line and the fade into the drawn notch on screens without one, and
Settings' sections as switch → picture → options, the options folding away while off. Release builds,
on the charger at 100 %, each run a fresh launch with 35 s to settle (28 s for the page openings),
old (0.8.9.1, HEAD) and new in turn (A B A B), three rounds; the coalition (own + GPU + billed).

| Scenario | Old | New |
|---|---|---|
| Rest, still mouse, 30 s: Energy Impact mean | 0.28 / 0.42 (0.04*) | 0.28 / 0.30 / 0.35 |
| Mouse moving around the screen, 6 times | 3–4 mJ | 3–4 mJ |
| Passing by the notch, 6 times | 13–14 mJ | 13–16 mJ |
| Hover open and close (`hover-slow`), 6 times | 714 / 733 / 733 mJ | 691 / 718 / 693 mJ |
| Settings ▸ General | 7–9 mJ | 7–8 mJ |
| Settings closing | 44–50 mJ | 45–49 mJ |
| Settings ▸ Live Activities, first opening (page built) | median 373–401 mJ | median 529–564 mJ |

\* a run with input in it, left out.

- Rest, the mouse and the panel: unchanged. The panel kept at rest now draws nothing of its surface
  (`isHiddenAtRest`, the fade's shade drawn clear in place, not taken out): openings a little lower.
- Live Activities' first opening costs ~+40 %, once per visit (the page is kept a minute): the page is
  a third longer (Displays, Screens Without a Notch). Ablations, medians: without the line's picture
  514, without its sliders 536, without the screens' bar 562, without both sections 336–339, the
  folding rows 533 (nothing). No single part: the page's one turn is longer and more of it runs on
  the performance cores (P-core ms ~118 → ~170). Tried: the sections joined a turn later on the
  efficiency cores (`lowPowerTurn`): 636–989 mJ, the page laid out twice — reverted. Kept: the line's
  picture shares the menu bar's measured fit with Now Playing's and draws the wallpaper at the
  island's screen's size, not 2560 pt.
- Only rows that fold have the fold's layout and clip (`settingsFolded`); every other row is as before.
- Not measurable on this Mac without a monitor: the rest line (one layer, static) and the fade into
  the drawn notch (one keyframe animation on the outline's mask, render server).

## 2026-11-01: About ▸ Storage, measuring the disk

Opening Storage walks ~200 GB of files (this Mac, with Full Disk Access). Release builds,
on the charger, each run a fresh launch, 25 s to settle, then `settings/storage` by URL; old and new
in turn (A B A B), the coalition over 45 s from the opening (`ptime` probe: cpu, performance-core ms,
energy), Activity Monitor's Energy Impact read during the walk.

| | CPU ms | P-core ms | Energy | Activity Monitor |
|---|---|---|---|---|
| Before: `FileManager` enumerator + URL resource values per file, `.utility` tasks awaited from the main actor | 13 563 / 13 599 | 13 112 / 13 120 | **68.1 / 68.4 J** | 1 666 – 3 428 |
| `fts` + `stat` blocks, tasks still awaited (lifted to the awaiter's priority) | 34 680 / 10 145 | 1 003 / 9 944 | 13.2 / 48.9 J | 200 – 342 |
| `fts`, one background task awaited by nobody (efficiency cores) | 38 474 / 33 062 | 976 / 948 | **9.8 / 11.9 J** | 156 – 228 |

About 6× less. The walk takes longer on the efficiency cores (~40 s of CPU, the notch's Loading line
shows it); opened again within 10 minutes, the kept report is shown and nothing is walked.

Quicker (asked for), same release-build setup, the coalition over 100 s from the opening, the walk's
time from the app's log (`storage: measured in`), A B A B:

| | CPU ms | P-core ms | Energy | Walk |
|---|---|---|---|---|
| `fts`, one place after another (above) | 38 765 / 38 611 | 933 / 933 | 9.0 / 9.0 J | 54.7 / 54.3 s |
| Folders read in bulk (`getattrlistbulk`), one after another | 37 019 / 35 485 | 1 662 / 959 | 9.5 / 8.1 J | 51.1 / 51.3 s |
| `fts`, one place after another (again) | 38 187 / 37 627 | 906 / 887 | 9.1 / 8.7 J | 54.2 / 53.2 s |
| In bulk, four places at once (four of the six efficiency cores) | 38 250 / 37 975 | 2 140 / 2 124 | 9.4 / 9.3 J | **17.6 / 17.6 s** |

Three times quicker for about 0.4 J more; the same sizes found. The notch's Loading band is up a
third as long.

With System Data's places outside the home folder (macOS downloads, Simulator runtimes, temporary
files, swap, system logs, apps' containers with Full Disk Access), against the released 0.8.9, same
setup, A B A B (a video playing in Safari meanwhile, so both are higher than above):

| | CPU ms | P-core ms | Energy | Walk |
|---|---|---|---|---|
| 0.8.9 as released | 35 987 / 26 236 | 2 505 / 2 405 | 11.2 / 12.7 J | 17.0 / 14.6 s |
| With the new places | 32 111 / 28 641 | 3 036 / 3 169 | 11.9 / 12.7 J | 16.5 / 14.8 s |

No difference beyond the runs' spread: the new places are few large files.

The notch's "Loading" dots (30 s during the walk, app and WindowServer coalitions, A B A B):

| | App energy | App wake-ups | WindowServer energy |
|---|---|---|---|
| Dots fading (SwiftUI `PhaseAnimator`, a redraw every frame) | 9.90 / 6.26 J | 1 978 / 1 974 | 4.89 / 4.72 J |
| Dots in steps of 0.35 s (`TimelineView`), as asked: they appear and go one by one | 6.75 / 5.74 J | 346 / 358 | 4.25 / 3.99 J |

## 2026-10-31: an average day, for About's ⓘ page (worked out, not measured as one day)

Added up from the numbers below (`AppInfoEnergy`), the coalition's energy on a MacBook Pro M5, on the
charger, release builds from October 14–15, before 0.8.7's page-by-page Settings. Not re-measured on 0.8.7.

| | How much | Each | J |
|---|---|---|---|
| At rest | 10 hours | 143.4 mJ per 5 min | 17.2 |
| Hover opening and close | 50 | 73.6 mJ | 3.7 |
| Spotlight opening, close and search | 10 | 31 + 45 + 303 mJ | 3.8 |
| Standard diagnostics report | 10 | 18 mJ | 0.2 |
| **Total** | | | **≈ 25** (0.013 % of a 53.8 Wh battery) |

Not counted: the music bars following the music, the anchored window's live copy, time in Settings.

## 2026-10-30: only General kept, every other page for a minute (memory)

Asked for. Release build, on the charger, footprint as Activity Monitor's Memory column, driven by URLs.

| | MB |
|---|---|
| At rest after launch, Settings prepared (General only, Spotlight on) | 46–47 (136–141 before, ~190 in 0.8.6) |
| On Widgets, first visit / later visits | 147–148 / 107–109 |
| 68–70 s after leaving Widgets, Settings still open on General, rounds 1–3 | 75, 75, 75 |
| Spotlight on, after the gallery → switched off (+15 s) → on again (+25 s) | 54 → 49 → 50 |

- Every page's view was gone (`settings page … let go … view gone true` in the log), `leaks` found 0
  and the live objects did not grow over five rounds (497 848 → 499 246 nodes, mostly one CoreGraphics
  block of 8.7 MB per round with 0 KB resident).
- What stays after the first Widgets visit is process-wide (Swift metadata, fonts, symbols, SwiftUI's
  type tables) plus freed heap the allocator keeps: `malloc_zone_pressure_relief` gave back 32 KB,
  so it was dropped. The attribution is by class and region; not every byte was traced.
- The energy of going to Widgets (now built on every visit after a minute) was not measured.

## 2026-10-15 (night): Window Anchor's live copy at 60 frames a second, over full-screen apps

Asked for: the copy of the anchored window at least 60 frames a second (it was 30 with its app in
front, 15 behind), and on full-screen spaces too. Release builds, MacBook Air (60 Hz screen), on the
charger, a test window (`pattern`: a bar moving every display frame, or still) anchored and in
front, 20 s each, A B B A; the app's coalition (billed included) and WindowServer's.

| | before | after |
|---|---|---|
| Frames of a 60 fps window in the copy | 30 | **59–60** |
| Still window: app + WindowServer | 32.8–38.6 mW (app CPU 7–9 ms/s) | **2.0 mW** (0.5 ms/s) |
| Window moving at 60 fps: app + WindowServer | 64.0–66.0 mW | 91.1–93.3 mW (twice the frames) |

- The still window cost so much before because the copy fed itself: it lies over the real window,
  so each frame it showed counted as a change of the window and came back as the next frame, at the
  stream's full rate. A frame equal to the shown one is now left out (`MirrorOutput.difference`),
  which ends the loop; a still TextEdit window shows ~4 frames a second (its cursor).
- The whole frame is compared: the stream's changed rectangles are only where to look first. A first
  version that compared only inside them left out Safari's frames (the user saw it stutter).
- Over a full-screen app the real window is on another space, and the stream sends it 60 times a
  second whether it changed or not: Safari anchored, a full-screen app in front, 18.9 mW app + 69.8
  mW WindowServer (8.8 + 80.1 without the comparison). Before, the copy was not there at all.
- So over a full-screen app, once only unchanged frames have come for 0.5 s, the stream is asked
  for 10 a second, and for the full rate again at the first change (`AnchorMirror.quietRate`).
  The stream then sends ~3 unchanged frames a second and a changed one at once: the burst
  pattern's first change was on screen 15–17 ms after it was drawn (20–21 ms at the full rate), the
  next frame at the full rate again (~20 ms). Same build, `NI_ANCHOR_QUIET_FPS=0` against the
  default, A B B A, a full-screen Claude in front, 20 s each:

  | | always the full rate | quiet at 10 a second |
  |---|---|---|
  | Still window | 80.7 mW (app CPU 35.8 ms/s) | **36.7 mW** (8.9 ms/s) |
  | 3 s still, 2 s moving | 95.3 mW (39.7 ms/s) | **86.0 mW** (26.2 ms/s) |

- Safari draws no video into a window that is not on the space in front: over a full-screen app the
  copy shows a YouTube video black (the page itself stays); Picture in Picture is Safari's own way.
- Something else changing under the window (a video playing in a window behind it) makes the stream
  send the unchanged window at full rate too: measure with nothing else moving there.
- Asked for exactly the screen's rate, the stream dropped 2–3 of 60 frames (one arriving a hair
  early); it is asked for twice the rate and shows them all.
- `NI_ANCHOR_FPS=<n>` caps the stream, `NI_ANCHOR_COMPARE=0` puts every frame in,
  `NI_ANCHOR_QUIET_FPS=<n>` sets the quiet rate (0: none); `NI_TRACE=1` logs frames shown and left out
  and how soon a change after a quiet spell was shown.

## 2026-10-15 (evening): nothing of Siri kept while macOS's Spotlight is the one ⌘Space opens

Asked for: with "Replace macOS Spotlight" off, Siri's app list, the gallery's icons and the read
lists are not read ahead after launch and go 10 s after Siri closes (`AssistantModel.keepsLists`).
Release builds without reports, `NI_NO_PREPARE=1` (Siri alone), the setting off, 2 rounds each.

| | before | after |
|---|---|---|
| 60 s after launch | 23 MB | **18 MB** |
| 15 s after the gallery closed | 34–35 MB | **26 MB** |
| The gallery opened again 15 s after a close (median) | 369 mJ | 797 mJ |
| Siri opened again 15 s after a close (median) | 45 mJ | 570 mJ |

- What stays after a use (+4.8 MB of heap, 2 min later): Swift metadata, ICU's Unicode sets,
  Objective-C method caches, SF Symbols' paths — the runtime's and the system's own, read once.
- An opening costs more with the setting off; it is the setting for someone who does not open it.

## 2026-10-15 (afternoon): About, Spotlight and Live Activities built only when gone to

Asked for: the three seldom visited Settings pages are not built ahead or kept; each is built when
the user goes to it and let go once Settings has closed. General and Widgets stay built ahead.
Release builds without reports, MacBook Pro M5, on the charger, two builds in turn.

| | before | after |
|---|---|---|
| At rest, Settings built ahead, 4 min after launch (4 rounds, no use of the island) | 186–187 MB | **136–141 MB** |
| After going to About and Spotlight and closing Settings (one run) | — | 147 MB |
| Launch and preparation, first 240 s (4 rounds, median; noisy) | 3171 mJ | 2910 mJ |
| Going to General, About, Spotlight, Live Activities and closing (3 rounds × 2, median) | 168 mJ | **1124 mJ** |

- The last row is the price asked for: the three pages are built in the turn they are gone to
  (~1 J for all three). Everything else costs the same or less (preparation −35 % CPU).
- Kept 30 s after Settings closes (asked for): About opened again within 10 s of closing, 85 → 67 mJ
  (median, 2 rounds × 2), CPU 308 → 157 ms. The memory stays up for those 30 s, then goes as before.
- Rounds the user touched the island in (14:41–14:46) were measured again; each round is checked
  for island changes in the log.

## 2026-10-15 (night): the clipboard's look at rest; Siri AI's conversation read in its own part

Release builds without reports (`NO_REPORTS=1`), MacBook Pro M5, on the charger, nobody at the Mac.
Energy = the coalition's (own + GPU + billed), two builds in turn ABBA (`abbuild.py`, scratch):
"old" = 0.8.6 as released, "new" = this night's.

| | old (0.8.6) | new |
|---|---|---|
| At rest, 5 min, launched with `NI_NO_PREPARE=1` (6 rounds, median) | 173.5 mJ | **143.4 mJ** (−17 %) |
| Panel opened and closed (`open?page=home`, 6 rounds × 5) | 72.9 mJ | 72.6 mJ |
| Hover open and close (6 rounds × 5) | 73.8 mJ | 73.6 mJ |
| Memory at rest after two soak cycles (2 rounds) | 200–201 MB | 200–201 MB |

- **The clipboard's look** (`PasteboardWatch`): the change count is read on a queue of its own at
  background quality of service (an App Hang on a Mac short of memory had it on the main thread),
  every second while the Mac is used, every five after a minute without input, every thirty after
  ten; the Clipboard list looks again as it is shown. With only the queue moved (still every five
  seconds) the rest was 11.5 against 10.7 mJ per 90 s (8 rounds): the thirty-second pace is what
  made it less than before.
- **Siri AI's conversation** (`SiriHandoff`): every read of Siri AI's window walked all of it
  (~470 elements: the sidebar, the toolbar) — 919 Accessibility calls and 217 ms each time, one
  every 300 ms while an answer came, Siri AI answering each call. Now only its conversation view
  (`innerChatSessionView`, 17 elements): 35 calls, 1.4 ms (measured on Siri AI's live window).
- A busy Mac (`hang.py`, 10 cores at utility, `memory_pressure` at warn): longest main-thread turns
  by phase the same as 0.8.6 — Settings 347–364 ms (0.8.6: 356–368), the panel ~110 ms, none over
  a second (one 468 ms launch turn in the first run, right after a build; 106 ms when run again).
- A diagnostics report now (telemetry build, measured around `diagnostics/periodic`): the hourly
  standard one ~18 mJ (58 ms CPU); a detailed one, every section, ~250 mJ (1.3 s CPU, efficiency
  cores) — not the ~21 J of October 9, before the slow sections were kept between reports. At rest
  the island itself took 2.6 mJ in 20 minutes once the launch had settled.
- Tried and dropped: a gallery card drawing its kept thumbnail from the first frame (no icon
  first): less CPU (300 against 326 ms) but more energy (48.2 against 43.5 mJ a shelf opening,
  6 rounds) — the thumbnail drawn through the opening's frames instead of the icon.
- Tried and dropped: skipping a file search when a shorter query of the same scope had found
  nothing. Typing a sentence at 350 ms a letter cost the same with and without it (464 / 458 mJ;
  a nonsense sentence 210 / 215 mJ): searches that find nothing are cheap, and the costly first
  letters are already stopped by the next keystroke.

## 2026-10-14 (night): where Settings' memory is; the gallery's pictures in one graph (measured, not kept)

Release build 0.8.6+, MacBook Pro M5, on the charger. Memory = footprint (`top`'s MEM), fresh launch each.

| Memory | |
|---|---|
| The island alone (`NI_NO_PREPARE=1`, 90 s) | 23 MB |
| + General / + Live Activities / + About | +23 / +19 / +11 MB |
| + Widgets | **+100 MB** |
| + Spotlight | +28 MB |

`MallocStackLogging=lite` and `malloc_history -allBySize` (only malloc and `mach_vm_allocate` leaves:
`mmap` is clean file memory): 88 MB of the allocations under the gallery cards' own hosting views
(`WidgetPreview`, 54 graphs of their own), the 1800 px wallpaper ~11 MB (its window-server copy
counted once by `AliasTrim`), LaunchServices' store 13 MB after `FileManager.displayName` in
`AssistantSearch.diskApps`.

The 54 pictures in the gallery's own graph instead (`NI_GALLERY_SHARED=1`, no fade-in), A = as shipped:

| | A | B (one graph) |
|---|---|---|
| Widgets page open (only page) | 134–137 MB | 126–127 MB |
| Settings closed, kept (only Widgets built) | 119–121 MB | 122 MB |
| At rest, Settings built ahead (3 rounds, 2 min each) | 188–189 MB | 196–197 MB |
| Widgets opened, built on opening (`abcpu.py`, 5 rounds) | 6726 mJ | 5964 mJ |
| Widgets reopened, kept (4 rounds × 3, noisy: the Mac was busy) | 468 mJ | 340 mJ |

- Without the pictures' content (`Color.clear` in their hosts, measuring only): the Widgets page
  open 106–107 MB against 135, closed 102 against 120–121: the 54 pictures' own content is ~28 MB
  open, ~19 MB kept. The rest of Settings' ~175 MB is what a SwiftUI form costs on macOS 27: a
  test app with one grouped `Form` of N rows (`formcost`, scratch) took ~300 KB a row of plain text
  and ~700 KB a row with a native switch (80 switches: +11 MB of IOSurfaces, one per switch), so
  Settings' ~200 rows are most of it. Nothing of the app's own to cut there without dropping
  native controls or not keeping pages built. `MADV_FREE`d heap ("Reclaimable") is not in the
  footprint (test: 64 MB freed in one piece left 16 MB counted), so it is not that either.
- One graph is cheaper to build and reopen but holds more at rest (a hosting view of its own is
  taken out of the window with Settings closed: its layers go; the gallery's graph keeps them).
  Not the memory lever: the pictures' own content is. Kept as A; the switch stays for measuring.

## 2026-10-14: memory counted once, the kept panel at rest, Siri's first search, openings measured

Release builds, MacBook Air M5 (16 GB). Energy = the coalition's (own + GPU + billed), as Activity
Monitor counts it, by the real pointer and keys (`ws/moused`: hover, ⌘Space with its modifier event,
typed letters), fresh launch each, 40 s to settle. Memory = the footprint (Activity Monitor's Memory
column). On the charger unless "battery simulated" (`NI_POWER=battery`).

### Memory

| | before | after |
|---|---|---|
| At rest, Settings built ahead | 210–218 MB | **188–192 MB** |
| At rest after a use soak (openings, Siri, gallery, Settings ▸ Widgets, 8 rounds) | — | 196 MB, flat from round 2 (no leak) |
| The user's own copy after 19 minutes of use | 239 MB (peak 248) | — |
| Peaks while used (Siri typing, the gallery) | 210–216 MB | 205–211 MB |
| macOS's memory warning (`demo/memorypressure`) | — | Settings let go: 205 → 88 MB; built again when opened |

- **Counted twice** (`AliasTrim`). SwiftUI's attribute graph grows its node table by mapping the
  same memory again at a larger place and leaves the old place mapped (`vmmap`: "AttributeGraph
  Data (old mapping)"); macOS charges a page once for every place it was touched through. A test
  program: 64 MB touched read 65 MB, 129 MB once read through a second mapping (`mach_vm_remap`)
  or a copy-on-write copy (`mach_vm_copy`), 65 MB again after the extra place was mapped onto itself
  (overwrite, shared). With Settings built six old places held 19–21 MB; mapped onto themselves at
  rest they stay at 0 KB (nothing reads them again). Only a place wholly covered by another kept
  mapping of the same memory is touched: the same call on memory mapped once took 64 MB out of the
  count while it stayed in memory — a number that says less than the truth, never used.
- **Siri's icons** were read from their cache file into the heap and their pixels copied again
  (~6.4 MB for ~400 icons, `malloc_history`); the file is mapped now and the picture points into
  it (clean pages, not the footprint): soak at rest 201 → 196 MB.
- Where the rest goes (`malloc_history`, `heap`, ablations): Settings' kept pages ~90 MB of heap
  (Widgets ~104 MB of footprint: gallery 51 — 56 cards 29, live previews 22 —, stage 21, Top Bar
  11.5, Size 3.4); the wallpapers 11 MB (held by the kept pages' layers); the kept panel at rest
  ~6 MB. The allocator holds ~36 MB of freed heap at times; `malloc_zone_pressure_relief` gives
  back 0 KB on macOS 27.0.1 (tried at rest after openings and after Siri).
- Tried and left out: the gallery cards' icons as pictures drawn once (the 6 MB they cost is the
  SF Symbols' own caches, loaded either way: 104 → 103–105 MB); the file search over the home
  folder or the whole Mac with a client-side filter (4.7–5.3 J for one letter, worse).

### The panel kept at rest

At rest with nothing to show, the island took its content stack away — and the panel's kept page
with it (`IslandContentStack.keptPage`, "kept for 10 s"): every opening from an empty notch built the
whole panel again, the system's page picker too (found by logging the picker's `viewWillMove`, then
the views' `onAppear`/`onDisappear`: the stack left 0.5 s after each close). Now the stack stays,
unseen (opacity 0 under the rest's own hit target), for as long as the page is kept — ten minutes
instead of ten seconds.

| By the real pointer | before | after |
|---|---|---|
| Opening, warm (charger) | 47–53 mJ, P-core 20–28 ms | **14–15 mJ**, 0 ms |
| Opening 35 s after the last close | 50 mJ | **16 mJ** |
| Eight hover openings in eight seconds | 437–479 mJ, worst 1 s 66–73 | **179–206 mJ**, worst 1 s 30–38 |
| The same, battery simulated | — | 152 mJ, worst 1 s 26 |
| First opening after a launch | 88–92 mJ | 89–91 mJ (unchanged) |
| Close | 10–19 mJ | 12–20 mJ |
| Five volume banners with the panel kept | 42 mJ | 64 mJ (~4 mJ a banner: it goes over the hidden page) |
| Memory at rest with the panel kept | — | +5.7 MB |

The page picker alone is ~35 % of an opening that builds the panel (ablation, `NI_EXP_NOPICKER`,
A B A B: warm 50 → 33 mJ, eight openings 440 → 300): kept, it is no longer rebuilt. Checked
against the old path: the rest and the open panel the same pixels (screenshots, max 1/255), the
growth the same curve (screen recordings over a still backdrop: the island's area and height
per frame).

### Siri

| By real keys | before | after |
|---|---|---|
| First search after a launch ("saf") | 1770–1884 mJ (billed 1435–1492), Activity Monitor ~1800 | **650–940 mJ** (billed 400–640) |
| First search "dik" (files found) | 553 mJ | 387 mJ — the same six files, in the same order |
| One letter, then a pause | ~1.3 J (billed ~1.1 J) | the same (see below) |
| Siri open / close / ⌘Space spam ×6 | 31 / 40–50 / 204 mJ | the same |
| App gallery in / back out (⌘1, Esc) | 172 / 146 mJ | the same |

- Where a first search goes (ablations, one source left out at a time): the file search is all of
  it — without it 215 mJ (billed 37); Spotlight's app query, the dictionary, the language
  recogniser, the icons, the switches' states and the lists 0–150 mJ each. Spotlight's file query
  `kMDItemDisplayName == "s*"cdw` over Desktop, Documents and Downloads takes ~460 ms in its daemons
  (`mds`, `tccd` ~160 mJ), billed to the app; scoped wider it is worse (1.1–2.4 s).
- The query was synchronous: the next letter could not stop it, and every keystroke's query ran to
  its end. Gathered in steps now (`MDQueryExecute` without `kMDQuerySynchronous`, its run loop
  turned in 10 ms slices) and stopped (`MDQueryStop`) once the user has typed on; the rows shown
  are the next query's, as before. A single letter typed and left still costs Spotlight its ~1 J:
  starting the file search later for one letter would delay every row, so it was left.
- The gallery's transitions are SwiftUI's own frames (~7 ms of the main thread each for ~25
  frames, `LazyVGrid`'s placement redone as the outline's clip moves): not changed.

### Settings from the gear (real clicks)

General: open 120–140 mJ, close 61–65. Widgets: open 235–312, close 107–122 — its live pictures
(the gallery's previews, the stage's island) are put back in the window at each opening and taken
out at the close (`pausesWithSettings`), as decided before. Ordering the window in lays the shown
page out (`_setUpFirstResponderBeforeBecomingVisible`: ~57 ms a time). Not changed.

### A busy Mac (`hang.py`, guarded, one round)

| | longest main-thread turn |
|---|---|
| Ten cores at utility | 356 ms (Settings' first opening), no turn over 1 s |
| The same with macOS's memory warning | 356 ms |
| No load | 951 ms (a preparation step at background, ended by the watch when needed) |

### Diagnostics

`OpeningMeter` reads the app's energy plus what was billed to it around every opening (panel with
the page kept or built, Siri, Settings, closing) and every Siri search: the report lists each kind's
count, median and worst tenth, and sets the panel's, Siri's and Settings' openings and Siri's costliest
searches against the reference (`openingMJ`, `siriOpeningMJ`, `settingsOpeningMJ`, `siriSearchMJ`).
Memory: the heap in use against what the allocator holds, what `AliasTrim` counted once again, and
the footprint floor's growth an hour at rest (`memoryGrowthMBPerHour`, from the 10-minute samples'
hourly lowest; 8 MB/h is a leak whatever the reference). `demo/state` logs them. Read live on this
Mac: kept openings median 8 mJ, built 85, closing 17, Siri's three searches of "saf" median 303 mJ,
worst 658.

### Measuring traps found

- ⌘Space by a posted key needs the modifier's own event first (`flags cmd`, the key, `flags`):
  the tap only listens for keys while the modifier is held. A ⌘-combination posted while Siri was
  not open went to the frontmost app.
- A second Esc after leaving the gallery only folds the suggestions away: Siri stays open, and the
  next ⌘Space closes it.
- `screencapture -V` writes 60 frames a second whether anything changed or not; compare frames by
  time from the hover, over a still backdrop (`frames/backdrop`), not by change.

## 2026-10-13 (late evening): the island on a busy Mac; the page switch and the content's swap on the render server

Release builds, MacBook Air M5 (4 performance and 6 efficiency cores, 16 GB) on the charger at
85–90 %, the battery simulated where said (`NI_POWER=battery`). `mediaanalysisd` ran at ~200 % the
whole evening (load average 2–6), so only numbers taken back to back compare. Energy = the
coalition's (own + GPU + billed), as Activity Monitor counts it.

### The hang reports, and the island with every core taken (`Scripts/perf/hang.py`)

Sixteen "App Hanging for at least 2000 ms" reports came from one Mac between October 10 and 13 (a
MacBook Pro 14" M5, 16 GB: six `xcodebuild`s, a simulator, 125–390 MB of memory free at each of
them). Their stacks stood at arbitrary cheap places (`strcasecmp`, a lock being released) under
`MainThrift.lowPowerTurn`: Settings being built ahead, the panel's other pages, Settings' close.
At background quality of service the main thread gets what the efficiency cores have left — on
that Mac, nothing. Reproduced here with `hog` (threads spinning at a given quality of service) and
a tour by URL (launch and Settings' preparation, the panel and its pages, Settings, Siri); the
longest main-thread turn of the tour, from `NI_TRACE`:

| cores taken | as before (`NI_THRIFT_UNGUARDED=1`) | now |
|---|---|---|
| 10 at utility, begun 2 s before the launch | **the main thread stood for the whole 60 s tour**: no URL was answered (sampled: `lowPowerTurn` → `SettingsWindow.prepare`, the reports' stack) | 524 ms (the launch's own turn), 67 ms after it; one stretch ended 94 ms in |
| 14 threads at default, just begun | **27.8 s** in the panel, **8.1 s** in Settings | 352 ms; one stretch ended 64 ms in |
| 10 at user-initiated, just begun | | 325 ms; one stretch ended 61 ms in |
| 10 at utility for 90 s before the launch (the load average knows) | | 390 ms (Settings' first opening, built then); nothing lowered |
| 10 at utility, the real pointer hovering and clicking the gear | | 348 ms |
| none | preparation steps of 2476, 358, 410, 742, 281 ms at background | 588, 159, 165, 751, 373, 911 ms; no stretch ended in 22 lowered turns (no false alarm) |

Run again on the final build (`busyShare` 0.9, below): ten at utility just begun — as before 2173 ms
(four turns over a second, Siri's 1116 ms), now 347 ms with two stretches ended 94 and 95 ms in;
eight at utility for 90 s — 355 ms; ten at utility with macOS's `memory_pressure -l warn` beside
them — 359 ms; quiet again afterwards (the daemon still at 200 %) — the longest step 565 ms, one
stretch ended 94 ms in (the efficiency cores were the daemon's just then: the watch doing the
gate's work at a load the average lets through).

What changed:

- **Nothing is lowered on a busy Mac** (`MainThrift.canLower`): every lowering asks `SystemLoad`
  (the load average past 90 % of the cores, or macOS's memory warning), not only Settings'
  preparation as since 0.8.5.2. The work then runs in its own turn at the thread's own priority.
- **A watch from outside** (`ThriftWatch`): while the main thread is lowered and in a turn, another
  thread reads its CPU time every 30 ms (`thread_info`); what the thread missed while it wanted to
  run adds up, fading (`StallMeter`: two readings with nothing, or four with a third of a core),
  and a quarter of a second blocked counts too. Then the main thread gets an override to
  user-interactive (`pthread_override_qos_class_start_np`), the stretch is called off, and nothing
  is lowered for 30 s. `thrift_watch.c` is the same in forty lines: 2 s of work at background beside
  ten busy cores took 10.2 s, 1.95 s with the override.
- **The pointer and the keys end unattended work at once**: for stretches nobody is at the Mac for
  (Settings built ahead, teardowns after a close) the watch also looks where the pointer is, and
  the volume, brightness and ⌘Space taps and the volume listener call `ThriftWatch.demand()` from
  their own threads. On a quiet Mac a hover or a volume key during a preparation step waited for
  the step's end before (up to 2.5 s); now the rest of the step runs on a performance core.
- **Settings' first preparation step is the shell and the sidebar only** (`showsPage: false`): with
  Widgets as the page Settings opens on it was one turn of 2.5 s at background on a quiet Mac —
  itself a "hang" by the reports' measure. The longest step now is ~0.9 s (a whole page; cut short
  by the pointer or a key).
- **Settings is not built ahead while memory is tight** (macOS's warning now, or within five
  minutes: `SettingsWindow.isMemoryTight`), said once in the log instead of every ten seconds; on a
  Mac that is only busy it is built, at the thread's own priority (waiting for the load to end, a
  Mac that builds all day never had Settings ready, and its first opening built it under the click).
- `Thrifty.runInBackground` uses the utility queue on a busy Mac (Settings' wallpapers read ahead).
- `SystemLoad.busyShare` 0.6 → 0.9: at 0.6 the photo-analysis daemon on two efficiency cores with
  the usual apps beside it (load average ~6 on ten cores) already counted as busy, and nothing was
  lowered all evening on a Mac with cores to spare. The watch covers what the average lets through
  (the "just begun" rows above are that case).

Not solved: a page of Settings is still built in one turn (0.4–0.9 s at background on a quiet Mac);
Settings' first opening on a Mac too short of memory to build it ahead is ~0.4 s under the click.

### The panel's page switch on the items' own layers (`PanelPageMotion`)

SwiftUI animated the switch frame by frame (the incoming page's slide and fade, the outgoing
one's fade). Now SwiftUI makes the change at once and each item's layer carries it: an explicit
animation from where the item was to whatever its layer is then set to, same curve and length.
Compared frame by frame from screen recordings (`screencapture -V`, AVFoundation, `pixels stats`
from frame to frame): one smooth curve, the charts in step with their labels.

| | by SwiftUI (`NI_LAYER_MOTION=0`) | on layers |
|---|---|---|
| Main thread a switch (URL, `NI_TRACE` turns over 1 ms) | 90–95 ms in ~17 turns | **37 ms in ~3** |
| Two switches, energy (`abcpu.py`, 3 rounds, medians) | 187.0 mJ, CPU 216 ms | **155.5 mJ, CPU 109 ms** |
| Twelve switches by a two-finger swipe (`stress.py page-swipe`, old build / new build, battery simulated) | 379, 346 mJ; worst 1 s 72, 68 | **156, 107 mJ; worst 1 s 49, 12** |
| The same on the charger | 335, 338 mJ; worst 1 s 62, 66 | **137, 140 mJ; worst 1 s 42, 42** |

What it took to look the same (each seen frame by frame first):
- A page draws part of itself only once shown (the battery's charts: 60–80 ms over two or three
  updates). SwiftUI's animation, driven by the thread that was busy drawing, stood still meanwhile;
  the render server did not, and the charts came in three frames late at full strength. So every
  item is held as it was until the shown page stops getting items (12 ms after the last update that
  brought any, 0.15 s at most where none comes), then all start together; a later item joins where
  the others are.
- An explicit `CATransaction` begun and committed inside SwiftUI's update sent the half-drawn page
  to the screen at once: none of our own.

### The content's swap on the items' own layers (`ContentSwapMotion`)

Where the swap between a pill, a banner and the panel is a plain cross-fade (on battery, in Low
Power Mode, into Siri) SwiftUI faded it for 0.1–0.18 s frame by frame. Now it swaps at once, keeps
what leaves in the tree, unseen, until the fade is over (`IslandModel.contentSwap`), and the items'
layers fade from how they were drawn to what SwiftUI made of them. On the charger the blur-replace
is SwiftUI's as before.

| pill → panel → pill, 1.4 s each (`abcpu.py`, battery simulated, 3 rounds, medians) | by SwiftUI | on layers |
|---|---|---|
| Energy a cycle | 178.0 mJ | 174.8 mJ |
| Main-thread turns over 1 ms / their time | 37 / 229 ms | **18 / 182 ms** |

With a banner in the cycle too (pill → panel → pill → the charging banner, three rounds, medians):
on layers 396.5 mJ in 38 turns, by SwiftUI 382.6 mJ in 70 turns, and the charger's blur-replace
(SwiftUI's) 421.3 mJ in 73 turns — the blur is ~25 mJ of a 420 mJ cycle, inside the rounds' spread
(266–457), so moving it to the render server too would save turns, not energy.

The energy is the same within the rounds' spread (the frames SwiftUI drew were short ones on the
efficiency cores); half the main thread's turns are gone, and the fade no longer waits for that
thread. `withoutAnimation` for SwiftUI's side looked like a far larger saving (141 against 271
turns) and was wrong: it also stopped the views' own animations — Liquid Glass's black coming in
over a close popped in at once. `Transaction(animation: nil)` leaves those alone.

### Old build against new, by the real pointer (`stress.py`, test copies, A B A B)

Energy in mJ, two rounds each (old, old → new, new):

| | battery simulated | on the charger |
|---|---|---|
| One hover opening | 111, 106 → 106, 67 | 101, 104 → 107, 99 |
| Hover every 2.2 s, 8 times | 571, 556 → 536, 556 | 558, 545 → 554, 560 |
| Hover every second, 12 times | 620, 611 → 624, 602 | 628, 623 → 623, 615 |
| Pages swiped, 12 switches | 379, 346 → **156, 107** | 335, 338 → **137, 140** |
| Settings from the gear, closed by a click outside, 3 times | 834, 1025 → 922, 873 | 938, 946 → 879, 787 |
| Rest, 20 s (Energy Impact, mean) | 1.8, 2.2 → 1.4, 1.3 | 1.8, 1.6 → 1.3, 1.3 |

Opening, closing and Settings cost what they did (their spread is the system's billing: 49–152 mJ
of a Settings round); the watch's readings show as wake-ups while the thread is lowered (Settings
from the gear: ~330 → ~470 for three rounds) and not in the energy.

### Tried and left out

- **Siri's field, list and gallery on the render server** (the table's third row): the room changes
  sent through the outline's mask with the glass body's own layers given the outline's frames
  (`bounds`, `position` keyframes on the eleven layers of the body's size). Photographed held
  mid-move over the checkerboard (noise 0.000): in one move the glass was gone altogether and
  Siri's content sat low; in the fade style the black is drawn for the held, larger outline — an
  all-black island until it lands (as `Motion.surfaceFollowsOutline` says). One keystroke also sets
  off three moves (field → 7 rows → 8 rows → the list, as the sources answer). SwiftUI's as before;
  the experiment is kept as `refs/backup/siri-glass-experiment`.
- **The panel's other pages built only when switched to** (instead of 0.8 s into every opening,
  torn down a second after the close): 230 against 261 mJ for an opening of 2.5 s, inside the
  rounds' spread (162–270). Left.
- **A `CATransition` for the swap** cross-dissolves the whole layer, the growing glass with it;
  **a layer of its own for a page** (`clipped()`) moves the legibility halo from each text to the
  group.

### Measuring traps found

- CPU ms across the two kinds of core mean nothing (the same turn is ~3× the ms at background), and
  a compile just before a run raised the load average past the gate and turned the comparison
  round: 254 against 1159 ms for the same variant. Energy, A B A B, from a calm Mac (`CALM`).
- Settings given up or never built is built again after the panel's next opening: background turns
  of 0.4–1.7 s in the middle of the next measurement. `NI_NO_PREPARE=1` now stops that too.
- A URL arriving while such a turn runs waits for its end (it comes in on the main thread); the
  pointer and the keys do not, now.

## 2026-10-13 (evening, on the charger): Fan Control's animations on the render server

Release build, MacBook Air M5 on the charger, simulated fans (`NI_DEMO_FANS=1`), the panel opened
and pinned on the page with Fan Control (12 × 3, an 11 s graph) by `open?page=page.<UUID>` + `pin`,
15 s measured from 3 s after the opening, two rounds each, A B A B from fresh launches (25 s settle).
mW = the coalition's energy (own + GPU + billed) a second; CPU = ms a second. Medians.

| | app | app CPU | WindowServer | WindowServer CPU |
|---|---|---|---|---|
| Dials animated by SwiftUI (as before; `NI_EXP_SWIFTUI_RINGS=1`) | 16.9 mW | 55 ms/s | 251 mW | 367 ms/s |
| Dials as Core Animation layers (`RingLayers`) | **4.1 mW** | **21 ms/s** | 296 mW (noise: 247–344) | 361 ms/s |
| The graph's slide on (as now) | 4.1 mW | 14 ms/s | 255 mW | 352 ms/s |
| The graph's slide off (`NI_EXP_NO_SLIDE=1`: a step at each reading) | 3.2 mW | 18 ms/s | 93 mW | 231 ms/s |

- **The dials.** Each reading glided the fan's and the chip's fills for 0.6 s as SwiftUI animation:
  every frame a SwiftUI update in the island's glass container (600 ms of the main thread in 0.8 s
  for one change in a debug build). As layers (`strokeEnd`, the bead along the arc, the colour) the
  glide runs on the render server: the app's energy a quarter, its CPU 40 %.
- **The graph's slide** costs the window server ~160 mW and ~120 ms/s while the panel shows a short
  graph: the whole graph layer moves at the display's rate. The app does nothing meanwhile (one
  drawing a reading). A step under 2 pt (a long graph) is not slid.
- **The slide made a short glide** (0.35 s, soft at both ends, then still until the next reading),
  the user's pick: the window server 250 → 156 mW, 355 → 266 ms/s (two rounds each, continuous
  build vs glide build, same setup); the app 3.6 → 5.0 mW (within its rounds' spread, 2.5–6.4).
- The minimum's dotted line gliding as SwiftUI animation was another 300 ms of the main thread in
  0.8 s (debug build): a layer too now.
- `open?page=` lowercased the page's name, so the user's own pages (`page.<UUID>`, stored with
  capitals) could not be opened by URL: as given first now.

## 2026-10-13 (night, on the charger, battery simulated): memory after Settings, the charger's 3900

Release builds, MacBook Air M5 on the charger; battery behaviour simulated with `NI_POWER=battery`
(the whole island then works as on battery). Old = 0.8.5.1 (44), new = this night's commits, back to
back from fresh launches. Activity Monitor's 1 s Energy Impact = the coalition's energy (own + GPU +
billed), read with `meter.py`/`rest.py` (Activity Monitor itself could not be driven: no permission
granted that night).

| | old | new |
|---|---|---|
| Memory after Settings was used and given up (charger) | **253 MB** (Settings never freed) | **78–82 MB** |
| Settings opened from the gear after it was given up (charger, Widgets page) | **3865** (4.1 J, 929 ms P-core) | does not happen while the Mac is in use (kept); ~450 the first time after a return |
| Build ahead after each notch opening once given up (charger, every 15 min of non-use) | 150–860 for ~8 s | only after a return to the Mac (lock / sleeping displays): 130–320 for ~8 s |
| Settings built ahead after launch (total) | ~2.3 J | ~2.1 J (peak second still 500–900) |
| Memory with Settings built (either source) | 209 MB | 209 MB |
| Hover open, single (battery / charger) | 95–118 / 91–115 | same (90–114) |
| Hover spam, 1 open a second | 85–95 | same |
| Settings from the gear on the Widgets page (kept, battery) | 280–355 (mean 316) | 152–299 (mean 204) |
| Settings from the gear, first after a launch; close | 530–670; 140–240 | same |
| Siri ⌘Space open / close / spam | 26–42 / 16–67 / 33–98 | same (noise) |
| Hover across the open panel / page swipes (battery) | 7–22 / 39–46 | same |

- **The leak.** `GlassSlide.lastPress` kept the window of the last click in a static, strongly:
  Settings given up after it had been clicked stayed alive with every page (heap: one
  `SettingsSurfaceView`, 1.6 M nodes, 190 MB). `leaks --traceTree=<address>` named the static. Its
  wallpaper pictures (`WallpaperLibrary`, ~12 MB, found with `MallocStackLogging=lite` +
  `malloc_history`) go with it now too.
- **The charger's 3900.** Given up after 15 minutes unused, Settings was built again in the gear
  click's own turn when next opened (the Widgets page: SwiftUI layout ~75 %, the key view loop
  ~16 % of it), or ahead after the next panel opening, at 150–860 a second for ~8 s. On the charger
  it is now kept while the Mac is in use and given up 2 minutes into a locked session or sleeping
  displays, built again ahead once someone is back; on either source it goes when macOS reports
  memory pressure. `demo/power`, `demo/away`, `demo/memorypressure` simulate the three switches.
- **A step at background priority is followed by AppKit's display cycle at full priority** (the
  frames after it lay out and draw what it changed): ~25 turns of 8–56 ms per launch preparation.
  `MainThrift.lowPowerTurn(holding:)` keeps the thread at background until they have run (counted
  from the end of the step: steps take 350–550 ms), handed back when the pointer comes onto the
  island. Wallpaper decoding for an unseen Settings goes to the background queue.
- **Background turns still spend performance-core time**: Settings' close is one 143 ms turn at
  background with ~50 ms on a performance core (P ms per 0.1 s with `pms.py`-style coalition reads).
  Starting the turn a frame later (to let queued higher-priority work drain) changed nothing.
- **Where a hover opening goes**: one 69 ms turn at the click/hover priority, 35 ms of it on a
  performance core ≈ 85 mJ of the ~100; the hover delay's prewarm and the later page builds run on
  the efficiency cores. An opening within 10 s of the last close reads 66–73 (page kept), a cold one
  101–120.

- **The gallery's previews stayed empty** when Settings ▸ Widgets was opened while Settings was
  being built (~9 s after a launch, or after a return to the Mac; the old build too): each card
  slept until a slot taken as it appeared, 120 ms apart while unseen, and kept that pace once
  Settings was open. One pump now hands out the turns at the pace of the moment
  (`GalleryPreviewQueue`).
- **Kept Settings at rest** (charger, after 8 openings): 208–209 MB, flat; Energy Impact mean 0.02.

- **The gallery's pictures no longer rebuild the key view loop** (`PictureHostingView`): SwiftUI
  builds the window's loop again, over the whole window, for every hosting view that enters it;
  the ~55 previews put back as Settings opens on the Widgets page did it ~55 times. Opening
  Settings on the Widgets page 280–355 → 152–299 (mean 316 → 204, battery, A B A B with
  `NI_EAGER_LOOP=1` on the same binary); Settings ▸ Widgets clicks 5–10 % lower. Tab reaches the
  same controls (`tabtest.py`, `tabtest2.py`: picks, page switches and a 16 s lapse).
- **The panel's page picker is ~30 % of every opening** (ablation, `NI_EXP_NOPICKER`, A B A B):
  cold open 104–125 → 83, warm open 67–70 → 44–47, hover spam 83–99 → 63–66 a second
  (performance-core ms 306–349 → 184–191). Its re-measuring probe is not the cost (left out: no
  change); the system's segmented control itself is: open, the island's window holds one
  (`demo/segments`), closed none — SwiftUI takes it out when the window shrinks to the notch, and
  makes its glass layers again at every opening.
  The largest lever left for the island; not changed this night (the look must stay).

### Tried and left out (A B A B)
- The key view loop for every hosting view: with the window's `autorecalculatesKeyViewLoop` on,
  picks and modes in Settings ▸ Widgets went 424 → 275, but Tab steps differently. Built once
  after a batch (every or only the top-level hosting views' `viewDidMoveToWindow`), or only when
  Tab is pressed (with or without clearing AppKit's links first): a search field then kept the
  keyboard on Tab, and the rebuild cost 30–60 ms.
- Settings' paused pictures hidden in place instead of taken out of the window: the close got
  worse (150–175 → 230–250).
- Background turns started a frame later (to let queued higher-priority work drain): no change.
- The segmented bars' widths no longer set again when unchanged (kept: harmless, no measurable
  change).
- **Measuring trap**: in zsh, `for v in "a" "b NI_X=1"; do set -- $v` does not split `$v`, so the
  switch never reached the app; three of the night's first "no effect" results came from that.
  Pass switches as separate arguments of a function call.

## 2026-10-11 (afternoon, on the charger): the Timer's ruler as layers, memory on the charger

Real trackpad-like swipes and drags (`ruler.py`, `ws/moused`), release builds, music playing, the
user's board (small panel; the timer widget drawn at 0.92 of its size). Old and new from the same
binary (the SwiftUI scroll track behind a switch, removed since), each from a fresh launch.

| step (1 s Energy Impact) | before | after |
|---|---|---|
| A fast swipe along the Timer's ruler | 228–264 (205–233 ms of a performance core) | **50–55** (0–4 ms) |
| A slow swipe along it (two fingers held, 1 s) | 171–223 | **47–52** |
| The ruler dragged with the mouse | not measured | 21–28 |
| A page turned by a sideways swipe (its second) | 78–100 | the same (not solved) |
| Memory at rest, on the charger | 215–221 MB | **27 MB** (77–79 MB after Settings has been open) |

Of a swipe's 50–55, 12–21 is `tccd` checking the synthetic events (billed to the app; a hand's
swipes are not checked). The first swipe after a launch costs 130–200 more, once (before too).
The page turn was measured while `mediaanalysisd` held two cores; compare only with its own row.

- **The ruler's live scale is an AppKit scroll view with layers** (`RulerScrollView`,
  `RulerScaleView`): one `CALayer` a tick (the frame, corner and colour SwiftUI gave its own,
  read from the layer tree with `NI_LAYER_DETAIL=1`), the numbers drawn once each. A swipe moves
  the clip; the app works when another tick comes under the marker (the ticks between the two
  values change colour, the value is handed on). SwiftUI's scroll view (an `NSScrollView` too,
  `HostingScrollView`) laid the island's whole view tree out at every frame.
- **The same motion**: AppKit's scrolling animator in both (fingers, momentum, rubber band). The
  momentum's end is asked for through the scroll view's own delegate
  (`scrollViewBeganMomentum:withVelocity:targetContentOffset:`, not in the headers; found by
  listing AppKit's scroll classes and protocols at run time): the nearest whole tick. Traced old
  against new with the same gestures (the clip's origin at every change, and what the delegate
  made of each proposed end): the same ends for slow and medium swipes and for fingers lifted at
  rest. **Two differences, both on purpose**: a hard swipe back ended on 0 or 5 in the old one
  whatever its momentum (SwiftUI's lazy stack picked among the ticks it had laid out; 61 → 0,
  95 → 0, 145 → 40 pt), and now ends where its momentum does; the old scale rested up to a
  quarter of a point off its tick after a swipe (the resting picture then shifted as the pointer
  left), the new one exactly on it.
- **Pixel for pixel the resting picture**: 0 of the ruler's pixels differ between the live scale
  and the picture, at its first value and after a swipe (max 1/255 with the numbers shown). The
  scroll view keeps its clip on whole device pixels, which in a scaled widget is up to 0.24 pt
  off the tick: the ticks' layer is drawn that much the other way (`RulerScrollView.align`).
- **A value set from outside** glides over three frames, as the old one did (measured: SwiftUI's
  scroll view took two to three frames whatever animation it was asked with, not the 0.24 s spring).
- **A drag** counts in the view's own points (the widget is scaled): 41 pt on the screen are six
  ticks in both.
- **The length being set is read only where it is shown**: the time (`TimerReadout`), the Start
  button's state (`DisabledAtZero`), the ruler's value for assistive apps (`RulerAccessibility`),
  the live scale (`LiveRulerTrack`); the tick felt comes from the ruler's setter. The widget's body
  — with a text measured at every call — was built again at every tick.
- **Label fonts made once** (`TextStyle.font`: a font from a descriptor at every change of a
  restyled text).
- **Tried for two hours and taken out: a scroll gesture's later events handed straight to the view
  that took its first** (`IslandPanel.sendEvent`, to save AppKit's hit test at every event, a
  sixth of a swipe). The user found both faults at once on a real trackpad: the momentum's own
  events, which AppKit's routing keeps from a scroll view that animates its momentum itself, moved
  the ruler a second time (a short swipe ran from one end to the other), and a page turn's 50–60
  measured with it is gone with it.
- **The ruler's ticks slid down out of it on a real trackpad** (the user's recording: their tops
  coming down, then nothing for half a second): two fingers never move exactly sideways, and the
  scroll view took the rest for a scroll of its own although it cannot scroll that way and has no
  rubber band there. Not reproduced with synthetic swipes, straight or slanted, with or without
  momentum. The clip now stays where it is up and down (`RulerClipView`), the scale is drawn
  against whatever is left of it (`holdUpright`), and a clip moved while no scroll of the user's
  goes on is put back on its value. **To be confirmed by the user's hand.**
- How far a swipe carries, old against new, the same six gestures from the low end: 7 / 9,
  15 / 18, 23 / 31, 63 / 66, 16 / 15 and 5 / 5 minutes (one run each; runs of one build differ as
  much).
- **Memory on the charger, energy on battery** (`SettingsWindow.isKept`,
  `IslandWindowController.followPowerSource`): on battery Settings is built ahead after a launch
  and kept, as before; on the charger (and on a Mac without a battery) it is built when opened
  and given up 30 s after it closes. Settings ▸ General open 51 MB, Widgets ~150 MB while open.
  `NI_KEEP_SETTINGS=1` or `0` forces either. Opening Settings on the charger builds the page
  shown (General: ~175 mJ over two seconds the first time, ~150 while it is still there).
- **A page's live pictures are put back only when that page is shown**
  (`DeferringHostingView.pausesWithSettings`): every opening put Widgets' gallery and stage back
  into the window while General was the page, and every closing took them out. Kept Settings from
  the gear: opening 237–268 → 181–204, closing 84–115 → 77–95 (same hour; later runs under
  load read higher for both).
- **The Automation answer is kept** (`PermissionProbe.automation`: a minute while allowed and
  System Settings is not running, two seconds otherwise): General's rows asked two or three times
  at each opening, ~20 ms each and work in `tccd` billed to the app.
- **Measured, not solved**: a page turn (78–100: SwiftUI lays the panel out at every frame of the
  swap; nothing of the app's own stands out in a sample); kept Settings still costs ~60–90 more
  per opening and closing than one with a single page built (146 / 31 against 181–204 / 77–95):
  what the kept pages do then is not found yet; the first swipe after a launch (+130–200 once);
  scrolls over the island are not taken for ~30 s after a launch, and the ruler's hover often
  goes unreported when the pointer comes straight down from the notch (the scale stays a picture
  and a swipe turns the page): both seen with synthetic input, old and new alike.
- **Activity Monitor** could not be read live this time: its window was on another Space while
  the screen was on a full-screen one (it cannot be brought there, and does not update unseen).
  The numbers are the coalition's, which it shows.

## 2026-10-11 (midday): Size mode's unfold, the launch, the Timer's ruler

Real clicks and trackpad-like scrolls (`studio.py`, `ws/moused`'s new `scroll`), the user's board.

| step (1 s Energy Impact) | before | after |
|---|---|---|
| Stage mode Size, and back (Settings ▸ Widgets) | 2100–3100 | **570–710** (60 frames a second, where it showed 5–8) |
| The seconds after a launch (Settings built ahead) | 1370, 1356, 766, 471 … (4.3 J) | 675, 153, 570, 141, 119, 143, 725 (2.6 J) |
| A swipe along the Timer's ruler (open panel) | ~300 | ~300 (not solved) |

- **The unfold** (`StudioStage`, `WidgetStudio.stagePlace` / `stageShown`): the stage's place in the
  page takes the mode's height in the same layout as the mode's content (known ahead:
  `stageHeight(in:)`), the stage's picture then grows along the spring inside it, Size's controls
  follow its foot by an offset (`UnderStage`) and the gallery glides on its own layer
  (`GalleryGlide`, a Core Animation spring with the same mass, stiffness and damping). The key view
  loop is left as it is while they move (`SettingsWindow.holdKeyViewLoop`: SwiftUI rebuilt it at
  every frame, over half of a frame's work) and the pointer's place is not asked for at every frame.
  Frames 30–100 ms → 7–9 ms. Mid-motion screenshots old and new show the same picture, the new one
  ~0.06–0.1 s later into Size (it starts a turn after the layout) and ahead on the way back (the
  old one began with a 0.3 s frame). Top Bar's page still follows every frame (it is as tall as the
  room under the stage). What is left: the landing (two ~55 ms turns, ~260 mJ) and ~30 frames of
  7–9 ms on a performance core (~400 mJ).
- **Top Bar's page follows the stage's height only while shown** (`TopBarSlot`), and the page no
  longer keeps that height as its own state (it was worked out again a turn after every switch).
  **The gallery is handed the board only while shown and only when it changed** (`GalleryHost`): it
  was told at every coming and going that it was seen or unseen.
- **Settings built ahead after a launch** ran from a task (at the task's priority: a performance
  core); each step now runs in a `lowPowerTurn`. Left: ~0.6 s of performance-core time in other
  turns and threads, and 15–50 mJ a second of GPU.
- **The Timer's ruler** (a fast swipe ~300 for its second, ~270 ms of a performance core): the
  window already gets a trackpad's scroll once a display frame (554 events in the test's swipes,
  16.4 ms apart, although `ws/moused` posts them at 120 a second), so there is nothing to merge.
  A pacer that delivered each event a frame later from a timer (tried for an hour, shipped in one
  build) only halved the updates — 30–40 a second, which looked slow, as the user saw at once —
  and is out again. What a swipe costs is sixty SwiftUI updates of ~5 ms; less means the ruler's
  scale as a layer moved on the render server.
- **Measured, not solved**: a widget picked from the gallery's state (~1100): the inspector slides
  in over ~20 frames of ~12 ms, its native controls drawn again at each (as Customize's panels were
  before `RenderServerSlide`); taking the deck's height out of that spring made it worse (2000).
  From one picked widget to another the turn is ~430 ms long but mostly waiting (~130 mJ).

## 2026-10-11 (night, on the charger): what the system billed the app for, the shade's memory

Release builds, MacBook Air M5, macOS 27.0.1, on the charger (90 %), music playing, fade style, the
user's own board and panel size (Settings ~1160 × 765 pt). Real pointer and keys (`stress.py`, the
new `meter.py` and `studio.py`), Activity Monitor's Energy Impact as the coalition's energy (own +
GPU + billed), before and after from fresh launches of `apps/base.app` (0.8.4.3) and the new build.

| scenario (Energy Impact) | before: worst 1 s / worst 5 s | after |
|---|---|---|
| Hover opening, one (after a rest) | 110 / 37 (190 mJ, 98 of it billed) | **60 / 17** (91 mJ, 10 billed) |
| Hover open and close every 2.2 s | 112 / 66 (mean 49) | **25 / 20** (mean 14) |
| Hover stress, every second | 222 / 143 (mean 110) | **52 / 42** (mean 32) |
| Hover opening after 10 s or more | 128 / 39 | **45 / 13** |
| Spotlight's first opening after a launch | 420–445 / 100 (375 mJ + 110 billed) | **42–51 / 14–16** (48 mJ + 11) |
| Spotlight, later openings | 35–41 / 12 | 33 / 11 |
| Settings from the gear, then a click outside | open ~230, close ~200 / 104 | open ~230, close **~105** / 81–91 |
| Rest with music | 0.0–0.3 | same |
| Memory after Settings and Spotlight's gallery were open | 253–255 MB | **221–226 MB** |
| Memory, fresh launch (Settings built ahead) | 216 MB | 213–221 MB |

- **AppKit offered the island's windows to Spotlight.** macOS 27's AppKit indexes every window of
  an app for Spotlight's window and tab search whenever its windows change: three items at every
  opening and closing of the island, which `spotlightknowledged` then worked through at the app's
  expense — ~90 mJ billed per hover opening, 70 % of what an opening cost. Found with the new
  `Scripts/perf/serviced.py` (which process works for others), the log of `corespotlightd`, and a
  `sample` (`CreateNSCSSearchableItem` under AppKit's idle step). AppKit's own switch
  (`NSEnableWindowTabIndexing`, in the registration domain: nothing is written) leaves the island's
  panels out; they are not windows anyone looks for.
- **The AutoFill helper.** The first text field to take the keyboard (Spotlight's) had AppKit start
  `com.apple.SafariPlatformSupport.Helper` — a process of the app's own coalition — to judge
  whether the field wants a password: ~375 mJ own + ~110 billed (tccd, linkd, Spotlight) for the
  first opening after every launch. `NSAutoFillHeuristicsEnabled` off (none of the app's fields is
  one AutoFill fills): the first opening costs what any other does.
- **Settings closes on the efficiency cores.** A click outside closed Settings in the click's own
  turn: one ~105 ms turn on a performance core (~200 mJ for that second). The close is now resolved
  in a turn of its own at background quality of service (`MainThrift.lowPowerTurn`: a run-loop
  timer, the thread's priority back after that turn's commit, so the frames that follow are as
  before): ~105 mJ, the close starting ~0.1 s later (the turn takes 200–250 ms there). Not done for
  the opening (measured: +0.1 s for −15 %), nor for Spotlight's close (already ~22 mJ, no gain).
- **The fade style's shade pictures are masks** (`FadeShadeCache`): kept as the renderer's four bytes
  a pixel, Settings' (its whole surface) and the gallery's were 14 MB each, and 14 MB more each in
  Core Animation's copy — from Settings' first closing on, for as long as the app ran. One byte a
  pixel (their coverage) draws the same pixels (window captures old and new: 0 differ in Settings
  and the gallery, the panel within the track's time): 59 MB less after both were open.

### What a burst costs (measured tonight, `Scripts/perf/qos_burst.c`: the same work at each priority)

250 ms of main-thread work at user-interactive or utility quality of service runs on a performance
core at full clock: ~650 mJ (2.6 mJ/ms; the long turns of Settings ▸ Widgets read 4–4.5 mJ/ms). At
background it runs on an efficiency core: 870 ms, ~71 mJ. Nothing in between was found: throughput
and latency tiers (`taskpolicy -t/-l`), an audio work interval with a far deadline, utility — all
ran as user-interactive does. A turn at background is 2–3.5× longer (animation frames at
background came out 10–17× longer: 170–200 ms each), so it only suits a turn nobody watches the
first frame of.

### Settings ▸ Widgets by real clicks (measured, not solved)

| step (1 s Energy Impact) | now |
|---|---|
| A widget picked on the stage: Timer / System, Now Playing | **~1150** (turns of 180 + 480–545 ms) / 130–175 |
| The pick let go | ~260 |
| Stage mode Top Bar, and back | 340–390 |
| Stage mode Size, and back | **2100–3100** |
| Customize opened / Done | ~230 / ~70 (2600 and 1260 two nights ago) |

- **Size mode's unfold** (the stage's height on a 0.55 s spring) lays the whole page out at every
  frame: 30–100 ms a frame, ~0.5 s of a performance core. Without the animation a switch is
  250–320 mJ. Of each frame, over half (sampled) is SwiftUI building the window's key view loop
  again (`FocusBridge.updateDefaultKeyViewLoop`, at every change of where a focusable control
  lies; a window with `autorecalculatesKeyViewLoop` leaves it to AppKit instead — but kept on, Tab
  from the search field then loses the keyboard). Branch `wip-unfold-in-place` has a version that
  gives the stage's place its new height at once, shifts what is under it along the spring and
  holds the key view loop and the hover hit tests meanwhile: frames under 12 ms (smooth, where
  today's are 5–8 frames), but still ~2.0–2.6 J — 9 ms a frame at 60 fps is still a performance
  core at full clock. It needs the motion off the main thread altogether (the stage and what is
  under it in layers moved by Core Animation, as `RenderServerSlide` does for Customize's panels).
- **A pick** builds the widget's inspector in the click's turn; Timer's is the largest. Over 40 %
  of it (sampled) is the same key view loop, built again for every native control as it is put in
  the window (`AppKitPlatformViewHost.viewDidMoveToSuperview`).

### Tried and left out
- Settings' pictures kept in the window while it is closed (not taken out and put back): the close
  turn 105 → 95 ms only.
- Settings' opening resolved in a low-priority turn too: the open second 230 → 175–220, the growth
  starting 0.06–0.12 s later. Its remaining performance-core time (~100 ms) is the press on the
  gear and the frames around it, not the opening's own turn (already at background).
- The stage's mode switch landing in a low-priority turn: 340–390 → ~90–250, but the turn took
  0.5–1.1 s with the content faded out, and Size's unfold collapsed into one frame.
- `autorecalculatesKeyViewLoop` on Settings' window for good: the unfold's frames 60 % cheaper in
  a sample, the energy the same (more frames fit in), and Tab behaved differently.
- The unseen Top Bar page taken out of the mode deck, or not following the stage's height: no
  change to the unfold. (It is ~7 MB of the Widgets page.)
- Memory: the island alone is 32 MB; Settings built ahead adds General 32, Live Activities 11,
  Spotlight 24, About 10, Widgets 88 (its gallery 38, of which the 55 live previews 10). Under
  150 MB means not keeping Settings' pages built — each opening and page then costs what it did
  before October 2 (Energy Impact 300–600) — so it was left as it is.

### Measuring traps found
- `stress.py settings-gear` clicked "outside" at a point that is inside Settings at the larger
  panel sizes: Settings stayed open and the numbers were of something else. `OUTSIDE` (default
  `1262,420`) is now a point beside it; check a screenshot after the first cycle.
- `bench.url` opens `build/NotchIsland.app` unless `NI_APP` is exported **in the same shell
  command**: a second instance starts, registers itself with LaunchServices and has Siri's daemons
  index every app (`siriknowledged`, 600 ms of CPU).
- Under `sample` the main thread stays on the efficiency cores: a switch that costs 2700 mJ read
  145 mJ while sampled. Use it for where the time goes, never for the energy.
- A test copy still sends Sentry's launch report ~96 s after it starts (190–220 ms of CPU on the
  efficiency cores, Energy Impact 42–72 for that second): once per launch.

### Rest (15 minutes, music playing, `rest.py` with every coalition member's CPU beside it)

Mean 0.39, 0.0–0.3 in 890 of the 900 seconds; a track change 5–7 for a second (35 once); the
launch report above; and one second of 86 billed to the app with none of its own CPU (34 ms of
some daemon's, at a moment Music was renewing its assertions seventy times: most likely
coreaudiod for the spectrum tap as the stream changed — not caught by `serviced.py`, which was
not running).

## 2026-10-10 (late morning, on the charger): Siri's cross-fade, the shade drawn once

On the charger the island's content swaps with the blur-replace, which SwiftUI's CPU renderer
blurs at every frame across several performance cores (vImage on `dispatch_apply`).

| scenario (on the charger, A B A B) | before | after |
|---|---|---|
| Siri's gallery opening (mJ) | 242–250 | 188–191 (Siri cross-fades, asked for) |
| Siri's gallery closing (mJ) | 317–327 → 260–400 | **105–142** (cross-fade, then the shade picture) |
| Siri's clipboard opening (mJ) | 128–131 | 108 |
| Panel opening, warm (CPU ms) | 112 | 75 (shade picture) |
| Hover every 2.2 s, Activity Monitor | — | 9–23 (first, cold opening 54) |
| Settings opening, own + billed (mJ) | — | 77–87 + ~16 |

- **Siri cross-fades on the charger too** (the user chose: large surfaces cross-fade, the pills and
  banners keep the blur). The panel's page already left with a plain fade.
- **The fade style's shade** (`FadeShadeMask`: a gradient under a blurred core) was drawn again on
  the CPU whenever the surface was drawn anew — as the settled `drawingGroup`, and as live layers
  while held during a move (Siri's closing at the gallery's size: 253 → 110 mJ with no shade at
  all). The pictures of the last four sizes on the pixel grid are kept (`FadeShadeCache`), and a
  held surface uses them. Open panel old and new: 0.34 % of pixels differ (the track's time).

### Measuring traps found
- **A rebuilt app opened by path** (`open -a <build> notchisland://…`) is registered again with
  LaunchServices by CoreServicesUIAgent; the `applicationRegistered` notification has Siri's,
  Shortcuts' and App Intents' daemons (`siriknowledged`, `spotlightknowledged`, `linkd`,
  `siriactionsd`, `intelligenceflowd`) index the app, ~100–150 mJ billed to it. It looked like
  Settings' own cost (it is not: Settings opening without the keyboard, without activation, or
  without Writing Tools billed the same). Real use sees it once after an update. Warm the build up
  with one URL before measuring.

- **Customize's left panel and top bar slide on the render server** (`RenderServerSlide`): slid by
  SwiftUI their glass controls were drawn again in every frame (top bar ~0.45 J of an opening and
  closing, left panel ~0.19 J, measured one at a time). The left panel lives in a view graph of
  its own; the top bar's list of saved versions grows out of it over the editor, so only a
  stand-in slides and the bar itself takes over once the spring has settled. Customize opened and
  closed: 2.07 → 1.48 J, worst 1 s ~780 → ~600 (10.4 J and ~3750 the night before).

### Left for next time
- Customize's opening (~550–600 for one second): what is left is building it (0.5 s on the
  performance cores, the click's priority), not its motion. Building it ahead when a widget is
  picked was not done: at background priority one turn of ~1 s would stall Settings just as the
  user starts on the widget's settings; in pieces, as Settings' pages are, might do.
- Siri's gallery opening (~190 mJ): SwiftUI building ~50 cells; nothing of the app's own stands out.

## 2026-10-10 (night): real-pointer stress tests, cold openings, Customize

Release builds, MacBook Air M5, on battery (91 → 50 %), music playing, fade style. Measured with
the new `Scripts/perf/stress.py` (real pointer through one long-lived `ws/moused`; Activity
Monitor's 1 s Energy Impact = the coalition's energy, own + GPU + billed), A B A B against the
evening's build (`apps/base.app`), Activity Monitor read alongside.

| scenario (1 s Energy Impact, worst / per second) | before | after |
|---|---|---|
| Hover opening after 10 s or more (most openings) | **128–144** | **60–70** (P-core 71 → 0 ms, energy −35 %) |
| Customize opened by its button (Settings ▸ Widgets) | **3700–3850** | **~1260** (10.4 J → 3.5 J per open and close) |
| Customize closed by Done | 1000–1250 | ~410 |
| Hover stress (open and close every second, page kept) | 68–75 (mean 42–45) | same |
| Hover, one every 2.2 s | 45–60 (mean 24) | same |
| Settings from the gear, then a click outside | open 40–50, close 90–110 | same |
| Rest with music | 0.0–0.2 | same |

- **Cold openings.** The panel's last page is kept 10 s after a close; any later opening built the
  whole page in the opening's own turn (~55 ms, half on a performance core). The page is now built,
  hidden, in the hover delay, in a turn of its own at background quality of service
  (`IslandController.prewarmPanel`); the opening only shows it. Nothing is done when the page is
  still kept, the delay is under 0.1 s, or the pointer would open the recording card or the update
  notice. Openings by click (no delay) are as before.
- **Customize.** The editor grows in and out by a scale (0.94 → 1 around the editor, 0.9 → 1 around
  the widget). Under a changing scale SwiftUI's CPU renderer (`RB_DISABLE_GPU`) drew the whole
  enlarged widget picture (`SharpZoom`'s `drawingGroup`) again in every frame — removing both
  scales took a cycle from 10.2 J to 2.7 J. While the scale moves, the picture drawn once is shown
  (`SharpZoom.still`, rendered with the environment around it); the live one takes over once the
  spring has settled. Settled screenshots old and new match. With `RB_DISABLE_GPU=0` the same cycle
  read 4.0 J with no GPU energy in the coalition (left as it is: +40–80 MB, and the GPU's share
  does not show there).

### Measuring traps found
- **A new process that posts events is checked by TCC, trustd and syspolicyd**, and the system
  bills that (~100 mJ a spawn) to the app receiving the events: a `ws/mouse` per step read hover
  stress at 160–300 with 1–2 J "billed". `ws/moused` takes every step from one process.
- **Settings activates the app** (it takes the keyboard); macOS then donates the activation to
  Spotlight's knowledge store, and `spotlightknowledged`/`corespotlightd` bill ~90–100 mJ per
  Settings opening to the app. Not avoidable without Settings giving up the keyboard.
- **Two instances**: `open -a <other build> notchisland://…` starts that build next to the running
  one; `pgrep -x` then measures the first. Kill all before measuring.

### Tried and left out
- The stage grown to the panel's frame in the hover delay too (the resize and the page picker's
  return off the opening's turn): equal within noise on warm openings, A B A B.
- Holding the large stage after a close while the page is kept: −7 to −13 % own energy on hover
  stress, but it leaves a transparent window over menu-bar items for 10 s; not kept.
- Opening and closing Settings in a turn after the click's (to escape the click's priority): warm
  openings already run on the efficiency cores; no difference.
- Reading permissions and Login Items at Settings' opening only after System Settings was visited:
  no measurable difference (the billing comes from the activation above).

### Left for next time (worst first)
1. **Customize's opening** (~1260): its side panels' AppKit controls (Liquid Glass switches, slider,
   segmented controls) are drawn again while they slide in (CoreUI display lists, 16-bit soft
   masks). Measured at 22 % battery, A/B: without the panels' offset the cycle goes 2.09 → 1.22 J
   (worst 1 s 804 → 518); their opacity changes nothing. Moving them by `visualEffect` instead of
   `offset` (frames kept) did not help (2.04 → 2.11 J): the glass is drawn again for its position.
   What should: each panel in a nested hosting view moved by a Core Animation spring on its layer
   (SwiftUI's `Spring` gives stiffness and damping), so the app draws nothing while it slides. The
   editor's graph paper as a picture drawn once changed nothing measurable (3.49 → 3.44 J).
2. **Siri's app gallery** (worst 1 s ~400) and typed search (~550, most billed by Spotlight's
   daemons); Siri's close (40–80 ms in one turn, ~40 % of it the fade style's shade drawn again).
3. **Warm hover stress** (~45 mean at one open and close a second): ~120 ms of CPU per cycle — the
   opening's turn (~35 ms: the stage's resize lays SwiftUI out twice, the page picker put back in
   the window, the shade drawn at the panel's size), the outgoing pill torn down at +0.18 s
   (~11 ms), and ~40 SwiftUI frames of the 0.18 s content swap and 0.1 s page fade.

## 2026-10-09 (evening): Sentry and Mixpanel in place of the Discord reports

Release build, diagnostics on, at rest (no input, no music), the app's own `proc_pid_rusage`
(CPU and interrupt wakeups) over 60–120 s, at least 150 s after launch, each state relaunched.
Sentry and Mixpanel pointed at a local stand-in server.

| state | CPU ms/s | wakeups/s |
|---|---|---|
| Diagnostics off (no Sentry) | 0.02 | 0.20 |
| Mixpanel only (its queue and batches) | 0.02 | 0.22 |
| Sentry with its App Hang watcher | 0.25 | 3.69 |
| Sentry without it (the default) | 0.04–0.12 | 1.25–1.35 |
| Sentry without its crash handler | 0.06 | 0.32 |

- **App Hang watcher: off.** It wakes the app 2.5 more times a second; hangs come from MetricKit's
  diagnostics instead (no thread of the app's). `ni2.telemetry.appHangs` turns it on.
- **Crash handler: on, about one wakeup a second.** SentryCrash's cached-thread monitor refreshes
  once a minute but sleeps one second at a time between (`sleep(1)` in a loop), and the SDK has no
  switch for it. `ni2.telemetry.crashHandler` turns the handler off (crashes then come only as
  macOS's own reports with the next report).
- Sessions and MetricKit cost nothing measurable; Mixpanel adds nothing between report cycles.

Later the same night the default became **standard mode**: no Sentry between reports, crashes and
hangs rebuilt from macOS's `.ips` and MetricKit records. Measured the same way, settled: **0.03 ms/s
CPU, 0.25–0.26 wakeups/s** (no Sentry thread in `sample`). The crash handler and App Hang watcher
run only in **detailed mode** (About ▸ Detailed Diagnostics), which also reads energy every 2
minutes and collects a full report every hour (~21 J each, measured earlier). Detailed mode at rest,
settled: **0.37 ms/s CPU, 3.76 wakeups/s** (about 15× standard), plus the hourly report.

## 2026-10-09 (night): rest, the full-screen pointer, Settings and Customize by real clicks

Release builds, on battery from ~02:00 (A/B always in the same state), MacBook Air M5. Rest and
steps measured with the new `Scripts/perf/rest.py` (Activity Monitor's 1 s Energy Impact per
second, seconds with keyboard or mouse input left out) and `phases.py` (energy per step, through
`notchisland://` or the real pointer). Activity Monitor read alongside.

| | before | now |
|---|---|---|
| Rest, no music (seconds reading 0.0) | ~0.1 every other second | **0.0 in 294 of 300 s** (see below) |
| Rest with music, between analyses | 0.01–0.3 | **0.01–0.03** (reads 0.0) |
| Rest with music, while the tap analyses (~3 s in 8 on battery) | 0.26–0.34 | **0.10–0.49** |
| Moving the mouse while a full-screen app is up | **6.3–6.7** | **1.3** |
| Opening Settings from the gear (General), A/B | 187–297 | 203–350 (no change) |
| Closing Settings with a widget picked in Widgets | **1460–1930** | **162–167**, then 100–185 for a second, unseen, 1 s later |
| Opening Customize (Timer) by its button, A/B | **1820–2460** | **685–1250** (the higher one first after launch) |
| Closing Customize, A/B | 500–610 | **230–320** |
| Memory at rest, Settings prepared | 236 MB | 202–208 MB |

- **About's permissions read every 2 s, forever**: a `.task` loop in the kept (hidden) About page
  ran from the moment Settings was prepared: six TCC requests, the Automation checks for Music and
  Spotify and Bluetooth's authorization each time. It now reads as the page is built and shown,
  every 2 s only while About is shown and System Settings runs, and for a minute after an Allow
  prompt; Input Monitoring (which posts nothing) is read again when another app comes forward
  while a permission is still missing.
- **The full-screen menu-bar guard** (on while a full-screen app is up) had a global mouse monitor:
  every move anywhere on the screen ran a main run-loop turn with a Core Animation commit. The moves
  now come from a listen-only event tap on a thread of its own (`BandPointerWatch`) and reach the
  main thread only near the notch, in the band, or while the strip is up or the menu bar yielded
  (a global monitor stays the fallback). Covering and uncovering checked by hand: unchanged.
- **Settings' live pictures stay taken out of the window while it is closed.** Hidden instead (kept
  in the window), opening Settings on Widgets went ~110 → ~80 and closing ~205 → ~180, but every
  track change with Settings closed went ~28 → ~42 (the hidden previews followed it): reverted,
  music is the more frequent case. Putting back only the pictures of the page shown changed
  nothing measurable either (A/B).
- **Closing Settings with a widget picked**: the page lets go of the pick so it shows again with
  nothing picked, and the gallery (54 cards and their previews) came back in the close's own turn,
  ~1 s of CPU. It now lets go 1 s after the page has gone, at background priority, and the previews
  come back 120 ms apart while Settings is closed (one display frame apart while it is shown);
  shown again before that, it lets go at once.
- **Customize**: the widget grew into place (0.9 → 1) inside its sharp `drawingGroup` picture, so
  the enlarged widget was drawn again on the CPU at every frame of the spring (~10 ms a frame); it
  now scales outside the picture. The Open Widgets list (hidden until asked for, a quarter of an
  opening) is built 0.9 s after Customize has come in, at background priority; a click before that
  builds it and opens it a turn later. The editor is torn down at background priority.
- **A click is not a URL**: driven by `notchisland://`, Settings' opening read 70–85, by the gear
  250–300 — the click's priority carries into its turn (performance cores). Customize read 2600
  only by its button. Measure both.
- **Left over, above 100**: in Settings ▸ Widgets, letting go of a picked widget (Done) **1760–2040**
  and picking one 300–480: the gallery (54 cards, each preview a hosting view of its own, one a
  frame) is built again or taken down each time, because the inspector takes its place in an
  `if`/`else`. Keeping the gallery alive under the inspector would end it, but the swap's animation
  would have to be redone to look the same — left for a decision. Opening Customize (its graph and ~60 native controls are built at every
  opening, ~450 ms); opening Settings from the panel (~200–350 by the gear); the panel's own opening by hover (60–150,
  most of it the header's native page picker and every layer drawn again, because SwiftUI drops
  what lies outside the notch-sized resting window); Siri's app gallery (65–185).
- **Rest, the rare spike**: about every 4–8 minutes 100–230 for a second, all of it energy other
  processes billed to the app (its own CPU 0, no wake-up), at moments Music (paused, a moving
  cover) decoded video. Not traced to its source yet.
- **45 minutes at rest with music** (final build, on battery): 2700 one-second readings, median 0.02,
  90 % 0.23, 99 % 0.41; the only seconds above 3 were the 13 track changes (18–47, ~55–75 ms of CPU
  each) and two billed ones (11.6, 4.4). Memory 229 → 230 MB over the 45 minutes (no growth; the
  instance had been through Settings, Customize and Siri before).
- **Memory**: 202–208 MB with Settings prepared (18 MB before it is): the Widgets page ~90 MB
  (its 54 previews ~31 MB, cards ~26 MB, stage ~30 MB), General ~44, Spotlight ~25, Live
  Activities ~15, About ~8 — nearly all SwiftUI view graphs.

## 2026-10-02 (night): scrolling Settings ▸ Widgets

Scrolling the widget gallery with the trackpad showed an Energy Impact of 1300–1500 in Activity
Monitor, and the frame rate dropped. On the charger, release builds, the same synthetic trackpad
scroll (down and up, 1440 pt/s, `ws/smooth`), read in Activity Monitor's Energy tab while it ran
and measured by `coalition.py`:

| scrolling Settings ▸ Widgets | before | now |
|---|---|---|
| Activity Monitor, Energy Impact | 1360–1460 | **~12** |
| the app's CPU (coalition) | 41–45 % | **~7 %** |
| SwiftUI updating the page | at every frame of the scroll | once, when it stops |

- **Where it went**: every scroll step moved each hosting view in the page (the page's own, and one
  per gallery preview); SwiftUI then invalidated each of them (`geometryInWindowDidChange`), updated
  the page, hit-tested hover twice through every card and rebuilt its responders. That is not
  something a view can opt out of.
- **Now** a trackpad scroll moves only the clip view's layer (drawn by the window server) and the
  scroller's knob; the scroll view is scrolled to where the page is once the scroll and its momentum
  stop (`ScrollCoalescer`), or at once on a click or a key. Events go straight to the scroll view
  under the pointer. Every page is built whole for it: the gallery's and two other lazy grids became
  non-lazy layouts (`GalleryGrid`, `SwatchGrid`; screenshots identical). Wheel (line) scrolling
  and `List`s are left to AppKit.
- **The ends** stretch and spring back on the layer as well, with AppKit's curves measured on this
  page: the stretch `h·(1 − 1/(0.146·x/h + 1))` for `x` pulled (`h` the visible height; within
  half a point of AppKit from 140 to 2240 pt pulled), the spring back exponential with 0.1 s, a
  fling's bounce out by its speed and back at that pace. Handed to AppKit at the ends (the first
  try), a scroll held there updated the page at every frame again: Activity Monitor showed 200.
- The same holds for every Settings page; Settings ▸ About while scrolling went from 27 % to 6 %.

## 2026-10-02 (evening): Settings without the keyboard handover, a quieter rest

On the charger, release builds, `anim.py` back to back (before = v0.7.2 (26), after = this build):

| scenario | before | morning build | now |
|---|---|---|---|
| opening Settings, first time after launch (worst 5 s) | 134–157 | 54 | **20–24** |
| opening Settings again | 39–54 | 38–39 | **13–19** |
| Settings tour (every page twice) | 504–517 | 39–41 | **15–23** |
| at rest: the app's wake-ups a second | ~1 | ~0.6–1 | **~0** |

- **Settings' window no longer takes the keyboard when it opens**: it takes it with the first click
  in it (a click is handled as in a key window). Becoming key had every control of the shown page
  and the sidebar take the key state, and give it back at the close: four fifths of an opening's
  CPU energy (170 → 31 mJ, measured). The island keeps the keyboard meanwhile, so Esc still closes.
- **The clipboard history** looks at the pasteboard every five seconds once nothing has been typed or
  clicked for a minute (once a second otherwise): at rest it was the app's only wake-up.
- **Looked into and left**: scrolling Settings ▸ Widgets costs ~10 % of the main thread while it
  scrolls, about half of it the gallery's cards (not their previews), the rest SwiftUI's own work
  for a scrolled page (hover hit-testing, transforms). An AppKit scroll view around the page, a
  grid that is not lazy, AppKit hover tracking and responsive scrolling were each tried and cost
  more. Siri's first opening starts Safari's AutoFill helper (~50 mJ, once per launch) for its text
  field; setting no content type on the field and its field editor did not stop it.

## 2026-10-02: Settings kept, Siri read ahead (after v0.7.2, build 26)

**Why.** Settings cost an Energy Impact of 400–600 at every opening and page change (Activity
Monitor), its frame rate dropped while it was built, and the widget gallery's pictures arrived one
by one for up to two seconds. Siri's first opening and first search after a launch went past 80 too.
The target: nothing in Settings or Siri near 80, nothing else costlier, the look and the motion the
same.

**Machine and method.** The same MacBook Air M5, macOS 27, on battery (~75 → 60 %). Release builds of
v0.7.2 (26) ("before") and this work ("after"), signed alike, report destinations removed.
`Scripts/perf/ab.py` (`anim.py`, which now also counts GPU energy and the energy other processes bill
to the app, as Activity Monitor does): before and after alternating, two rounds, a fresh launch and
35 s of rest before each. `Scripts/perf/ws/ws_bench.py` for the window server, with a real pointer.

The build running on this Mac before was a **debug** build (`Scripts/run.sh` built debug): in
Settings it takes about three times the CPU of a release build. `Scripts/run.sh` builds release now.

Activity Monitor's Energy Impact (the app's coalition, worst 5 s), and the app's CPU ms; medians of
two rounds (siri and settings-tour: the first and the second time after a launch):

| scenario | before | after | change | CPU ms before → after |
|---|---|---|---|---|
| Settings tour, first after launch (every page twice, closed) | 591 | 41 | **−93 %** | 2350 → 877 |
| Settings tour, again | 401 | 41 | **−90 %** | 1984 → 843 |
| Siri, first opening after launch | 79 | 71 | −10 % | 313 → 305 |
| Siri, again | 9 | 10 | | 146 → 153 |
| Siri, typing a word, first time after launch | 377 | 286 | **−24 %** | 516 → 426 |
| Siri's app gallery | 37.5 | 41.0 | +9 % | 420 → 408 |
| opening the panel | 13.1 | 15.4 | +18 % | 157 → 173 |
| hover open | 10.2 | 11.8 | +16 % | 155 → 166 |
| spam-open (10 × 0.25 s) | 27.9 | 30.4 | +9 % | 576 → 610 |
| spam-pages (12 page switches in 5 s) | 47.0 | 75.2 | **+60 %** (the new slide) | 960 → 1488 |
| volume (3 changes) | 6.7 | 7.5 | +12 % | 216 → 284 |
| AirPods | 3.2 | 5.8 | (noise: 4.8 → 4.0 in another run) | 108 → 114 |
| battery (charger in and out) | 2.8 | 3.0 | | 98 → 106 |
| timer done | 9.8 | 11.6 | +18 % | 368 → 446 |

(The final build, two rounds, battery 50 %. Typing a word again after the first time: ~65.)

The window server, with a real pointer (`ws_bench.py`, one round each): a Settings tour 3.6 → 1.4 J
(the app 6.6 → 1.2 J, its peak 1039 → 115 mW); Settings ▸ General left open 10–17 → 3–8 mW; ten
hover opens 1.95 → 2.00 J; at rest 2.0 → 2.4 mW (the app 0.01 → 0.04 mW). Memory: 40–50 MB → ~160 MB
with Settings kept.

### What changed

**Settings: built once, kept, in a window of its own**
- Settings' pages were built and laid out from nothing at every opening and every change of page
  (~1.2 s of main thread on the performance cores, almost all of it SwiftUI layout). They are now
  built once, a few seconds after launch, unseen, on the efficiency cores — the sidebar, then one
  page per step, then each page drawn once in its window at no opacity — and kept for as long as the
  app runs (~110 MB more memory, as asked: "load everything into RAM").
- Each page is a view graph of its own (`SettingsPageDeckView`); a page change hides one and shows
  another; hidden pages lay nothing out (`DeferringHostingView`). A page shown again starts at its
  top with nothing picked, as a new one did.
- They live in their own window (`SettingsWindow`) over the island's page area, ordered in only
  while Settings is open. Tried first and dropped: kept inside the island's window, every resize of
  that window (each open, close and Siri step) and every key change went over the hidden pages and
  their native controls (Siri's opening cost five times its main thread); moved out of the island
  and back, every page was laid out again (~1 s, more than building them).
- The window is cut by the island's lower corners at rest (a mask layer there cost the window server
  ~10 mW while General was open) and by the island's moving outline while Settings closes, frame for
  frame (`IslandOutlineMotion` hands it the same keyframes).
- While closed, Settings stands still: its pictures' clocks and monitors wait (`PanelTimelineView`,
  `whileShown`), the level widgets and the header's picture keep their last reading
  (`PictureReadings`, `SettingsPresence`), the Activities page reads only whether there is a battery,
  and the gallery's previews and the studio's island are taken out of the window (a timer finishing
  15.3 → 11.5, the charger 4.0 → 2.9).
- **Frames**: the longest main-thread turns while Settings opens and changes pages (`NI_TRACE=1`)
  went from 245–410 ms (the pages built) to ≤ 70 ms: Settings' window comes on screen, invisible,
  and takes the keyboard while the island grows (on the render server), so the turn in which the
  pages fade in is ~45 ms instead of ~210; a page switch writes no environment over the pages any
  more (50–80 → 30–60 ms, most of it the URL command's own handling in the test).
- The widget gallery's previews come one a frame as their cards appear (`GalleryPreviewQueue`)
  instead of 60 ms plus 35 ms per place in the gallery (up to two seconds for the cards further down).
- `MenuBarExtra(isInserted:)` set its binding again (unchanged) at every activation of the app (each
  Siri and Settings opening and closing); each write went to the user defaults and woke every
  `@AppStorage` view. It is written only when it changes.

**Siri**
- The lists a typed word searches (shortcuts, System Settings panes, emoji, bookmarks) are read ahead
  after launch and kept half an hour after a close (they went ten seconds after it and were read
  again at the next word); the system's search services get their first query then too; Siri's view
  is drawn once unseen (`AssistantRehearsal`).
- A keystroke's search and the lists run at utility priority (efficiency cores); the apps on disk are
  read once a minute instead of at every keystroke; the app list is kept 30 minutes instead of 10.

**The panel's pages** (asked for: a nicer switch)
- The new page slides in a short way from its side of the header's order as it fades in, the page
  left fades out where it is; no blur. Moving a page costs SwiftUI a redraw per frame, glass and all,
  so only the arriving page moves (both moving cost half again as much).

### Not met, or costlier
- **Typing in Siri the first time after a launch** stays far above 80 (272): most of it is energy
  other processes bill to the app (~1 J, against 0.13 J the second time) — the window server drawing
  the list the first time, Spotlight, the privacy daemon. The searches' own share went down; warming
  the services ahead did not move the billed part.
- **Siri's first opening after a launch** is just under 80 (68–79 across runs); later openings ~9.
- **Page switches** cost more with the slide (12 switches in 5 s: 50 → 93); a single switch is about
  +30 ms of main thread. Kept pages, a cheaper curve and moving only the arriving page were tried;
  moving anything over glass costs a SwiftUI redraw per frame.
- **Banners while Settings is kept**: a timer finishing (+80 ms) and a volume change (+50 ms) still
  cost a little more than before. What was found is stopped while Settings is closed: the levels,
  the header picture, the battery, the clocks, and the widget gallery's previews and the studio's
  island, which leave the window (`DeferringHostingView.pausesWithSettings`) and come back as
  Settings grows.

### Tests
`Scripts/test.sh`: 887 tests; the timing tests that fail under load (banner expiry, Siri's return
after typing) pass alone. `thePagesFadeInOnTheRenderServer` looks for the pages in Settings' window now.

## 2026-10-01: v0.7.1 (build 25): the window server's share

**Why.** A comparison with Boring Notch (2.7.3) on September 30 counted the window server too: at rest
NotchIsland was ahead, but opening the island and touring Settings cost more in total, because the
window server worked far harder for NotchIsland than NotchIsland itself (Settings: the app 4.8 J, the
window server ~245 mW). This round looked only at that side.

**Machine and method.** The same MacBook Air M5, macOS 27, on battery (100 → ~75 %), Music playing.
Release builds of v0.7 (24) ("before") and v0.7.1 (25) ("after"), signed alike, report
destinations removed. `Scripts/perf/ws/ws_bench.py`: a real pointer (hover onto the notch, clicks on
Settings' gear and sidebar, line scrolls), the coalitions of NotchIsland, WindowServer and coreaudiod
sampled every second, the Claude window hidden. Two rounds, before and after alternating, fresh
launch and 45 s of rest before each.

| scenario (as in the Boring Notch comparison) | before | after | change |
|---|---|---|---|
| Rest with music, 120 s: window server | 16.4 mW | 14.2 mW | −13 % (−18 % in a later 90 s A/B: 17.7 → 14.5) |
| Rest with music: the app itself | 0.07 mW | 0.10 mW | (noise; a 4 mW second at a track change) |
| 10 opens and closes (66 s): window server | 7.8 J (106 mW) | 4.4 J (60 mW) | **−44 %** |
| 10 opens and closes: the app | 0.46 J | 0.56 J | +0.10 J |
| Settings tour (60 s, 10 page visits): window server | 13.1 J (218 mW) | 4.3 J (71 mW) | **−68 %** |
| Settings tour: the app | 7.2 J | 6.7 J | −7 % |
| Settings ▸ General open, at rest: window server | 785 mW | 23 mW | **−97 %** |
| Panel open on a playing track, at rest: window server | 30–80 mW | ~15 mW | −50…−80 % |

Without NotchIsland the window server took 2–3 mW here; with the island at rest and music paused, the
same. Everything above that is the island's.

### What changed

- **General's animation picture** (Animation length) looped as one infinite Core Animation group:
  the window server drew 60 frames a second for as long as General was open — through the picture's
  pauses (58 % of each cycle) and while it was scrolled out of sight (it is at the foot of the page,
  so nearly always). Each spring is now added just before it starts, and only while the picture is
  in view; between springs nothing is attached and no frame is drawn. Same springs, same timing.
- **Settings' halo.** The island's legibility halo (a 0.18 shadow meant for content over glass) also
  wrapped Settings, whose surface is solid: the halo's shadow pass spanned the whole near-screen page,
  so every frame of any animation in Settings re-rendered and blurred all of it. Settings no longer
  gets it (the surface's black style did not reach its content through the surface transition).
- **Settings' ground and panels are a plain material** (asked for): no behind-window blur under the
  page, and the sidebar and the Customize editor's outline and inspector panes no longer Liquid Glass
  — the same greys, measured on screen and matched within 1–3/255, edged like Settings' cards. The
  segmented bars, buttons and the island's glass are unchanged, as is the black-to-grey fade.
- **The played line** (Now Playing's progress) was a linear animation with a 2 fps frame-rate hint:
  the window server drew it far more often (~200 wake-ups a second while the panel was open on a
  playing track). It now steps twice a second as discrete keyframes, as the hint meant.
- **The fade style's black** is drawn once into a picture of its own (`drawingGroup`) instead of a
  live blur filter the window server ran again in every frame the island moved or anything on it
  changed — at rest with music, every frame of the bars (frozen-frame screenshots: within 4/255).
  At rest with music the window server went 17.7 → 14.5 mW with it, 17.5 without it (two rounds
  each). The picture is drawn by the app on the CPU, once per surface: Activity Monitor's worst 5 s
  for the app rises a little on a volume banner (4.5 → 7.7) and an open (8.5 → 12), while the
  window server saves more (a volume banner: app +9 mJ, window server −17 mJ). A surface that
  SwiftUI sizes frame by frame, and Siri's (which settles at many sizes), keep the live filter.
- Settings' rows keep their measurements in the layout cache (a row measured its native controls
  eight times per layout pass); Login Items' status is read at background priority.

### Tried and left out
- **One halo for the whole panel** (`compositingGroup` before the shadow) instead of one shadow per
  text and shape: −37 % of an open's window-server energy, but halos over the cards came out up to
  29/255 darker. The per-layer halo is the look: kept.
- **Bars' frame rates on one grid** (breathing at 15 fps under the 30 fps beat): no measurable change.
  At rest with music the window server's ~12 mW is the bars' frames themselves (a plain test window
  with the same bars costs the same per frame); fewer of them would change how they move.
- Leaving the glass container, the outline clip or the pill's invisible shadow out: no measurable
  change at rest.

### Tests
`Scripts/test.sh`: 875 tests; the timing tests that fail under load (banner expiry, Siri's return
after typing, the icon cache's daily tidy) pass alone; the `analogClock-1x1` snapshot fails the same
way without these changes.

## 2026-09-30: v0.6 (build 23): the new features, and the next energy round

**Machine:** the same MacBook Air M5 (Mac17,3), macOS 27, on battery the whole time (57 % for the
middle pass, 39 → 38 % for the final one: both above 30 %, the same core scheduling). Music
playing. Release builds signed with the same identity, report destinations removed.

**Builds compared:** "v0.5.1" = v0.5.1 (22) as released plus the uncommitted liquid-card lead
(`airPodsMode` 0.20); "v0.6" = this release. Every number is the median of two rounds run back to
back, v0.5.1 and v0.6 alternating, with the same scenario list (`Scripts/perf/ab.py`).

### Result in short

Activity Monitor's Energy Impact (coalition mW, worst 5 s window), and the app's CPU ms:

| scenario | v0.5.1 | v0.6 | change | CPU ms v0.5.1 → v0.6 |
|---|---|---|---|---|
| settings (General, then Widgets, close) | 500.8 | 424.9 | −15 % | 1460 → 1328 |
| siri-apps (Siri's app gallery) | 48.3 | 40.7 | −16 % | 542 → 524 |
| spam-pages (home → timer → shelf, 4 rounds) | 53.1 | 49.1 | −8 % | 1206 → 1188 |
| open-home | 12.8 | 12.4 | −3 % | 218 → 206 |
| open-timer | 7.8 | 7.5 | −4 % | 154 → 154 |
| timer-done | 12.6 | 12.1 | −4 % | 432 → 448 |
| volume | 6.1 | 5.8 | −5 % | 218 → 226 |
| airpods | 1.8 | 1.6 | | 110 → 112 |
| open-battery (new page) | — | 7.5 | below open-home | 148 |
| siri | 63.0 | 67.9 | +8 % (the middle pass: 68.4 → 64.8, noise) | 310 → 311 |
| siri-search (typing "smile") | 113.3 | 133.4 | **+18 %, not met** | 366 → 421 |
| spam-open (10 × open/close, 0.25 s) | 32.9 | 37.9 | **+15 %, not met** (another order: 25.8 → 27.1) | 1120 → 1126 |
| spam-siri (8 × open/close) | 79.8 | 90.7 | **+14 %, not met** (another order: equal) | 1528 → 1590 |

- **First opening of the panel after a launch** (open-home run first): 33.6 → 46.8 (+36 %, once per
  launch). About 5 of the 13 come from the header's four-page picker and the battery button; the
  rest from the new widget code's first build.
- **siri-search** pays for the new Spotlight sources (commands, System Settings panes, emoji) on
  the first search after a launch; typing itself got cheaper (below).
- **spam-open / spam-siri** depend on the order of the scenarios: with the panel or Siri opened
  first after a launch they are within noise of v0.5.1, after the other scenarios 14–15 % above.

### What changed (each kept only with the look, the timing and the behaviour unchanged)

**Settings**
- The pages and every gallery preview fade in on the render server (a Core Animation opacity
  animation on their own layer) instead of a SwiftUI fade that updated the outer view graph on
  every frame. Each preview is its own picture host, re-rendered only when its widget changes.
- The desktop picture behind the stage and the gallery is looked up once per opening and shared
  (it was looked up about ten times).
- Isolated hosts re-render only when their input changes (an equatable input).

**Siri and Spotlight**
- App icons are kept on disk (8-bit BGRA, keyed by the app's path, the dates of the bundle and its
  Info.plist, the scale and the icon style), so the app gallery draws no icons when it opens; a
  tidy at most once a day drops icons of removed apps and old icon styles.
- Siri's lists, rows and icons are kept 10 s after closing, so a quick re-opening rebuilds nothing.
- The glow's flowing band is played by the render server (SwiftUI's own gradient layer with a
  49-step keyframe animation of its end point, 30 frames a second) instead of a 30 fps SwiftUI
  timeline: no CPU in the app while the glow runs. Held-frame screenshots are identical to v0.5.1.
- Typing: names are folded for matching once and kept (the lists are matched again on every key);
  the result list is redrawn only when a list really changed; the Siri view no longer rebuilds on
  every keystroke. Offscreen: 11.2 → 3.0 ms per typed query in the model, 62 → 37 ms for the view.
- Emoji are indexed once per opening.

**Panel and widgets**
- The header's page picker measures itself once, not on every opening: a `ViewThatFits` (added
  for the fourth page) had measured the system's segmented bar again at every opening, the
  largest new item in a `sample` of spam-open.
- The widget style layer costs nothing when a widget has no style: the element modifiers take the
  resolved style as a value, and an element without overrides gets exactly its old font. Board
  opening offscreen: 103.3 → 89.1 M instructions (v0.5.1: 96.4).
- The timer ruler's resting picture draws one capsule per minute and a number every fifth minute
  instead of a full tick stack per minute: the timer widget costs 18 % less to open (pixel
  identical at 1×, 2× and 3×).
- Clock texts and text widths are remembered instead of formatted and measured again.

**Rest and launch**
- The diagnostics report after a launch is scheduled by the system at background priority, with
  the hardware and app sections kept per boot and version.
- The liquid card's outlines are kept on disk and not worked out at all when both liquid cards are
  off.
- The widget board is written 0.4 s after the last change, not on every slider step.
- The battery history records only real changes from the power notifications the app already
  receives: no new wake-ups.

### Tried and left out
- **Settings ▸ General built lazily** (sections below the fold built when scrolled to): opening
  General 37 % cheaper offscreen, but every scroll through the page cost about twice the CPU. Left
  out.
- **The Widgets page's stage shadow as a fixed outline shadow**: SwiftUI's shadow is drawn from
  the glass's own transparency, so an outline shadow cannot be proven identical. Left live.
- **Settings gradients and shadows as pre-rendered bitmaps**: they already are Core Animation
  layers; nothing to gain.
- **The glow as a film of pre-rendered frames**: the renderer's frames differ from the render
  server's gradient by up to 155/255 (dithering). The render server's own layer is animated instead.
- Suspects measured and cleared for spam-open and spam-siri: the glow (old vs new: equal) and the
  new concentric widget corners (uniform vs concentric: equal).

### Left for next time (worst first)
- Opening Settings: 425, the goal is 200 (and 30 for every animation).
- siri-search and the first opening after a launch: the new sources' and widgets' first build.
- spam-open and spam-siri after the other scenarios.
- The Now Playing and Shelf widgets alone: +2.6 % and +6 % instructions per opening against
  v0.5.1 (the player's icon is drawn again each time).

### Checks
- **Looks:** frozen-frame screenshots against v0.5.1 (`demo/freeze`, `Scripts/perf/frames/`):
  Siri 0.1 s into opening and settled, the app gallery, the timer page (its ruler included) and
  Settings ▸ General settled within the noise of two shots of the same build; in the middle pass
  Siri at 0.1 and 0.3 s was identical to the pixel. Intended differences only: the header's fourth
  page (Battery), the widgets' bottom corners concentric with the panel's, the Now Playing cover's
  corners following its padding, and the widget gallery's new categories (a narrower bar, so the
  Widgets page no longer widens Settings by 12 pt).
- **Unit tests:** 724 tests in 160 suites, plus the 242 widget snapshots (exact) in their own run.
  Failing in the full run: the known liquid-card lead (0.25 → 0.20, the owner's change) and
  timing tests that pass when run alone (`DelayedActionTests`, `BannerCenterTests`, the Settings
  fade test, `otherRowsNeverWaitForTheRunningApps`).

## 2026-09-29: energy campaign on v0.5 (build 21)

**Machine:** MacBook Air M5 (Mac17,3), macOS 27, 3024×1964 built-in display, on battery the
whole time (80 → 77 % for the "before" pass, 59 → 56 % for the "after" pass: both above 30 %, so
both on the same core scheduling). Liquid Glass style: Fade; level style: banner.

**Builds compared:** "before" = v0.5 (21) as released plus the uncommitted liquid-card lead
(`airPodsMode` 0.20); "after" = the same plus this campaign. Release builds, signed with the same
identity. Report destinations removed from the test builds so no diagnostics were sent while
measuring (diagnostics otherwise on).

**What the numbers are**
- **Activity Monitor's Energy Impact is the app's coalition energy in mW** (checked on screen:
  opening Settings on "before" read 245 in Activity Monitor while `top`'s POWER column peaked at
  54). `Scripts/perf/anim.py` reports it per scenario as the worst 1 s and worst 5 s window
  (Activity Monitor averages over its update interval). This is the number the owner's targets
  refer to: at most 30 during any animation, close to 0 at rest with music playing.
- CPU ms: the app's own CPU time (with child processes where the tool reads the coalition).
- GPU: the app itself does no GPU work (SwiftUI's renderer draws on the CPU, `RB_DISABLE_GPU`); its
  pixels are composited by WindowServer. WindowServer ran at 36–43 % CPU on this Mac with or without
  NotchIsland (0.7 % apart, within its own noise), so no cost was moved there.
- Single runs of `anim.py` vary by ±20–40 % for the first opening after a launch (the liquid card's
  outlines are worked out in the background right after launch); the tables give each pass's run
  as measured, and repeated A/B runs are quoted where a decision rested on them.

**How to measure again** (the app running, music playing in Music):
`Scripts/perf/anim.py` (every animation, Activity Monitor's number), `Scripts/perf/events_bench.py
<label>` (every demo event, AirPods cards included), `Scripts/perf/night.py cycle <label> 120`,
`Scripts/perf/states.py <label> 20`, `Scripts/perf/levels_bench.py <label>`, `Scripts/perf/idle.py
180` with `Scripts/perf/coalition.py 180 5` for rest.

### Result in short

| | before | after | |
|---|---|---|---|
| Opening Settings, energy per round (A/B, 3 runs each) | ~2.4 J | ~1.4 J | **−40 %** |
| Opening Settings, Activity Monitor peak (A/B, worst 5 s) | ~370 | ~172 | **−53 %** |
| Opening the panel (home), Activity Monitor worst 5 s | 38.2 | 27.9 | −27 %, now under 30 |
| Siri's clipboard / Siri's app gallery, worst 5 s | 22.5 / 62.5 | 15.3 / 48.7 | −32 % / −22 % |
| Timer page opening, worst 5 s | 12.0 | 8.5 | −29 % |
| Liquid volume card, `top` POWER peak per change | 28.0 | 5.4 | −81 % (CPU max 197 → 78 ms) |
| At rest, music playing (A/B back to back, 2×100 s each) | 0.13 mW (AM ~0.1) | 0.13 mW (AM ~0.1) | unchanged: already at the floor |
| Memory at rest after the tour | 69–73 MB | 59–63 MB | −10 MB |

**Honestly:** the owner's targets were "idle with music close to 0" and "no animation above 30".
Idle with music already sat at ~0.1 in Activity Monitor (0.13 mW, 0.07 % CPU, 0.4 wake-ups/s)
and stays there; the one bump left at rest is the diagnostics launch report for testers (~0.7 s of
CPU, 90 s after a launch, only with diagnostics on). Single animations are under 30 except
**Settings** (still ~170–400 depending on the page opened) and **Siri's app gallery** (~49); rapid
repeated use (`spam-*`) of Siri, the pages and the panel stays above 30. Gains are real but
uneven: large on Settings, the liquid card and Siri's rooms, small or within the noise on the
banners.

### Rest: the fair comparison

The first "before" pass read 0.00 mW at rest for its first minute because the spectrum tap only
started ~70 s after launch in that run, so the rest was re-measured back to back, same state,
battery 57 → 56 %:

| build | round 1: mW mean / median | round 2 | CPU % | wake-ups/s |
|---|---|---|---|---|
| before | 0.137 / 0.140 | 0.126 / 0.110 | 0.07 | 0.34–0.45 |
| after | 0.132 / 0.120 | 0.129 / 0.120 | 0.07 | 0.44–0.45 |

(`after` pass, rest with music, 180 s: steady 0.02–0.15 mW after the first 5 s; paused: 0.0–0.8.)

### What changed (every change kept only with the look, the timing and the behaviour unchanged)

Screenshots of Settings (0.1, 0.25, 0.45 s into its growth and settled, General and Widgets), the
panel (0.2 s and settled), Siri, the volume banner and the finished-timer banner, taken over a still
backdrop with every spring frozen (`demo/freeze`), match the old build's pixels within the noise of
two shots of the same build (≤ 0.1 % of pixels more than 2/255 apart, none of them on the island).

**Settings (the worst: Activity Monitor 245–470 on opening)**
- The island's window draws at 8 bits per channel (`IslandPanel.depthLimit`). SwiftUI's CPU
  renderer had drawn its shadows, blurs, gradients and pictures at 16 bits per channel for the
  near-screen-sized Settings page. A/B: 2.4 J → 1.7 J per Settings round (−28 %), pixels unchanged.
- Opening Settings runs its first 0.7 s on the efficiency cores (`MainThrift.lowPower`, as Siri's
  first opening and Settings' closing already did). The growth itself runs in the render server, the
  page comes in with the same cross-fade. A/B on top of the above: 1.98 J → 1.44 J (−27 %), worst
  5 s 240 → 172. Together with the depth: ~2.4 J → ~1.4 J, Activity Monitor's peak about halved.
- The isolated Settings host no longer gives its hosting view a new root on every island update.

**Idle with music (the spectrum tap behind the bars)**
- A rest between analyses ends on the audio thread (one host-time comparison per I/O cycle) instead
  of a main-thread task: one main-thread wake-up fewer per analysis window.
- Letting go of the tap keeps the device running 2 s before stopping it: every banner, panel peek or
  rebuild of the compact view had stopped and restarted the audio device (~19 ms each, and the
  recording indicator blinking) since 99973f5 — the likely cause of the rest regression seen then.
- Exact digital silence (no recording permission, muted playback, the gap after a song) skips the
  analysis work that could not change anything: ~4× less analyser CPU then, bit-identical output.
- Each hand-over: the debug line is only formatted when debug logging is on; a bar holder without a
  beat no longer copies its presentation layer.
- A new cover is drawn once into Core Animation's own 8-bit BGRA layout (opaque sRGB covers), so the
  render server no longer makes a colour-converted copy of it.

**AirPods and volume/brightness**
- `system_profiler` (read on AirPods events, during the card's animation) runs as one process
  instead of two (`-nospawn`, byte-identical output).
- The audio device-list listener runs off the main thread; the main thread hears only when the
  Bluetooth outputs change (the spectrum tap's own private device no longer re-lists every device
  there).
- Watching macOS's own AirPods card: no window-list read before the card in cover mode, one read
  instead of two after, off the main thread.
- Level writes that change nothing no longer notify observers.
- The volume banner over macOS's card reads the output's name from CoreAudio once per banner, not
  in every evaluation of its body.

**The island**
- An on-battery flag of its own: the battery's level and time left (changing about once a minute on
  battery) no longer re-evaluate the island's root and the compact now-playing view.
- Siri rests on its transition frame, as the panel and Settings do: one window resize fewer for each
  Siri opening, closing and growth (field → rows → list → gallery).
- Fade style: the text halo is not drawn on the pills, where the band under them is solid black and
  a halo changes no pixel.
- Siri's row icons are looked up and drawn off the main thread (same pixels).
- The transport buttons take values instead of a closure: a re-render no longer re-springs their
  interactive glass. The played line waits while its panel is kept hidden.
- Dead code removed: the growth blur that never ran, `MainThrift.run` and its slow-mode net, unused
  glass roles and two unused layout and presentation members.

**Tools:** `events_bench.py` sent `value=` where the app reads `level=` (every volume/brightness row
measured the defaults), now also measures the four AirPods noise-control cards, GPU ms and wake-ups,
and writes JSON; `night.py` drives the music through the island's own media commands (Music's
scripting can hang on an Automation prompt).

### Tried and left out
- **GPU rendering** (`RB_DISABLE_GPU=0`) on top of the 8-bit window: a further ~5–10 % on Settings
  for far more memory (as in September): left out.
- Rejected by review because the user could see or get something different:
  - the tap stopping while the screen is locked: after unlocking, the bars would come back with a
    stale beat from before the lock;
  - no drift compensation on the tap: Apple's documented setup has it on, and nothing was measured;
  - the native mini/small level sliders shown as a picture at rest: not checked on screen;
  - pausing the island's clocks while locked: tied to the tap change above;
  - two changes with no measurable gain: the timer sound loaded ahead, and a demo-only AirPods
    shortcut.
- Declined by the implementers because the look could not stay identical:
  - Siri's in-place morphs moved to the render server: the glass cannot be resized there without
    changing it;
  - Core Animation cross-fades instead of SwiftUI's blur-replace for the pill ↔ panel swap: the
    blur-replace is the look;
  - the symbol effects (bell, drop, AirPods), which are drawn by the system;
  - Siri's answering glow as a Core Animation layer.

### Left for next time (worst first)
1. **Settings' first drawing**: SwiftUI's CPU renderer draws the near-screen-sized page's shadows
   (distance filters), blurs and gradients; ~1.4 J per opening even on the efficiency cores.
2. **Settings ▸ Widgets while open**: 14–16 % CPU continuously (its live previews).
3. **Siri's app gallery** (~49 worst 5 s) and repeated Siri use.
4. **Siri's in-place morphs** (SwiftUI rebuilds the glass, clip and content every frame): would need
   a render-server outline for the glass, which could not be made pixel-identical.
5. **The diagnostics launch report** (testers only): ~0.7 s of CPU 90 s after each launch.
6. **The liquid card's outlines** worked out right after launch (~0.3 s of CPU in the background).

### Tests
`Scripts/test.sh`: 500 of 501 pass. The one failure, `LiquidCardExitTests.eachCardLeavesWithItsOwnLead`,
expects the noise-control card's exit lead 0.25 where the working tree holds 0.20: that is the
uncommitted hand-tuning in `LiquidCard.swift`, not part of this campaign.

## Full tables (the `before` and `after` passes of `measure.sh`, same scripts, same order)

### Animations (Activity Monitor's Energy Impact = coalition mW; worst 5 s window, worst 1 s, CPU ms)

| scenario | AM 5 s before | after | change | worst 1 s before | after | CPU ms before | after | change |
|---|---|---|---|---|---|---|---|---|
| settings | 468.9 | 405.6 | -13 % | 1152 | 1156 | 1198 | 1748 | +46 % |
| spam-siri | 86.0 | 73.2 | -15 % | 135 | 100 | 1542 | 1550 | +1 % |
| siri-apps | 62.5 | 48.7 | -22 % | 168 | 136 | 492 | 391 | -21 % |
| spam-pages | 49.0 | 54.9 | +12 % | 66 | 74 | 1300 | 1196 | -8 % |
| open-home | 38.2 | 27.9 | -27 % | 162 | 113 | 306 | 287 | -6 % |
| spam-open | 38.1 | 33.7 | -12 % | 76 | 61 | 1118 | 1063 | -5 % |
| spam-hover | 26.2 | 26.7 | +2 % | 31 | 30 | 1191 | 1207 | +1 % |
| siri-clipboard | 22.5 | 15.3 | -32 % | 75 | 54 | 388 | 277 | -29 % |
| spam-volume | 21.7 | 20.9 | -4 % | 25 | 24 | 738 | 851 | +15 % |
| spam-open-slow | 17.7 | 20.4 | +15 % | 29 | 34 | 1264 | 1200 | -5 % |
| siri | 13.8 | 12.1 | -12 % | 39 | 36 | 250 | 198 | -21 % |
| open-timer | 12.0 | 8.5 | -29 % | 38 | 31 | 194 | 150 | -23 % |
| timer-done | 11.2 | 11.7 | +4 % | 36 | 32 | 358 | 393 | +10 % |
| volume | 7.1 | 5.8 | -18 % | 18 | 14 | 184 | 217 | +18 % |
| open-shelf | 4.9 | 5.0 | +2 % | 16 | 15 | 127 | 132 | +4 % |
| hover | 3.6 | 3.4 | -6 % | 10 | 8 | 104 | 117 | +12 % |
| battery | 2.8 | 2.9 | +4 % | 7 | 8 | 107 | 119 | +11 % |
| airpods | 2.6 | 2.4 | -8 % | 7 | 6 | 97 | 120 | +24 % |


### Single events (own process: CPU ms, idle wakeups, top's 1 s POWER peak)

| event | CPU ms before | after | change | wakeups before | after | POWER peak before | after |
|---|---|---|---|---|---|---|---|
| volume?level=0.4 | 80 | 94 | +18 % | 18 | 33 | 3.5 | 4.3 |
| brightness?level=0.6 | 83 | 93 | +12 % | 11 | 34 | 3.7 | 4.8 |
| charging | 91 | 98 | +8 % | 7 | 42 | 3.4 | 5.3 |
| unplug | 94 | 95 | +1 % | 5 | 36 | 4.2 | 4.6 |
| low | 82 | 94 | +15 % | 9 | 41 | 3.7 | 4.6 |
| timerdone | 344 | 292 | -15 % | 25 | 196 | 12.9 | 13.0 |
| drop | 67 | 84 | +25 % | 7 | 36 | 3.2 | 4.6 |
| airpods | 78 | 116 | +49 % | 38 | 45 | 4.6 | 5.3 |
| airpodsmode?mode=anc | 77 | 94 | +22 % | 31 | 26 | 4.2 | 3.9 |
| airpodsmode?mode=transparency | 78 | 101 | +29 % | 23 | 50 | 3.5 | 5.2 |
| airpodsmode?mode=adaptive | 81 | 99 | +22 % | 26 | 53 | 3.5 | 4.8 |
| airpodsmode?mode=off | 73 | 93 | +27 % | 29 | 42 | 2.3 | 3.3 |
| media | 23 | 36 | +57 % | 3 | 5 | 0.2 | 2.6 |
| siriapps | 378 | 476 | +26 % | 14 | 26 | 18.8 | 27.1 |
| siriclipboard | 303 | 210 | -31 % | 10 | 43 | 17.1 | 12.8 |


Single events are the app's own CPU only (the AirPods noise-control rows start `system_profiler`, a
child process, which `anim.py`'s coalition numbers include). The `after` pass ran with the spectrum
tap following the music from the start, the `before` pass without it for its first minute (see
above): part of the extra wake-ups per event are the tap's I/O cycles.

### Soak scenarios (night.py: CPU %, top POWER mean / peak, memory peak MB, wakeups/s)

| scenario | CPU % before | after | POWER peak before | after | MB peak before | after | wakeups before | after |
|---|---|---|---|---|---|---|---|---|
| rest+music | 0.11 | 6.29 | 0.3 | 43.7 | 69 | 63 | 0.6 | 16.5 |
| open-home | 3.26 | 8.62 | 11.0 | 54.5 | 72 | 71 | 1.1 | 18.0 |
| open-timer | 2.08 | 1.80 | 6.3 | 5.5 | 72 | 61 | 4.7 | 4.2 |
| open-shelf | 1.78 | 1.60 | 5.3 | 4.2 | 71 | 61 | 4.9 | 4.7 |
| hover | 1.71 | 1.51 | 5.1 | 4.2 | 71 | 61 | 3.6 | 4.1 |
| siri | 2.84 | 1.86 | 8.3 | 6.1 | 71 | 62 | 1.6 | 4.7 |
| siri-apps | 6.21 | 4.76 | 19.2 | 12.5 | 72 | 62 | 1.7 | 6.0 |
| siri-clipboard | 4.70 | 3.05 | 18.2 | 13.2 | 71 | 60 | 2.2 | 4.2 |
| volume | 2.69 | 2.51 | 11.8 | 8.0 | 70 | 59 | 13.5 | 9.2 |
| battery | 1.42 | 1.57 | 4.3 | 4.9 | 70 | 59 | 2.2 | 3.7 |
| airpods | 1.09 | 1.11 | 3.6 | 1.3 | 70 | 59 | 4.7 | 3.8 |
| timer-done | 2.93 | 2.38 | 13.5 | 10.6 | 70 | 59 | 14.2 | 11.5 |
| drop | 0.91 | 0.80 | 2.4 | 2.9 | 70 | 59 | 3.4 | 3.4 |
| track-change | 0.65 | 0.55 | 3.0 | 0.4 | 70 | 59 | 0.5 | 0.3 |
| settings | 7.35 | 6.82 | 35.1 | 32.6 | 120 | 120 | 5.0 | 1.8 |
| after-settings | 0.10 | 0.10 | 0.3 | 0.2 | 73 | 60 | 0.4 | 0.2 |
| rest-paused | 0.10 | 0.09 | 1.4 | 1.0 | 73 | 60 | 0.4 | 0.7 |
| open-home-paused | 2.01 | 1.68 | 6.6 | 5.4 | 73 | 62 | 2.9 | 1.1 |
| rest+music-again | 0.17 | 0.16 | 0.2 | 0.3 | 72 | 60 | 0.3 | 0.4 |
| rest-1m | 0.67 | 0.10 | 1.6 | 0.3 | 72 | 60 | 0.4 | 0.4 |
| rest-2m | 0.08 | 0.08 | 0.2 | 0.2 | 72 | 60 | 0.4 | 0.3 |


In the `after` soak, the first two scenarios (rest+music, open-home) caught a ~40 s burst of 6–9 %
CPU that no other pass or A/B showed and that could not be traced afterwards; every other
scenario is at or below its `before` value.

Steady states (panel pages and Settings left open, `states.py`, measured back to back on both
builds with music playing): the same within noise on both — expanded home ~3.4 % CPU, Settings ▸
Widgets **~14–16 % CPU for as long as it stays open** (its live previews), everything else under
0.5 %. The first `before` pass had read Widgets at 2.3 % with the bars not yet following the music.

### Liquid volume card (levels_bench, per change)

CPU 82 → 74 ms (max 197 → 78), top POWER mean 2.68 → 1.84, max 28.0 → 5.4.


## December 26 2026: the new features after 0.9.5, at rest and open

Release builds, on the charger, a still backdrop, 3-6 s each, old and new in turn; medians. "WS" is WindowServer's whole
power, so it holds whatever else is on the screen (~5-15 mW with nothing going on). One Mac, one night: the ratios are
sound, the last digits are not.

| what | before | after |
|---|---|---|
| Panel open, "Claude Code is working" row, WS | 513-557 mW | 148-204 mW |
| An agent's question, the panel kept hidden under it, WS | 144 mW | 16 mW |
| Panel open while recording, app CPU | 35-43 ms/s | 17-19 ms/s |
| Panel open while recording, WS | 40-57 mW | 25-28 mW |
| Footprint after launch (the menu bar's menu made on opening) | 61.9 MB | ~61.6 MB |
| Footprint after lyrics were open once | 72.1-72.2 MB | 70.8-70.9 MB |

- The row's dot (six points, `PulsingDot`) had the panel's glass rendered whole ~50 times a second. It is now in a window of
  its own while the panel stands still (`FloatingDot`), at the same pace: brightness over time measured from 60 fps
  recordings is the same (49.7-93.6 before, 49.9-93.4 after), and the change between the two is not seen.
- The same dot went on in the panel kept hidden under a question's card. It stops once the panel has closed.
- The row's time was SwiftUI's timer text, which updates the panel's whole graph several times a second: now `TickingClock`.
- Lyrics' pictures are cut to their letters, and waiting windows are asked for three attributes in one call. Their energy is
  within the noise.
- The line of lyrics being sung as the page turned or the panel closed ran to its end unseen: ~970 mW behind the Battery page
  against 17-36 with nothing under it, ~210 under a question's card. It rests with its page now (`UnseenRest`), and goes on
  from where the song is when shown again.
- Memory: closed on What's New, the panel was kept on it for ten minutes though no opening comes back to it. The page the next
  opening shows is kept in its place 1.5 s after the close: 104 -> 88 MB (footprint, from 61 after launch; A B A).
- Tried and left: the visible lyrics in a window of their own, as the dot: 580 -> 460 mW only, for a second path of scrolling,
  clicks and page turns. Looked at and clean: every new activity, the Lock Screen and Settings' pages have no layer animating
  unseen (all of the app's layers listed with their animations).
