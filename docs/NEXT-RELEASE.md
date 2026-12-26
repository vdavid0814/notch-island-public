# What the next release brings (draft)

What a user would notice of the work after 0.9.5 (61). Nothing here is released, and 0.9.5's own notes (`ReleaseNotes.current`,
the README, GitHub) stay as they went out. When the user asks for a release, the `whats-new` skill makes the page, the README
section and the GitHub notes from this list, against the app as it is then; the pictures are made then too. Add to it at every
commit; empty it once the release is out.

## Highlights, the strongest first

| Slot | Title | Caption |
|---|---|---|
| 2 | Join calls from the notch | Shortly before an event the notch shows its title and the time left. Click Join when it’s a call. |
| 0 | Sing along with lyrics | Turn on Lyrics to see each line as it’s sung, on a widget or under the notch. |
| 5 | Answer coding agents | See all of what Claude Code or Codex asks, then click Allow or Deny. |
| 1 | Music on the Lock Screen | Point at the cover to play, pause or skip without unlocking. Off until you turn it on. |
| 6 | See what’s going on | Recordings, calls, updates and agents get a row and a button under your widgets. |
| 3 | A new app icon | Light, dark, clear and tinted, to match your other icons. |
| 4 | Lyrics beside your music | Turn on Lyrics on a wide Now Playing widget. |

Summary: Join calls, follow lyrics and answer coding agents, all from the notch.

## Features

- **Join calls from the notch.** A few minutes before an event the notch shows its title and how long is left. With Zoom, Google
  Meet, Teams, Webex, FaceTime and others it has a Join button, and comes again as the call starts. It needs access to your calendars.
- **Lyrics.** Turn on Show lyrics in Settings to see the line being sung. The Lyrics widget has all of them: scroll through, or click
  a line to play from there. Five seconds after you stop scrolling it returns to the line being sung.
- **Lyrics in Now Playing.** From 8 × 2 on, the widget can show the words beside the player. Double-click the title to put them away
  or bring them back.
- **Permission requests.** Claude Code’s and Codex’s questions come to the notch in full, with Allow and Deny. Questions of other apps
  that wait behind windows are announced, with a button that takes you there.
- **Agents at work.** A small terminal beside the notch shows that an agent is working, and a notice says when it is done.
- **The Lock Screen.** Choose the song and its controls, a timer, or the battery while charging.
- **Live rows.** Recordings, calls, updates and agents have rows of their own under the widgets of the open island.
- **New app icon** in the light, dark, clear and tinted styles of macOS.

## Performance

- Opening Siri and Settings no longer updates the whole app for its menu bar icon.
- The panel is prepared at every hover delay in Settings, the shortest included.
- Turning pages takes less work, and the hidden panel no longer animates while the charging card is shown.
- The open island uses much less energy while a coding agent works (about 520 → 150 mW), and so does an agent’s question that comes
  after the island was open (about 144 → 16 mW).
- Lyrics on a page you have left no longer use energy unseen.
- About 15 MB less memory after closing What’s New.
- Less work each second while the screen is recorded and the island is open.

(Numbers: `docs/ENERGY-LOG.md`, December 24 to 26. Take only what is measured there.)

## Fixes

- Clicks and slider presses are felt once; the island’s own pulse used to come on top of the trackpad’s.
- The place in the song was up to a second ahead with some players. The line and its times now move together.
- Swiping sideways over the lyrics no longer pushes the island’s page along.
- The first letter of a line of lyrics is lit with the rest.
- Bluetooth and other switches no longer jump back for a moment after a click.
- The island no longer closes when it gets smaller under the pointer.
- Up Next keeps your meetings when the calendar is very full, and follows sleep and time zones.
- Pages, widgets and styles saved by a newer version are kept rather than dropped.

## Good to know

- Lyrics, the Lock Screen and Permission Requests are off until you turn them on.
- To find lyrics, each song’s title, artist and length are sent to lrclib.net. Music in browsers is a switch of its own.
- Anyone at your Mac can see and use what you show on the Lock Screen.
- Turning on Permission Requests adds hooks to Claude Code’s or Codex’s settings; turning it off removes them. Codex asks you to trust
  them once.
- With the pointer over the lyrics a sideways swipe does not turn the page. Swipe anywhere else on the island.
- Reports leave out your name, your Mac’s name, folders and song titles.
