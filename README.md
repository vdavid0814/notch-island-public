# Notchev

Turns the MacBook notch into a Dynamic-Island-style surface made of Liquid Glass.
Rest the pointer on the notch and it grows into a panel; music, timers, battery
events, volume/brightness and dropped files live there the rest of the time.
On a screen without a notch, such as a monitor or a MacBook Air M1, it is a capsule
that floats under the top edge instead, or only a faint line.

Notchev was called NotchIsland until version 0.9.7. It is the same app: updating keeps your settings and permissions.

<p align="center">
  <img src="docs/Notchev.png" width="220" alt="Notchev">
</p>

<h2 align="center">
  <a href="https://notchevapp.com">See the Notchev website</a>
</h2>
<p align="center">
  <a href="https://notchevapp.com"><img src="docs/website.jpg" width="640" alt="The Notchev website: the island open under a MacBook's notch"></a>
</p>

<h2 align="center">
  <a href="https://notchevapp.com">Buy Notchev</a> &nbsp;·&nbsp; <a href="https://github.com/vdavid0814/notch-island-public/releases/latest/download/Notchev.dmg">⬇&nbsp;Download Notchev v0.9.9 (.dmg)</a>
</h2>
<p align="center">
  <sub>Opens with the license key from your purchase · macOS 27 · Mac with Apple silicon, with or without a notch · <a href="#download">How to install</a></sub>
</p>

What every version brought: the **[Releases page](https://github.com/vdavid0814/notch-island-public/releases)**.

---

## What's new in v0.9.9

A new shelf for files, screenshots and copied text, clearer questions from your agents, and a lighter app.

### The biggest changes

- **A new shelf, as large as you need.** Files lie on the same glass as your widgets, and pictures are much larger and keep their shape. The button in the shelf's top left corner grows it over the screen, with every file on it.
- **Screenshots on the shelf.** Each one you take lies there too, ready to drag. macOS saves it as always.
- **Agents ask clearly.** When one needs your OK, the large line says what for ("Build the app and run its tests", "Edit forecast.ts"), and the line under it who asks. The whole command or change stays below.
- **Pick several at once.** Draw a box around files, as in Finder. Then copy, AirDrop or share them together.
- **Lighter on the battery.** Opening and closing the island takes 45% less energy than before this work. It looks and moves the same.
- **Copied text waits too.** The last 20 texts you copied lie on the shelf for a day.
- **About 300 fixes.** The ones you may have met are below.

### Features

- **Over the whole screen.** Click the button in the shelf's corner to see every file at once. Click beside the shelf to go back. Drag over it and it stays large; slip off for a moment and it waits.
- **Copied text as paper.** Each text you copy lies there as a sheet with its beginning on it. Click it to read it all and pick a passage, or drag it out. Choose for how long in Settings ▸ Live Activities ▸ Shelf: an hour, a day or not at all.
- **Screenshots, for as long as you like.** The shelf shows them for an hour, a day or a week. After that it can also move the file to the Trash or delete it, if you choose so. One you moved, renamed, changed or tagged is always kept.
- **Draw a box.** Start on any free spot of the shelf. ⌘-click adds one more file, and a click elsewhere lets them all go.
- **Copy All.** One button copies everything on the shelf, files and texts together. Pick a few first, and it copies just those.
- **Films and sounds.** Click a film on the shelf to play or stop it, and drag its line: the picture follows. Closing the island pauses it.
- **Volume without taps.** The trackpad taps at each step as you change the volume or the brightness in the notch. Turn off just that with **Haptic feedback** in Settings ▸ Live Activities ▸ Volume and Brightness.
- **Into the notch.** As the island closes, a soft black comes out of the notch and the glass melts into it. It opens the same way.

### Performance

Measured on a MacBook Air M5, the builds before and after this work in turn:

- **Opening and closing: 45% less energy**, and **48% less** for turning a page.
- **Music beside the notch: 71% less power.** A lyric line under the notch takes a little over a third of what it did.
- **Settings left open** costs next to nothing while you only look at it, and typing in Siri takes about a third less.
- **Films and games.** With the island closed, whatever moves on your screen costs hardly more than without Notchev.
- **Smooth on a busy Mac.** The icons beside the notch now move with the rest as it opens and closes, even while the Mac works hard.
- **Less memory.** After a look around Settings, about 10 MB less stays in use.

### Fixes

- **Settings stay as you set them.** "Videos and browsers" turned off in Music stays off after a restart, a saved style that lacks one of your pages keeps your island too, and a size of its own for the shelf no longer moves Home's widgets.
- **Nothing on the shelf is lost.** One damaged file no longer empties the whole shelf, and screenshots dragged in one after the other all arrive.
- **Every copy is kept.** All you copy after a break is in Clipboard, not only the last.
- **The capsule opens at the edge.** Throw the pointer to the top edge, and it opens.
- **The island stays open** as it gets smaller under the pointer, and what you open from the large shelf is in front of it.
- **Siri.** Return opens an app or file with a long name instead of asking Siri. Numbers such as 1.234,56 are read as on your Mac, and Return after Empty Trash empties the Trash.
- **Music and videos.** The line and times follow videos and podcasts at any speed, Repeat One starts the line and lyrics again, and a title with several dashes keeps the song's name.
- **Sound Output** names the new device at once.
- **Notices.** A loose charger cable no longer opens the notch twice, and a timer that ends on a locked Mac is told when you are back.
- **Agents that ended** no longer stay at work beside the notch, and you are told one is done while another's question waits.
- **Calendar** events show up as soon as you allow them, and headphones of other makers are no longer taken for AirPods.
- **It says why.** An update that can't be installed, or a window that can't be anchored, now tells you the reason.
- **Private reports.** They no longer name your displays, AirPods or other computers, nor carry the beginning of texts dropped on the shelf.
- **Fans go back.** macOS has them again, also with the last fan widget taken off.

### Good to know

- **macOS may ask once.** To see new screenshots, Notchev looks into the folder they are saved in, usually the Desktop. Click Allow.
- **Rather without them?** Turn off **Add screenshots** in Settings ▸ Live Activities ▸ Shelf. macOS saves them as before.
- **Passwords stay away.** What a password manager copies never comes to the shelf. Set **Keep copied text** to Off, and no text does.
- **Scroll up and down.** A full shelf now scrolls down, row by row. A sideways swipe always goes to the next page.
- **First pick, then open.** With several files picked, a click leaves just that one picked. The next click opens it.

## What's new in v0.9.8.1

No notch? On a MacBook without one and on a monitor, Notchev is now a capsule that floats under the edge of the screen and springs open.

### The biggest changes

- **A capsule where there is no notch.** On a monitor and on MacBooks without a notch (the 13-inch Air and Pro with M1 or M2, the MacBook Neo), the island is a capsule of its own. Point at it and it springs open; as it closes it hops back into place.
- **All the notch can do.** Music, timers, meetings, volume and brightness, your AI agents, the shelf and search are all there, as they are at a notch.
- **Capsule or line.** Prefer less? Choose the faint line that was there before. It shows nothing while the island is closed.
- **Close the MacBook and it moves.** With the lid closed the island is on your monitor, also when you set it to the MacBook.
- **Clear, Fade or Black.** With Clear the closed capsule is see-through too, with the blur and color you set for the background. With Fade it is black and fades when open. With Black it is all black.
- **A new welcome.** The first opening has a warm new look, and it comes back after a reinstall if permissions are missing.
- **Fewer Allow cards.** What T3 Code allows by itself no longer asks you at the notch.

### Features

- **Your size.** Set the capsule's width, height and distance from the top in Settings ▸ General ▸ **Closed Island**, or **On the Monitor** if your MacBook has a notch.
- **The line's own settings.** Its visibility, length and thickness are in the same place. What needs room beside a notch is gray in Settings while you use it, with a button that takes you to the capsule.
- **Out of the way of full-screen apps.** The closed capsule hides over an app in full screen, so it covers nothing of it. Point at the top edge to bring it back. Notices still come. **Hide over full-screen apps** switches this off.
- **Asked at the start.** On a Mac without a notch, the first opening asks whether you want the capsule or the line, and shows each at the top of the screen as you pick.
- **Pictures of your own island.** Without a notch, every picture in Settings shows the capsule or the line, and the words say it that way.

### Fixes

- **"Notchev Not Opened" again and again.** After deleting Notchev and downloading it again, macOS's warning could keep coming back while an AI agent such as Claude Code was working, until the app was allowed. Now it comes once.
- **Allow cards with nothing to allow.** T3 Code's agents put up a card for things T3 Code had already allowed (full access, or allowed for the whole session), and it stood there until the command was done. Now a card comes only when T3 Code really asks you.
- **The setup screen after a reinstall.** Downloaded again and put in by hand, Notchev shows it for the permissions that are missing. Your settings and widgets stay.
- **Openings stay whole.** Now and then the island's content was cut off while it opened. Now it grows with it every time.
- **Quick with the pointer.** Flicked to the notch or off it, the pointer was sometimes missed: the island opened late, or stayed open until you went back to it. Now it opens and closes right away.
- **Every click is felt.** When you opened and closed the island quickly, the trackpad often left out the click for one of them. Now you feel each one.

### Good to know

- **A MacBook with a notch stays as it is.** The capsule is only for screens without one.
- **Used to the line?** After this update you see the capsule. Choose **Line** in Settings ▸ General to have the line back.
- **Displays** is in Settings ▸ General only while a monitor is plugged in.
- **Codex in T3 Code** is answered in T3 Code. Its card in the notch takes you there.

## What's new in v0.9.8

One look for all your widgets, pages that stay with your fingers, and lyrics from the moment you add them.

### The biggest changes

- **One look for all widgets.** Pick a background, a color and an opacity for one widget in Customize Look, then click **Apply to All Widgets**: every widget on every page has it. What you set stays as you set it. Changing the island's look no longer changes colors by itself.
- **Pages stay with your fingers.** Swipe with two fingers and the page moves exactly as they do, also when they rest halfway or draw an arc. It turns a little earlier, and a quick flick is enough.
- **Lyrics right away.** Add the Lyrics widget, or switch lyrics on in Now Playing, and the words are there. There is no switch to turn on first, and songs playing in a browser are included.
- **System as bars or dials.** Processor, graphics and memory are always bars, or dials if you switch **Dials** on. What you arrange in Customize is kept for each of the two.
- **All permissions in one go.** Settings ▸ About ▸ Permissions ▸ **Allow Everything** brings up each one that is missing, opens System Settings at the right list and shows on a card beside it what to click. The next one follows by itself.

### Features

- **Notch Background.** Blur or color what is behind the whole notch, as for a widget. It is in Customize Look, in Customize and in General.
- **All of a widget's settings at once.** In Customize Look they fit under the preview, with nothing to scroll. A color's mixer opens out of its Mix button and leaves the elements in view.
- **Lyrics on Wi-Fi only.** A switch in the Lyrics widget's settings, off at first. It looks for no lyrics over mobile data or a phone's hotspot; the ones already on your Mac still show.
- **Liquid Glass sliders** in Settings and Customize Look.
- **Only what you use.** A feature that is switched off in Settings shows only its switch. Its picture and options come back when you turn it on.
- **A new first opening.** On a new Mac, a full-screen welcome goes through every permission: what it is for in one line, a short film of where to click, and an arrow at the right button. You can turn down any of them, or finish later. At the end you choose whether to help with diagnostics: not at all, the usual ones or detailed ones.
- **A finished start.** A new Mac begins with music, lyrics, a timer, screen recording and the chip's temperature on Home, and with a Battery and a System page.
- **Into Applications.** Opened from the disk image, Notchev shows how to drag it into Applications first. If it is already there, it opens that one.
- **The key in one click.** Paste puts your license key in and activates it.

### Performance

- **Always ready.** The panel opens at once after a launch and after hours of rest, and nothing on it loads again. Every page is there for the first swipe. Opened again while it closes, it turns round where it is.
- **Sliders keep up.** They stay under the pointer however fast you drag, and the number beside them follows at every step.
- **Send takes no time.** Report a Bug and Request a Feature close at once, and what you wrote goes by itself. Without a connection it waits and goes later.
- **Fewer reports.** With diagnostics on, a full report goes only when something really broke, not after a force quit or at every launch without Accessibility.

### Fixes

- **Backgrounds stay as you set them.** Changing the island's look or a widget's background could change colors and opacity. The notice about it is gone, too.
- **System stays inside its widget.** After a switch, its parts could run out of the widget or over one another.
- **The graph's names.** System's graph keeps its CPU, GPU and RAM names whatever time it covers.
- **Pages no longer jump back** when your fingers rest or move in an arc.
- **Volume and brightness leave on time.** They stay exactly as long as you set. With the pointer on them they wait 2 seconds longer.
- **No more stray labels.** The little gray labels that popped up under a resting pointer are gone, on the island and in Settings.
- **Complete bug reports.** On a busy Mac, the newest hours were missing from the diagnostics of a report.
- **Back after an update.** Notchev could stay closed after it updated itself. From this version on it makes sure that it opened again.
- **No question out of nowhere.** A new Mac asked about Apple Music at the first launch without a reason. Now it has its turn and says why.

### Good to know

- **Your setup stays as it is.** The new start is only for a Mac that never had Notchev. Your pages, widgets and settings don't change.
- **If Notchev is gone after this update,** open it from Applications. The version before could stay closed, though the update went in.
- **Accessibility still takes a few clicks.** On macOS 27.3 and later you add the app there by hand. Notchev opens the list and shows the steps beside it.
- **Lyrics and the internet.** Where you show lyrics, the song's title, artist and length go to lrclib.net, videos in browsers included. Where you don't, nothing is sent.
- **New widgets** come on a plate at 20 %. A new Battery Chart comes without the level, and a new System with graphics too.
- **Have a coupon?** It goes in on the payment page, at Add promotion code.

## What's new in v0.9.7.2

A small update without new features. License keys now come from notchevapp.com, and the one you have keeps working by itself.

## What's new in v0.9.7.1

NotchIsland is now Notchev, with a license key of its own.

### The biggest changes

- **A new name.** NotchIsland is called Notchev from now on, in Applications, in the menus and on its website, [notchevapp.com](https://notchevapp.com). It is the same app: your widgets, settings and permissions stay, and the app in Applications takes the new name by itself.
- **A license key.** Notchev is sold now, once and without a subscription. It asks for the key from your purchase when it opens, once on each Mac. A purchased key works on two Macs.

### Features

- **Your purchase in Settings.** Settings ▸ About ▸ License shows the last characters of your key, takes you to your purchase and the Macs it is used on, and takes the key off this Mac so you can use it on another one.

### Fixes

- **Clearer steps.** The steps for Accessibility in Settings ▸ About ▸ Permissions show their bold words as bold. They had asterisks around them.

### Good to know

- **If you already use NotchIsland.** After this update it asks for a key too. Write to support@notchevapp.com if you don't have yours.
- **It works without internet.** Only putting the key in needs a connection. Notchev looks at the key once a day, and stays open when it can't. Only a refunded or switched-off key closes it.
- **Codex asks once more.** The app has a new name, so trust its hooks again when Codex asks.
- **What the seller sees.** Polar, who sells Notchev, gets your key, a code made from the Mac's hardware ID (the ID can't be read back from it) and the Mac's model.

## What's new in v0.9.7

Your AI agents at a glance, an island that stays put as you swipe, and a clearer Settings.

### The biggest changes

- **All your AI agents at the notch.** Claude Code, Codex and ChatGPT, Antigravity, Vibe and T3 Code each show their icon beside the notch, with a dot that says how they are: gray at work, yellow waiting for you, green done, red stopped by an error. They connect by themselves, also one you install later, and work in the terminal, in editors and in their own apps.
- **It stays put as you swipe.** Going from one desktop or full-screen app to another, the island used to slide away and come back a moment later. Now it stands still at the notch, and so does Settings.
- **A clearer Settings.** Live Activities was one long page; now **Music** and **AI Live Activities** have pages of their own. Every section starts with its switch and a picture of what it does, and what you turn off goes gray and folds its options away.
- **What each agent is up to.** Open the island and every chat has a row: what it is about, what was said last and how long it has been at it. A button takes you there, and ✕ closes a finished one.
- **A chart like the iPhone's.** The Battery Chart widget has wider bars in the iPhone's colors. Hours on the charger are green with a bolt on top, even when the battery is full, and the hours your Mac slept have bars too. Your own colors, corners and sizes stay as you set them.

### Features

- **Choose your agents.** Click an agent in Settings ▸ AI Live Activities to switch it off or on. The page also shows how each one is: connected, not installed, or what it still needs from you.
- **Beside your music.** Your music, timer or call stays next to the notch, with up to four agents' icons outside it. You can turn this off, or show only the agent that needs you most.
- **Your other computers.** T3 Code also brings the agents it runs on your other computers. Each row names the model (Claude, ChatGPT, Gemini, Mistral and others) and the computer.
- **Out of your way.** An agent's icon hides while its app is in front, and none shows over a video in full screen. A notice still comes when an agent asks something or is done.
- **More to choose.** New switches decide whether agents show while they work, what their rows say, and whether you answer in the notch. Questions from agents and from other apps each stay for a time of their own.
- **Accessibility help.** On macOS 27.3, Accessibility moved to a list where every app is added by hand. Notchev opens that list and shows the steps beside it.
- **Set up on the first launch.** On a new Mac, Notchev now asks for what its features need one after another as it starts. An update asks for nothing.

### Fixes

- **No more double taps.** Closing Settings, pressing a button or dropping something could still be felt twice on the trackpad. Now it's one tap, even when you press firmly.
- **Done shows as done.** When Claude finished in its own app, the notch often didn't notice. Now its dot turns green and stays until you open the chat.
- **Every question counts.** The dot also turns yellow when Claude Code asks you something or shows its plan, not only when it needs a permission.
- **Music is back at once.** Your music returns the moment you leave a full-screen video, and no longer blinks when you only swipe past one.
- **Agents reconnect.** If a second copy of Notchev took over your agents, they come back by themselves.
- **100% is easier to read.** A full battery in the top bar has wider digits, with the bolt close behind, as in the menu bar.

### Good to know

- **Your agents' settings.** Notchev now adds its hooks to the settings of the agents on your Mac by itself, and keeps a copy of each file. Turn off **Show AI agents** in Settings ▸ AI Live Activities to take them out again. If you had turned off every agent in 0.9.6, they stay off. Everything stays on your Mac.
- **Codex asks you once.** Trust Notchev's hooks when Codex asks, type `/hooks` in Codex, or open Settings ▸ Hooks in ChatGPT.
- **T3 Code has to be open.** Agents on other computers show only while T3 Code is open on this Mac. Notchev only reads what they do, so answer them in T3 Code.
- **Not from the cloud.** Chats that run in the cloud can't be seen, such as tasks Vibe runs at Mistral.
- **New places in Settings.** Lyrics moved to Music, and displays to General. The Widgets page is called Customize Look now.

## What's new in v0.9.6

Join calls, follow lyrics and answer coding agents, all from the notch.

### The biggest changes

- **Join calls from the notch.** A few minutes before an event in your calendar, the notch shows its title and how long is left. Calls in Zoom, Google Meet, Microsoft Teams, Webex, FaceTime and others get a Join button, and the notice comes again as the call starts.
- **Lyrics.** See each line as it's sung, under the notch or on the new Lyrics widget. On the widget you can scroll through all the words, or click a line to play from there. Five seconds after you stop scrolling, it returns to the line being sung.
- **Answer coding agents.** When Claude Code or Codex asks for a permission, the notch shows everything it wants to do, with Allow and Deny. Only your click allows anything, and Claude Code and Codex each have their own switch.
- **Music on the Lock Screen.** While your Mac is locked, point at the cover beside the notch to play, pause or skip. You can also show a timer, or the battery while charging.
- **Rows for what's going on.** Recordings, calls, updates and agents now have a row of their own under the open island's widgets, each with the button you need, such as Stop or Join.

### Features

- **Lyrics in Now Playing.** From 8 × 2 on, the widget can show the words beside the player. Turn on Lyrics in the widget's settings, then double-click the song's title to hide the words or bring them back.
- **Up Next widget.** Your coming events with their times and calendar colors. Click an event to open it in Calendar, or join its call right from the widget.
- **Choose your calendars.** Pick which calendars count, how early the notice comes, and whether to show only events held in a call.
- **Agents at work.** A small terminal beside the notch shows that an agent is working, and a notice tells you when it's done. Point at the terminal to see what each agent is working on.
- **Hidden questions.** When an app or macOS asks something in a window behind others, the notch tells you and takes you there. It never answers for you.
- **New app icon.** Notchev's new icon comes in light, dark, clear and tinted versions and changes with your macOS icon style.

### Performance

- **Lighter openings.** Opening Siri or Settings no longer makes the whole app update for its menu bar icon.
- **Ready at any delay.** The island now prepares while you hover at every delay you can set, including the shortest one.
- **Lighter page turns.** Turning pages with two fingers takes less work, because everything on a page now moves as one.
- **Nothing moves unseen.** The closed island no longer animates its hidden widgets, for example while the charging card is showing.

### Fixes

- **One click, one tap.** Clicks and slider presses are felt once on the trackpad. They used to be felt twice.
- **Exact place in the song.** With some players the time was up to a second ahead. The progress bar and its times now move together.
- **Switches stay put.** Bluetooth and other switches no longer jump back for a moment after you click them.
- **No surprise closing.** The island no longer closes when it gets smaller under your pointer.
- **Newer settings are kept.** If you return to 0.9.6 from a later version, it keeps the pages, widgets and styles it doesn't know.
- **Anchored windows recover.** If macOS stops the live view of an anchored window, it starts again by itself, unless you chose Stop Sharing.

### Good to know

- **Off until you want them.** Lyrics, the Lock Screen and Permission Requests are off. Turn them on in Settings ▸ Live Activities.
- **Calendar access.** Event notices and the Up Next widget need access to your calendars. Your events are read only on your Mac.
- **Where lyrics come from.** To find lyrics, each song's title, artist and length are sent to [lrclib.net](https://lrclib.net), a free library its users add to. Music in browsers has a switch of its own, and not every song has lyrics.
- **Visible while locked.** Anyone at your Mac can see what you show on the Lock Screen and use the song's controls.
- **Agents' settings.** Permission Requests adds hooks to Claude Code's or Codex's settings and keeps a copy of the file. Turning it off removes them. Codex asks you to trust them once.
- **Swiping over lyrics.** With the pointer over the words, a sideways swipe doesn't turn the page. Swipe anywhere else on the island.
- **Bug reports.** Reports now leave out your name, your Mac's name, folder names and song titles.

## What's new in v0.9.5

Widgets were rebuilt: they fit every size, song titles show in full, and you can preview each size before adding a widget.

### The biggest changes

- **Widgets that fit every size.** Drag a corner of a widget in Settings ▸ Widgets and its text, buttons and graphs rearrange to fill the space, from a single row to the largest size. System, for example, goes from short bars to a full graph with every value beside it.
- **Preview sizes in the gallery.** Each widget's card in the gallery now shows it at its different sizes. Swipe the card with two fingers, click the dots under it or use the arrows, and Add places the widget at the size you see.
- **Full song titles.** On Now Playing, a long title gets smaller or takes another line instead of being cut off. Title and artist now have matching text sizes, with the same small gap between everything on the widget.
- **Each size keeps its layout.** Move parts around at one size without changing the others. When you return to a size later, your arrangement is exactly as you left it.
- **Simpler text settings.** Each text in Customize now has one Size and a number of Lines. For text that's too long, choose Shrink to keep it whole, or Cut to keep its size.

### Features

- **More detail at larger sizes.** Disk Space, Memory and Battery Health add a bar and a second fact when there is room. Clock Face adds the time in digits, and Calendar shows today's date large.
- **Test short and long titles.** While you customize Now Playing, a panel under the editor shows it with a short title, the current one and a long one, so you can see how your changes work for any song.
- **Widgets fit the free space.** Add or drop a widget where space is tight and it takes the largest size that fits there.
- **Glass buttons on widgets.** Buttons on widgets now use Liquid Glass by default, and the main one, such as Play or Start, is tinted. You can still change each button in Customize.
- **New Settings pictures.** The photographs of the island in Settings were retaken with the new widgets.

### Fixes

- **Graph names stay visible.** CPU, GPU and RAM no longer disappear from small graphs. The time labels get shorter first to make room for them.
- **Captions show in full.** When space is tight, widgets use shorter wording or smaller letters instead of ending in the middle of a word.
- **Aligned parts line up exactly.** Parts you center or align in Customize now share the same line. Before, they could be up to a point apart.
- **One unit for app energy.** Usage by App shows every app's energy in the same unit, so you can compare the numbers at a glance.
- **Page pop-ups stay in place.** The pop-ups for adding, editing and removing a page no longer drift from their button when Settings scrolls.
- **Steady battery number.** The battery percentage in the top bar keeps the same digit style when you plug in or unplug your Mac.

### Good to know

- **Your arrangements stay.** Widgets you arranged by hand look the same after the update. Widgets you never customized use the new layouts.
- **Trying the new layout.** To give a customized widget the new layout, open it in Customize and click Reset Widget. This clears your changes to that widget.
- **Shared by all sizes.** Colors and fonts apply to every size of a widget. Only the positions and sizes of its parts belong to one size.
- **One size for each text.** One Size setting replaces Largest and Smallest. Sizes you set in earlier versions are converted automatically.
- **Now Playing at small sizes.** The smallest sizes show only the title and Play. Make the widget larger for the cover, the artist and the other buttons.
- **When titles still get cut.** A text set to Cut keeps its size and ends in "…" when it's too long. Choose Shrink to see it whole.

## What's new in v0.9.4

The island now springs out of the notch like the iPhone's, with a shelf preview and Liquid Glass buttons.

### The biggest changes

- **iPhone-style opening.** The island now springs out of the notch with a little bounce, the way the Dynamic Island does on iPhone. Its widgets grow with the outline, sharpening as they come out, and shrink and fade back into the notch when it closes.
- **New Bounce slider.** You choose how far the island springs past its size as it opens, in General ▸ Opening and Animation. 0% means no bounce, 80% is the standard, and 100% is only a little more, so the opening never looks overdone.
- **Preview on the shelf.** Click a file on the shelf and it opens right on the island, under the shelf's buttons. Click another file to swap it, and Close or Esc to hide it; for pictures you can copy or share the subject from its menu.
- **Liquid Glass buttons everywhere.** Every button in Notchev is now macOS's own Liquid Glass button, in Settings, Customize, Size and Top Bar alike. The main button of a window, such as Done, is the highlighted glass one.
- **Cards close on their own.** The volume and brightness cards now close by themselves after their time, a little later if the pointer passed over them. They stay open only while the pointer is on the slider or you drag it.

### Features

- **Banners grow out too.** Volume, brightness and every other pill and banner now come out of the notch and go back into it with the same motion as the panel. Moving from one banner to another still morphs smoothly between them.
- **Settings grows out.** Settings now grows out of the notch together with the island from its very first frame, and shrinks back into it when you close it.
- **Shelf scrolls neatly.** The highlight on the shelf follows the pointer, even while you work in another app. When your files don't fit, a small scroller appears under them, the row fades at the side that has more, and new files scroll into view.
- **Sliders move in steps.** Every slider in the app moves one step at a time, such as 10 ms on a delay or 1% on the volume, with a light click on the trackpad at each step. The value doesn't flicker back and forth when your finger rests near the edge of a step.
- **Menu bar battery.** The battery in the island's top bar now looks exactly like the one in the menu bar, measured from it. Its bolt shows whenever the Mac is plugged in, as in the menu bar.
- **Smoother page turns.** When you turn the island's pages with two fingers, the page now follows your fingers and springs back if you stop short. Then it glides out as the next page slides in.
- **New Settings pictures.** Every photograph in Settings was retaken with today's look, and Spotlight's pictures show what Spotlight shows now. General's opening picture moves exactly as the island does, at your Animation length and Bounce.

### Performance

- **Smooth app gallery.** Spotlight's app gallery now grows smoothly, even the first time you open it after launch. It is prepared quietly in the background, so the first opening doesn't stutter.
- **macOS draws the opening.** The new opening and closing, blur included, are drawn by macOS itself. In recordings at 60 frames per second they drop no more frames than an opening without the blur.
- **Quick right after launch.** In the first moments after launch the island opens on hover at once. Before, it sometimes waited while Notchev was getting Settings ready.
- **Out of your way.** Notchev now gets Settings ready only while you aren't typing, pressing media keys or moving the pointer. So keyboard shortcuts and volume keys are answered right away.

### Fixes

- **Switches in color.** Switches in Settings now show their color right away. Before, they stayed gray until the first click in the window.
- **Bolt when plugged in.** The battery shows its bolt whenever the Mac is plugged in, also when it's held at its charge limit and not charging, as the menu bar does.
- **Sliders line up.** Every slider in Settings now starts and ends at the same place, with its value in a column on the right. Hover delay's slider used to sit further right than the others.
- **No rows of tick marks.** Sliders in Size and in widget settings no longer draw a dense row of tick marks under them.

### Good to know

- **Shelf tools removed.** The shelf's menu no longer has Compress, Convert to JPEG or PNG, or Make Half Size.
- **Esc needs access.** Esc closes the shelf preview only when Notchev has Accessibility access, which it already asks for. Without it, Close still works.
- **macOS volume card.** The banner shown over macOS's own volume card keeps that card's pace, without the bounce, so the two stay together.
- **Bounce on opening.** The Bounce slider changes only the opening. Closing keeps its own small dip under the notch.
- **No Ask Siri in menus.** The Ask Siri item of other macOS menus isn't in the island's menus or in the shelf preview's menu. macOS offers it only to its own apps.
- **Keys in menus.** The arrow keys and Return move through a menu and pick an item only while Spotlight is open.
- **Blur takes a little energy.** With Clear mode open, macOS does about 15% more work to blur the background behind the island.
- **Listen Again: Music only.** Listen Again only suggests songs you played in Apple Music. Spotify tracks and videos don't appear.

## What's new in v0.9.3.1

More detailed notifications when a song changes, no more duplicate Apple Music alerts and stronger dark glass tints.

### The biggest changes

- **New notification style.** You can now choose how the island displays a new song. Switch between the original Title view and the larger Details view in Live Activities ▸ New Track.
- **More track information.** The new Details view shows the full song title, artist and album name, with the title color automatically matching the album artwork.
- **No more duplicate notifications.** Notchev can automatically turn off Apple Music's song change notifications, so you no longer get two notifications about the same song.
- **Apple Music settings preserved.** Notchev only changes Apple Music's setting while New Track is on. Your original notification setting is restored automatically when you turn off New Track or this option.
- **Stronger dark tints.** Dark tint colors now appear stronger in Clear mode, so they darken the glass even over a bright desktop. Black went from 30% to 60% opacity; light colors stay as they were.

### Features

- **Optional browser notifications.** Choose whether new songs and videos playing in Safari, Chrome and other browsers appear on the island (New Track ▸ Browser videos too), independently of music apps like Apple Music and Spotify.

### Good to know

- **Restart Apple Music.** If Apple Music still shows its own notification after the update, quit Music and open it again.
- **Other music apps.** Notchev can only hide Apple Music's notification. Spotify's notifications are turned off in Spotify's own settings.
- **No Ask Siri in menus.** The Ask Siri item you see in other macOS menus isn't available in the island's menus.
- **Keys in menus.** The arrow keys and Return move through a menu and pick an item only while Spotlight is open.
- **Blur takes a little energy.** With Clear mode open, macOS does about 15% more work to blur the background behind the island.
- **Listen Again: Music only.** Listen Again only suggests songs you played in Apple Music. Spotify tracks and videos don't appear.

## What's new in v0.9.3

The island's menus keep up with the pointer, the blur takes a color, and RAM reads true.

### The biggest changes

- **The island's own menus.** Right-click (or ⌃-click) menus on the shelf, files, widgets, the home page and Spotlight's Clipboard are now the island's own: Liquid Glass, and the row under the pointer lights up at once, even while you work in another app.
- **Blur in any color.** Background blur takes a color too, under General ▸ Appearance with Clear picked and beside a widget's background settings. Automatic keeps the light black tint, like Control Center.
- **Settings shows Clear.** On Clear, Settings ▸ Widgets shows the island as it really is, with the blur and the widgets' glass tiles, and General's Clear picture shows your blur and its color as you change them.
- **RAM reads true.** The System widget's RAM reading now matches Activity Monitor's Memory Used; it was about 0.7 GB low.

### Features

- **Memory pressure colors.** The RAM dial shows swap whenever any is used, and its line turns yellow or red as memory runs short, as in Activity Monitor.
- **Whole-screen pictures.** Settings ▸ Spotlight's size pictures show the whole screen, so the window's size reads better.

### Fixes

- **Menus keep up.** A menu's highlight no longer trails the pointer by a second or more.
- **Swap stays shown.** Swap no longer goes missing from the RAM dial when memory runs out.
- **Listen Again in gray.** On Clear, the Listen Again button is gray glass, not the cover's color.

### Good to know

- **No Ask Siri row.** The island's menus don't have macOS's own Ask Siri row.
- **Keys in menus.** Arrow keys and Return pick in a menu only while Spotlight is open.
- **Blur costs a little.** With Clear open, macOS works about 15 % more to blur behind the island.
- **Music only.** Listen Again offers songs played in Music, not Spotify or videos.

## What's new in v0.9.2

Clear now looks like Control Center, the shelf and Clipboard do much more, and there's a Camera widget.

### The biggest changes

- **Like Control Center.** On Clear the island itself is what's behind it, blurred, and each widget sits on its own tile of Control Center's glass. The glass looks the same in Light and Dark Mode; in Light Mode, Spotlight and the shelf read in black, and Spotlight's icons take their light look.
- **Background blur.** A slider from no blur at all to almost solid, under General ▸ Appearance when Clear is picked, and beside a widget's background settings.
- **Glass in any color.** A widget's color and opacity now go into its glass, which keeps its blur and shine. Picking Clear sets Color backgrounds to black at 20 % and the blur to 20 %.
- **Richer Clipboard.** Spotlight's Clipboard (⌘4) keeps pictures, files and formatted text too, shows which app each copy came from, and recognises links, mail addresses, phone numbers, places and colors. ⌘P pins a copy to the top, ⌥Return pastes plain text, ⌘O opens a link, ⌘S puts a copy on the shelf. In Settings ▸ Spotlight you can leave out pictures, forget old copies and ignore apps.
- **Shelf takes more.** Drop links, pictures or text on the notch and the shelf makes a file of them. Click to pick files (⌘ and ⇧ for more) and drag them out together; right-click for Quick Look, Copy, AirDrop, Compress, Convert to PNG or JPEG, Make Half Size, Combine PDFs and Move To Folder. If you turn it on in General, a tray and the count of waiting files sit beside the closed notch. The shelf can empty itself after dragging out, an hour, a day or a week.
- **Camera widget.** Turn the camera on to see yourself in a widget; the green button fills the island with the picture.
- **Out of the notch.** Opening, the island's content grows out of the notch, and draws back into it as the island closes.

### Features

- **Fade for volume.** On Clear, the volume, brightness and AirPods cards keep the Fade look.
- **New volume card.** The island covers macOS's new volume card and leaves with it, over full-screen apps too.
- **Icons follow macOS.** App icons in Spotlight and Usage by App change at once when you change the icon style in System Settings.
- **Tour, in beta.** A step-by-step tour of Settings, in About ▸ Take the Tour. It never starts by itself.
- **Apps as a list.** The … in Spotlight's field (where the microphone was) shows the App Gallery as a grid or as a list, as the system's Spotlight does: in a narrower window, categories on top, the apps you used last in a row, then every app with its name. Also in Settings ▸ Spotlight ▸ App Gallery.
- **Spotlight's cursor.** The insertion point in the field is white like the system's, not blue.
- **Recent colors.** The color mixer keeps your recent colors in one row under the hex code.

### Performance

- **macOS draws the opening.** The content growing in and out is drawn by macOS, so no frame is lost.
- **Camera only when shown.** The camera runs only while its picture is on screen, and stops right after.
- **Blur only when open.** The background blur works only while the island is open; closed, it costs nothing.
- **Icons drawn once.** App icons are drawn again only when you change the icon style.

### Fixes

- **Category bar.** All Widgets' categories could open shifted, with All cut off, until clicked.
- **Fewer dots.** Buttons that just open something lost their "…"; it stays where more is asked.
- **AirPods volume card.** In full screen and Split View it now closes a little later, together with macOS's.
- **No bare macOS card.** macOS's volume card no longer shows around or after the island's own, and the noise-control cover no longer leaves early.
- **Reset Size and Top Bar.** Reset Size puts a page back at the size every page shares, and Top Bar's cards no longer slide below the window.
- **No tour pop-up.** The tour no longer starts by itself after an update.

### Good to know

- **Blur costs a little.** With Clear open, macOS works about 15 % more to blur behind the island (measured on the window server).
- **Light Mode is new.** Clear's white, frosted Light Mode look is gone; it's the same as in Dark Mode.
- **Tour is a beta.** It may still have rough edges. Your settings come back when it ends.
- **Thinner glass edges.** Widgets keep their own corners, so their glass edge is thinner than Control Center's.

## What's new in v0.9.1

Usage and Energy for each app, a new song's title in the notch, Listen Again, and the island on a monitor.
(0.9 was not released on its own: everything from it is here.)

### The biggest changes

- **Energy per app.** Usage by App's title is now a button: click it and the widget shows Energy — how much energy each app used today, on battery or plugged in, in watt-hours. Click again for Usage. It stays as you leave it.
- **Usage adds up.** The apps' percents now add up to what Daily Usage says the day used. An app could show more of the battery than the whole day used (20 % for one app on a 10 % day); a day spent plugged in now says Nothing counted.

- **A new song's title.** When the next song or video starts, the pill drops a little lower and wider with its title in one line, in the colour of its cover. A title too long for it stands still for half a second, then glides through once.
- **Listen Again.** With nothing playing, Now Playing shows the last song from Music — its cover, title and artist — instead of Nothing Playing. Listen Again opens Music right at that song, without playing it.
- **The island on a monitor.** Pick the island's screen — Automatic, the MacBook or a monitor — and when you plug a monitor in, the notch asks where the island should live.
- **Screens without a notch.** On a monitor or a MacBook Air M1, a faint line shows where the island comes out, and it grows out of a notch's shape and fades back into nothing.

### Features

- **Its size and time.** Live Activities ▸ New Track sets how large the title is and how long it stays, with a moving picture of it.
- **Listen Again in General.** It can be turned off there; Nothing Playing then comes back.
- **The line, your way.** Its length, thickness and how much of it shows are set in Live Activities ▸ Screens Without a Notch.
- **Switch, picture, options.** Settings' sections start with the switch and its picture; the options fold away while it's off.
- **Volume in Settings.** With Settings open, a volume or brightness change now shows beside the notch: its symbol on the left, a small slider and the percentage on the right.

### Performance

- **Opening and closing:** 693 mJ for six, down from 733 mJ in 0.8.9.1 (median of three runs).
- **At rest:** Energy Impact 0.28–0.35 with nothing to show, as before.
- **Passing the notch:** 13–16 mJ for six passes, about as before.
- **Titles glide for free.** macOS draws the title's glide, so the app does no work while it moves.
- **Covers when shown.** Listen Again's cover is only read when Now Playing shows it.

### Fixes

- **Usage adds up.** An app could show more of the battery than the whole day used. Now the apps add up to it.
- **Days on the charger.** A day spent plugged in could list apps with percents. Now it says Nothing counted.
- **A black notch on a monitor.** On a screen without a notch, a black shape could stay at the top while the island was closed.
- **Two scroll bars.** With a mouse connected, Settings' pages could show two scroll bars.

### Good to know

- **Energy from today.** Energy per app is counted from this version on; earlier days show Nothing counted.
- **macOS reads low.** The window server and other system parts can't be measured, so macOS reads low in Energy.
- **Earlier days scaled.** Days counted wrong before keep each app's share, scaled to what the day used.
- **Music only.** Listen Again offers songs played in Music, not Spotify or videos.
- **Not in your library?** A song you only streamed opens as a search in Music.
- **Not over full screen.** A new title doesn't appear while a video plays in full screen.
- **A longer page.** Live Activities has more on it, so its first opening each visit takes a little longer.
- **Quiet after waking.** No monitor notice for 15 seconds after the Mac wakes.
- **Moves after Settings.** A screen picked in Settings is moved to once Settings closes.
- From 0.8.9.1: Full Disk Access for your folders, Empty Trash is for good, Fan Control only tried on an M5 MacBook Pro.

## What's new in v0.8.9.1

System Data's hidden places are shown now too, and What's New no longer comes back empty.

### The biggest changes

- **Hidden System Data.** Storage now lists what System Data holds outside your home folder: macOS downloads, Simulator runtimes, temporary files, swap and system logs, each with what to do about it.
- **Backup snapshots.** Time Machine's copies kept on the Mac, often hundreds of GB when the backup disk is away, are counted, and Disk Utility opens to remove them.
- **Docker and VM disks.** With Full Disk Access, apps' containers over 1 GB are listed too, by the app's name.
- **An empty What's New, fixed.** Going back to Settings with two fingers and forward again could show an empty page.

### Features

- **Purgeable space.** "What is System Data?" says how much macOS frees by itself when space runs low.
- **iPhone updates.** iOS updates Finder downloaded are safe to delete, and marked so.
- From 0.8.9: the Storage page in About, Safe to delete / You'd notice / Leave alone on every place, clearing to the Trash on the card, your own files counted, Loading in the notch, Full Disk Access among the permissions, and What's New in pictures.

### Performance

- **Disk measured:** 15–17 seconds for about 200 GB on a MacBook Pro M5, the new places included.
- **Energy to measure:** 9–13 J for all of it, the same as 0.8.9 measured side by side.

### Fixes

- **Empty What's New.** With Settings kept ready (on battery, or while in use), stepping back to Settings and forward again, or opening What's New from About a second time, could show an empty page.

### Good to know

- **Your folders need access.** Without Full Disk Access, your folders and apps' containers aren't measured.
- **Snapshot sizes unknown.** Only Disk Utility shows how much Time Machine's snapshots take.
- **Some stays unexplained.** What only macOS can read stays under Everything else.
- **Empty Trash is for good.** Everything else goes to the Trash first.
- **Sizes differ a little.** System Settings counts some places in other rows.
- **Pages take a moment.** A page loads again if you left it over a minute ago.
- **Some memory stays.** About 30 MB stays after you first open Widgets, until you quit.
- **Fan Control.** Only tried on an M5 MacBook Pro. With the fans stopped, the chip gets hot under load.

## What's new in v0.8.9

See what fills your disk, what's safe to delete, and clear it to the Trash. And What's New now opens in pictures.

### The biggest changes

- **Storage.** A new page in About, beside ⓘ, shows what takes your Mac's storage, System Data most of all.
- **Safe to delete, marked.** Every place says plainly: safe to delete, you'd notice, or leave alone. And what happens if it goes.
- **Clear to the Trash.** Move a place to the Trash right on its card. Only Empty Trash deletes for good.
- **What's New in pictures.** This page opens on the release's highlights; More Details leads to every change.

### Features

- **What fills your disk.** An overview of every place, largest first, as many as fit, then everything else.
- **What is System Data?** What System Settings counts there, how much of it was found, and how much is filler.
- **Your files counted.** Apps, documents, photos and music are measured too, so you see what's yours.
- **Apps' own data.** Large folders apps keep for themselves, listed by the app's name.
- **Loading in the notch.** While the disk is measured, "Loading" sits beside the notch and a green line round it shows how far it is.
- **Full Disk Access.** Now beside the other permissions. Storage needs it to measure your own folders.

### Performance

- **Disk measured:** about 18 seconds for about 200 GB, on a MacBook Pro M5.
- **Energy to measure:** about 9 J for all of it, mostly on the Mac's energy-saving cores.
- **Shown again at once:** opened again within 10 minutes, nothing is measured.
- **Stops when you leave:** close the page and the measuring stops. Nothing runs while it's closed.
- **Calm Loading dots:** the dots come and go in steps, so the screen isn't redrawn all the time.

### Good to know

- **Your folders need access.** Without Full Disk Access, Documents, Downloads, Photos and Music show a question mark.
- **macOS's data unlisted.** Its own folders aren't opened, so part of System Data stays under Everything else.
- **Empty Trash is for good.** Everything else goes to the Trash first. Emptying it can't be undone.
- **Sizes differ a little.** System Settings counts some places in other rows, so its numbers won't match exactly.
- **Pages take a moment.** A page loads again if you left it over a minute ago.
- **Some memory stays.** About 30 MB stays after you first open Widgets, until you quit. It doesn't keep growing.
- **Spotlight off opens slower.** With nothing kept ready, it reads your apps and icons as it opens.
- **Fan Control.** Only tried on an M5 MacBook Pro. With the fans stopped, the chip gets hot under load.

## What's new in v0.8.8

Save all your settings in one click, a new page on how Notchev works, and a What's New you can actually read.

### The biggest changes

- **Save App Settings.** Keep every setting in one click and open it again from General.
- **How It Works.** A new page in About: what Notchev uses, why so little, and what it can do.
- **A new What's New.** Cards by topic, on your island's own surface, opening smoothly from Settings.
- **Spotlight matches your Mac.** Its icons follow your icon style, and the App Gallery has Recent and Apps sections.

### Features

- **Save App Settings.** Save and Open buttons on General keep all your settings, widgets and look included. Opening saved settings restarts Notchev, and what was set before stays in the list.
- **How It Works.** The ⓘ beside About's title opens a page on memory, energy and features, in plain words.
- **A new What's New.** Features, Performance, Fixes and Good to Know, each as a neat grid of cards. Opened from Settings, two fingers lead back and forward.
- **Gallery sections.** Your recent apps on top, in the middle, then every app by name.
- **Icons that match.** Spotlight's own icons follow your Clear, Dark or Tinted icon style.
- **Spotlight your size.** Width and icon size are sliders now, with a live picture of the result.
- **Move window up.** Rest on an anchored window's top edge, beside the notch, then drag its tab up or down.
- **Anchor controls.** The anchored window's name and Release are always beside the notch.
- **Now Playing width.** The picture in Settings follows the slider as you drag it.
- **Cleaner text.** Grey text no longer has an outline around it.
- **A simpler Settings.** Fewer switches to go through. Your choices stay as you set them.
- **Automatic updates.** Notchev now looks for a new version twice a day.

### Performance

Since 0.8.6:

- **Memory at rest:** about 48 MB, down from about 190 MB.
- **Window Anchor:** 60 frames a second, up from 15–30.
- **Energy at rest:** 17 % less while you're away.
- **Still windows save energy:** an anchored window that isn't moving takes about 2 mW, down from about 33.
- **Lighter Siri AI answers:** reading an answer takes about 25 times less work.
- **Calmer on low memory:** after a memory warning, Settings waits longer before it prepares itself again.

### Fixes

- **Buttons in saved lists.** Open and Delete did nothing in Open Notch Styles.
- **Siri AI opened Settings.** Opening Siri AI or starting a chat could bring up Notchev's Settings.
- **Freezes while asking Siri AI.** Waiting for Siri AI could hold up the island.
- **Freezes from the clipboard.** Checking what you copied could hold up the island.
- **Settings rebuilt over and over.** On low memory it could prepare itself and be dropped again and again.
- **False alarms in reports.** Using the island normally no longer shows up as unusual behaviour.

### Good to know

- **Opening settings restarts.** Opening saved App Settings restarts Notchev for a moment.
- **Pages take a moment.** A page loads again if you left it over a minute ago.
- **Some memory stays.** About 30 MB stays after you first open Widgets, until you quit. It doesn't keep growing.
- **Spotlight off opens slower.** With nothing kept ready, it reads your apps and icons as it opens.
- **Pictures show one Mac.** The island in Settings' photos may be wider or narrower than yours.
- **Fan Control.** Only tried on an M5 MacBook Pro. With the fans stopped, the chip gets hot under load.

## What's new in v0.8.7

A fraction of the memory, Settings that loads one page at a time, and Siri AI no longer opening Notchev.

### The biggest changes

- **About a quarter of the memory.** At rest Notchev now takes about 47 MB, down from about 190 MB in 0.8.6.
- **Settings loads page by page.** Only General is in memory. Any other page loads when you go to it and is emptied one minute after you leave it.
- **Siri AI no longer opens Notchev.** Opening Siri AI or starting a chat in it could bring up Notchev's Settings. That is fixed.
- **Replace macOS Spotlight decides what stays in memory.** On: the app gallery, icons and lists are always ready. Off: all of it is freed at once.
- **Window Anchor at 60 frames a second, over full-screen apps too.** The live copy now follows the window smoothly on every space.

### Memory and Settings

- **Only General is loaded ahead.** Widgets, Live Activities, Spotlight and About are no longer built before you need them.
- **One minute, then gone.** A page stays for a minute after you switch away or close Settings, so coming back within that minute is instant. After that it is removed, even while Settings stays open on another page.
- **Measured:** on Widgets 107–147 MB, a minute after leaving it about 75–85 MB, and the same again over repeated visits (no growth, no leaks found). Pictures and desktop images used only by those pages are freed with the last of them.
- **Settings opens on General.** Opened from the gear or the menu it starts on General, not on the page you last visited. Links to a specific page still go there.
- **Cleaner page headers.** A page's title lines up with the top of the sidebar, its icon now appears only in the sidebar, and the page scrolls on under the title up to the top of the screen.

### Spotlight

- **Replace macOS Spotlight on:** the app list, every icon and the search lists stay in memory until you quit, so Spotlight opens full every time. Lists older than half an hour are refreshed in the background as you open it.
- **Replace macOS Spotlight off:** the app list, gallery, icons, lists and the pictures from Siri's answers are all freed as soon as you switch it off, and nothing is read ahead at launch.
- **Switched on again:** everything is read ahead again, without restarting.

### Siri AI

- **Fixed: Siri AI opening Notchev.** Notchev now ignores "open again" requests that arrive while Siri AI is in front. Opening Notchev from Finder, the Dock or Spotlight works as before.
- **Answers read with far less work.** Reading Siri AI's answer takes 35 system calls per look instead of 919, inside its conversation view only.
- **No more freezes while asking.** Talking to Siri AI and checking the clipboard no longer wait on the main thread, which caused reported hangs.

### Window Anchor

- **60 frames a second.** The live copy runs at your screen's rate instead of 15–30 frames a second.
- **Over full-screen apps.** The copy stays on every space, and clicking it there does not bring its app forward.
- **Less energy when nothing moves.** A still window costs 2 mW instead of about 33 mW. On another space it drops from 80.7 to 36.7 mW, and the first change still shows within about 16 ms.

### Energy and reliability

- **Lower energy at rest.** Once nobody is at the Mac, the clipboard is checked every 30 seconds on the efficiency cores: 17 % less energy at rest than 0.8.6. The Clipboard widget and Siri's list check again as they appear, so a fresh copy is never missed.
- **Gentler on a Mac short of memory.** Settings waits longer before building ahead after each memory warning, instead of building and giving up repeatedly.
- **More accurate diagnostics.** Energy, CPU and wakeups are judged only at rest, so normal use and planned work are no longer reported as unusual behaviour. A false "Settings cannot be seen" report is gone, and what you say to Siri AI no longer counts as an app search.

### Good to know

- **Pages load when you go to them.** The first visit to Widgets, or a visit more than a minute after leaving it, builds the page again, so it takes a moment longer than when it was always kept.
- **Some memory stays after the first visit to Widgets.** About 30 MB of the system's own caches (fonts, symbols, interface types) stays until Notchev quits. It does not grow with further visits.

## What's new in v0.8.6

Siri AI in the island, the System widget's graph, and text you can read on clear glass:

- **Use Siri AI in the island.** Spotlight's Use Siri AI asks the system's Siri AI out of sight and
  shows its answer in the island, laid out as Siri lays it out: paragraphs and links, sources, file
  and app cards, photos, its buttons (pressed in Siri AI).
- **Two fingers back and forward.** Swipe sideways with two fingers: in Siri between suggestions, in
  Settings between the pages and Customize you have been to.
- **System grows into a graph and dials.** Given room, the System widget draws its loads as a graph
  over 10 seconds to 10 minutes (Fan Control's), and as dials if you like; the GPU's load is among them.
- **Grey text you can read on clear glass.** On Liquid Glass, grey texts and texts in a light colour of
  their own (a title in its cover's colour) get a thin sharp edge: black in Light Mode, white in Dark Mode.
- **A touch more frost.** Liquid Glass at its clearest: 40 % white in Light Mode, 35 % black in Dark Mode.
- **Lighter openings.** The closed panel is kept ten minutes and stays at rest; opening it from an
  empty notch only shows it. Memory macOS counted twice is counted once.
- **Fixed:** a page given another symbol kept the old one in the top bar; Settings' previews were
  blurred where macOS's wallpaper video is not downloaded (the default wallpaper now ships with the app).

## What's new in v0.8.5.4

No more freezes on a busy Mac, and lighter page switches:

- **No more freezes on a busy Mac.** With every core or the memory taken — builds, simulators, many
  apps — the island could stand still for seconds: right after an update, while opening or closing
  Settings, while switching pages. It now keeps its own priority whenever the Mac is busy, and should
  it be held up all the same, it has it back within a tenth of a second. With all ten cores of a
  MacBook taken, the longest stop went from 28 seconds to a third of a second
  (ENERGY-LOG).
- **It answers at once after a launch.** Settings is made ready in the background a few seconds
  after Notchev starts. A hover, a volume or brightness key or ⌘Space in that moment waited for
  it, up to two and a half seconds; now they come first.
- **Page switches are lighter.** The slide from one page of the panel to the next runs on the window
  server: the app does a third of the work for it, and a switch takes about 60 % less energy.
- **On battery, the island's content fades without the app.** A pill giving way to the panel or to a
  banner is faded by the window server too, so it stays smooth while the app is busy.
- **Kinder to a Mac short of memory.** Settings is no longer made ready ahead while macOS asks for
  memory; it is built when you open it.

### Updating

Settings ▸ About ▸ **Update Now** installs 0.8.5.4 in place and keeps your permissions. Or download
**Notchev.dmg** below and drag it to Applications.

macOS 27 · MacBook with a notch (Apple silicon).

---

## What's new in v0.8.5.3

Fan Control made anew, a size for each page, and Usage by App:

- **Fan Control: one graph.** The heat as a line and, under it, the fans as a row of strokes — far
  apart while they turn slowly, close together while they turn fast — so you see the fans answer the
  heat. A dotted line marks the lowest temperature in view.
- **Colours by reading.** The dials, the heat line and every stroke are green while low, yellow
  halfway and red near the top.
- **How far back the graph goes:** ten seconds to ten minutes. Click the time under the graph (a
  glass button) and set it on the timer's ruler, minutes or seconds, **Done** at the left — or in
  Customize ▸ Settings ▸ **History**.
- **Words on the dials:** Auto, Manual, Resting, At max or Off over the speed; Cool, Warm or Hot over
  the degrees. Held by hand, click **Manual** to give the fans back to macOS.
- **Smoother and lighter.** The graph glides at each reading instead of jumping, and the dials'
  glides run on the window server: the app itself spends about a quarter of the energy on Fan Control
  it did (ENERGY-LOG).
- **A size for each page.** Settings ▸ Widgets ▸ **Size** sets the page it shows, not all of them;
  **Apply to All Pages** gives that size to every page.
- **Usage by App**, a new battery widget: which apps used the most battery today, or on the day picked
  in Daily Usage; its rows add up to the day's own figure (measured while on battery).
- **Battery Chart** writes its percentages and the hours (00, 06, 12, 18, 24) at every size.
- **Fixed:** Battery Chart's 0 and 100 % sat half a line inside the chart; `notchisland://open?page=`
  opened nothing for a page you added.

### Updating

Settings ▸ About ▸ **Update Now** installs 0.8.5.3 in place and keeps your permissions. Or download
**Notchev.dmg** below and drag it to Applications.

macOS 27 · MacBook with a notch (Apple silicon).

---

## What's new in v0.8.5.2

Liquid Glass made anew, in Light Mode and Dark Mode alike:

- **Liquid Glass follows its slider.** System Settings ▸ Appearance ▸ **Liquid Glass** sets the island
  too: clear glass at the Clear end, frosting evenly as you move it, the system's frosted glass at the
  Tinted end.
- **White glass in Light Mode.** The island is light glass with black text and symbols, with a thin
  dark edge so it stands out on a light desktop — the volume and AirPods card too. Sliders, the
  battery and the grey bars of the charts are drawn darker so they show.
- **A widget background for each Mode.** With Liquid Glass every widget gets a Colour background as
  the Mode begins: light grey at 50 % in Light Mode, black at 40 % in Dark Mode. Settings ▸ Widgets
  says so, with **Revert Changes** to go back to your own; with another style they get theirs back.
- **A black notch.** With Liquid Glass the island at the notch's height (music, timers) is solid
  black, as with Fade and Black; closing into it, it turns black as it closes.
- **The volume card** for the AirPods opens a little quicker and stays a moment longer.
- **Fixed:** the black strip over the menu bar could stay on the desktop after leaving a full-screen
  app; on a busy Mac the island could stutter for a while right after launch (Settings now gets ready
  only once the Mac is calmer); after Undo or a notch style some widgets no longer got the automatic
  background.

### Updating

Settings ▸ About ▸ **Update Now** installs 0.8.5.2 in place and keeps your permissions. Or download
**Notchev.dmg** below and drag it to Applications.

macOS 27 · MacBook with a notch (Apple silicon).

---

## What's new in v0.8.5.1.1

Lighter and leaner on top of 0.8.5.1 (below):

- **No more spikes on the charger.** Settings now stays ready while you use the Mac on the charger
  too, so opening it no longer makes a burst of work (Activity Monitor read up to ~3900 for a
  second). It frees its memory when the Mac is locked or asleep, or when macOS needs memory.
- **Memory after Settings.** Closed Settings kept about 250 MB on the charger; it is freed now
  (about 80 MB).
- **Settings ▸ Widgets opens lighter**: about a third less energy.
- **Empty widget previews** right after the app started are fixed.

### Updating

Settings ▸ About ▸ **Update Now** installs 0.8.5.1.1 in place and keeps your permissions. Or
download **Notchev.dmg** below and drag it to Applications.

macOS 27 · MacBook with a notch (Apple silicon).

---

## What's new in v0.8.5.1

Two fixes on top of 0.8.5 (below):

- **Widgets no longer fly in after Size.** Back from Size to Widgets, the gallery came in from the
  top of the page; it is simply there now.
- **Spotlight's old list is gone.** Folding back, the old list of suggestions showed for a moment.
  Only the quick picks show; ↑/↓ and Return go through them.

### Updating

Settings ▸ About ▸ **Update Now** installs 0.8.5.1 in place and keeps your permissions. Or download
**Notchev.dmg** below and drag it to Applications.

macOS 27 · MacBook with a notch (Apple silicon).

---

## What's new in v0.8.5

- **Spotlight's quick picks.** The pointer over Spotlight shows Applications, Files, Actions and
  Clipboard as large icons in a row; the other suggestions are still a shortcut (⌘5–⌘8) or ↓ away.
- **Clearer in Light Mode.** With Liquid Glass and the Mac in Light Mode the island is a little
  darker, and widgets on no background or a plate get a black Colour background at 40 % — in their
  own settings, so you can change it. Back in Dark Mode they get theirs back.
- **Settings ▸ Widgets moves smoothly.** Page, category and mode switches no longer hitch the bar's
  glass; pages crossfade (quick clicks too); Size mode and the inspector move without redrawing the
  page every frame.
- **A new page is named first.** The + opens the page editor — name, symbol, Create Page — and
  brings back Home, Battery or Shelf if they were taken out of the picker.
- **Notchev's own Spotlight mark**, and Settings' preview wallpaper follows Light/Dark Mode.
- Fixed: switching to a page of your own could freeze Settings; the Spotlight mark shown twice.

### Updating

Settings ▸ About ▸ **Update Now** installs 0.8.5 in place and keeps your permissions (signed
exactly as 0.8.4.6). Or download **Notchev.dmg** below and drag it to Applications.

macOS 27 · MacBook with a notch (Apple silicon).

---

## What's new in v0.8.4.6

Two fixes on top of 0.8.4.5 (below):

- **Volume at 0 % is silent.** Taken down to nothing, with the slider or the keys, the output still
  played very quietly until the mute key was pressed. It is muted there now, and unmuted when the
  volume is raised again.
- **Sliders in the theme's colour.** The Minimal volume and brightness lines, and any slider of the
  island while the pointer was on it, were the system's blue whatever Theme was set in Settings.
  They take the theme's colour.

### Updating

Settings ▸ About ▸ **Update Now** installs 0.8.4.6 in place and keeps your permissions (signed
exactly as 0.8.4.5). Or download **Notchev.dmg** below and drag it to Applications.

macOS 27 · MacBook with a notch (Apple silicon).

---

## What's new in v0.8.4.5

- **A fan speed set by hand stays.** Turn Fan Control's dial and the fans are held there until you
  click the fan in it for automatic: fans macOS takes back meanwhile are taken again, and the dial
  says Manual all along. Only a chip at its limit (105 °C) gives them back by itself, until it has
  cooled (0.8.4.4 gave them back at 95 °C, which a heavy load can reach).
- **Fans down to 0 rpm.** The dial starts at nothing instead of the slowest macOS turns the fans:
  all the way down holds them still. A Mac that will not stop a fan holds it at its slowest.
- **Auto or Manual, between the fan and the speed.** The mode has a line of its own in the dial,
  under the fan and over the rpm. The dial's name, Fan, stays in its opening.
- **Graphs of the last 30 seconds.** Fan Control's temperature and speed graphs show the last half
  minute, a reading a second, so what just happened is seen as it moved, on a small graph too. The
  speed graph starts at 0 rpm.
- **The dial turns smoothly.** A turn of the dial asked macOS about the fan helper at every step
  (15 ms each time, measured); it stuttered. Asked once now, and a turn redraws the dial alone.
- **Lighter.** The Timer's ruler is drawn as layers: a swipe along it costs about a fifth of what
  it did. On the charger Settings is built when opened, so the app rests at about 27 MB instead
  of 220.
- **Fixed:** in full screen the strip that keeps the menu bar from coming down at the notch could
  be left on another Space; after a click on the fan the dial said Manual for another second.

The fan helper changed with this version: where it was installed with a password, macOS asks for
it once more the first time the dial is turned.

### Updating

Settings ▸ About ▸ **Update Now** installs 0.8.4.5 in place and keeps your permissions (signed
exactly as 0.8.4.4). Or download **Notchev.dmg** below and drag it to Applications.

macOS 27 · MacBook with a notch (Apple silicon).

---

## What's new in v0.8.4.4

- **Liquid Glass is clear.** The Liquid Glass surface is plain, colourless glass now: nothing
  smoked, no tint, and the white veil even the clearest glass lays over the desktop is taken back
  out. It follows System Settings ▸ Appearance ▸ **Liquid Glass**: fully see-through at the clear
  end of that slider, evenly darker towards its tinted end. Fade and Black are as they were.
- **Settings shows the island as it is.** General's Appearance and Size pictures, the picture of
  the island opening, and every picture in Live Activities are photographs of the island itself,
  in the style and at the size in use, over the preview wallpaper. The three Appearance pictures
  and the five sizes fill their cards.
- **Wider Settings pages.** General, Live Activities, Spotlight and About use the whole room
  beside the sidebar, as Widgets does.
- **The scroller keeps out of the way.** The bar beside a Settings page shows only while the
  pointer is on it, where it can be dragged; scrolling no longer brings it up.
- **Preview Wallpaper** offers macOS Dark, macOS Light and the test pattern. Your Desktop is gone
  for now; a stored choice of it becomes macOS Dark.
- **About** starts with Updates: the card with the app's name and description is gone (the version
  heads the sidebar).
- **Lighter.** Settings is built ahead in low-priority turns after a launch, Size mode in Widgets
  unfolds in one layout pass (2.1 to 3.1 J a switch became 0.6 to 0.7 J), and a swipe along the
  Timer's ruler costs about half of what it did.

### Updating

Settings ▸ About ▸ **Update Now** installs 0.8.4.4 in place and keeps your permissions (signed
exactly as 0.8.4.3). Or download **Notchev.dmg** below and drag it to Applications.

macOS 27 · MacBook with a notch (Apple silicon).

---

## What's new in v0.8.4.3

- **The Top Bar page, made anew.** Settings ▸ Widgets ▸ **Top Bar** shows each side's bar as round
  chips in their order — the picker's pages in a capsule of their own, dragged along to reorder
  them — and everything the bar can hold once, in one list, three to a row. Anything is dragged
  anywhere: into a bar, across to the other, to another place, or out onto the list; the chips make
  room as it comes and it settles where it is let go. One red **Reset Bars** for both.
- **A colour for each button.** Click a button or a page's symbol, ⌘-click to pick more, and
  **Button Colour** opens the colour mixer for the picks; with none picked it colours every button
  and page. The pages' colours show in the island's picker and in the one under the stage.
- **⌘Z and ⌘⇧Z in every mode.** Widgets, Top Bar and Size each step back and forward through what
  was changed there.
- **AirDrop** is a button of the top bar, and the **shelf** is among the pages under the stage, in
  the top bar's own order. A page taken out of the picker comes back from the **+** beside them.
- **Felt on the trackpad.** A chip dragged in Top Bar mode ticks as a place opens for it and as it
  settles there.
- **Settings in two boxes.** The page beside the sidebar keeps the same gap to the sidebar, to the
  island's side and to its foot, and is cut round its lower corners as the sidebar is. Widgets'
  scroller stands in the gap at the island's side, not over the cards.
- **The stage's bar.** The ⋯ button is gone — the wallpaper and Reset to Default Widgets are on a
  right click of the stage's desktop — and Top Bar mode's hint sits on glass and closes with its
  cross.
- **Smoother Widgets page.** Another page on the stage fades in at once, and the gallery is kept in
  a view of its own, so it no longer slows the page while it is out of sight.
- **Fixed.** Widgets' cards and its scroller no longer reach past the island's rounded lower right
  corner.

### Updating

Settings ▸ About ▸ **Update Now** installs 0.8.4.3 in place and keeps your permissions (signed
exactly as 0.8.4.2). Or download **Notchev.dmg** below and drag it to Applications.

macOS 27 · MacBook with a notch (Apple silicon).

---

## What's new in v0.8.4.2

- **What's New, in the notch.** After an update the notch opens on what the new version brought:
  one list to scroll through — What's New, Fixed, Known Issues — and a glass bar over it that shows
  all of it or one part alone. Settings ▸ About ▸ **What's New** shows it again.
- **Fan Control in About ▸ Permissions.** A row of its own: whether the fan helper is switched on
  and answers, a button to Login Items, and **Reset** when it does not work.
- **The fan's dial is made as the chip's.** The speed with "rpm" and the dial's name are the dial's
  own texts, placed and styled in the panel under Customize's editor; the name says **Manual**
  while the fans are held. A text in a ring is at most 25 pt and never wider than its ring.
- **Graphs with a range of their own.** Fan Control's graphs take a lowest and a highest value
  (the temperature's is 25 to 100° by itself) and write a value every so many degrees or rpm:
  25 · 30 · 35 or 25 · 40 · 55, on a slider.
- **Customize keeps up with the pointer.** A text dragged in the panel under the editor moves about
  four times as often as before (29 steps a second where there were 7, measured on Fan Control
  across the panel); the widget in the editor over it catches up when the drag ends.
- **Smoother Settings.** Pages fade and rise into place; Widgets, Top Bar and Size, and the
  gallery's categories, switch without building everything again.
- **Pages.** One of the island's own pages (Battery, Shelf, Home) is taken out of the picker with
  the bin beside the pages under the stage; a page's new symbol shows there at once; the page
  editor has round symbols, a capsule for the name and a red glass Delete.
- **Fixed.** A part with no room at a widget's size shows its tile off ("No room at this size")
  instead of on; the graphs' text-size slider no longer jumps at the first touch (at most 15 pt).

### Updating

Settings ▸ About ▸ **Update Now** installs 0.8.4.2 in place and keeps your permissions (signed
exactly as 0.8.4.1). Or download **Notchev.dmg** below and drag it to Applications.

macOS 27 · MacBook with a notch (Apple silicon).

---

## What's new in v0.8.4.1

- **Fan Control works on a downloaded copy.** In 0.8.4 the dial said **Unavailable** on every
  MacBook Pro: the helper was never registered (a helper macOS has not seen yet was taken for one
  that is missing). Now it is, and Login Items is switched on once as described; only where macOS
  refuses to register it does the first turn of the dial ask for an administrator's password
  (macOS's own prompt) and install the helper that way. `open notchisland://fans/remove-helper` removes the helper again.
- **Fans that stay as set.** Every speed is read back from the fans after it is set, a fan macOS
  took back (it does over sleep) is held again within three seconds, and one that will not hold is
  given back to automatic. A fan is never set under its own slowest speed. M5 and M1–M4 are each
  set the way they want it.
- **Fan Control, wider.** The chip's temperature as a dial of its own beside the fan's, and graphs
  of the temperature and the fans' speed over the last ten minutes where the widget is wide.
- **Rings and dials are set like lines in Customize.** The fan's and the chip's dials, a level's
  ring (Volume, Brightness), System's rings and the battery's ring take everything a line does:
  the colour of the ring and of the part filled, round, rounded or sharp ends, a knob, their
  thickness and size. The texts inside a dial or a System ring are moved and sized in the panel
  under the editor, each with its own type and colour.
- **Fan Control's graphs are set like the battery chart.** Their line's corners, the colours of
  low, middle and high readings, how often a value is written beside them (none, top and bottom,
  every half, quarter, fifth or tenth), and their texts' type, size and colour.

### Updating

Settings ▸ About ▸ **Update Now** installs 0.8.4.1 in place and keeps your permissions (signed
exactly as 0.8.4). Or download **Notchev.dmg** below and drag it to Applications.

macOS 27 · MacBook with a notch (Apple silicon).

---

## What's new in v0.8.4

Two new widgets in Settings ▸ Widgets ▸ **System**.

- **Fan Control** (MacBook Pro only — a MacBook Air has no fan, so it is not offered there). A dial
  round a fan: its arc runs from the fans' slowest speed to their fastest, filled as far as they
  turn now, blue to red, with the speed in rpm and **Auto** or **Manual** under it. Drag anywhere on
  the dial to hold the fans at that speed (two fans are set alike); click the fan in the middle to
  give them back to macOS's own automatic control. Wide, it shows the speed, the mode and the chip's
  temperature beside the dial.
  Only an administrator process may set the fans, so the first time you set a speed macOS opens
  System Settings ▸ General ▸ **Login Items**: switch Notchev's helper on there once. The fans
  go back to automatic by themselves when Notchev quits, and whenever the chip reaches 95 °C
  while they are held.
- **Chip Temperature.** How warm the chip runs: its cores on average, and the hottest of them
  ("M5 · Hottest 51 °C"). Read every two seconds, only while the panel shows it.

### Updating

Settings ▸ About ▸ **Update Now** installs 0.8.4 in place and keeps your permissions (signed
exactly as 0.8.3.2). Or download **Notchev.dmg** below and drag it to Applications.

macOS 27 · MacBook with a notch (Apple silicon).

---

## What's new in v0.8.3.2

- **How often Notchev looks for a new version is yours to set.** Settings ▸ About ▸ Updates ▸
  **Automatic checks**: from once to 48 times a day (five, as before, unless you change it). The ⓘ
  beside it says how far apart that is. A change counts from the last look, so "more often" takes
  effect at once. Each look is one small request to GitHub: about as much energy as Notchev
  takes at rest in 20 seconds.

### Updating

Settings ▸ About ▸ **Update Now** installs 0.8.3.2 in place and keeps your permissions (signed
exactly as 0.8.3.01). Or download **Notchev.dmg** below and drag it to Applications.

macOS 27 · MacBook with a notch (Apple silicon).

---

## What's new in v0.8.3.01

Two fixes found in the first diagnostics report 0.8.3 sent from another Mac.

- **The keys come back after a permission Reset.** After Settings ▸ About ▸ **Reset…** of
  Accessibility or Input Monitoring, macOS refuses the volume/brightness keys and ⌘Space until
  Notchev is allowed again, and does not always tell the app when that happens. They were tried
  three times in twelve seconds and then stayed off until the screen was locked or the app
  reopened; now they are tried every 15 seconds for ten minutes, and come back on their own.
- **Diagnostics blame the right version.** A report reads the last hours of the log, earlier runs
  included: 0.8.3's first report listed errors 0.8.2 had logged two hours before the update as its
  own problem. A report now counts only the errors of the run it is sent from (earlier runs' are
  listed apart), and a key macOS refuses for a moment is an error only if no later try works.

### Updating

Settings ▸ About ▸ **Update Now** installs 0.8.3.01 in place and keeps your permissions (signed
exactly as 0.8.3). Or download **Notchev.dmg** below and drag it to Applications.

macOS 27 · MacBook with a notch (Apple silicon).

---

## What's new in v0.8.3

Notchev 0.8.3 makes bug reports, feature requests and diagnostics work again, fixes Customize
on a small island, and takes less energy in Customize, in Siri and when the panel opens.

### Fixes

- **Reports work again.** 0.8.2 was built without the developer's addresses: in Settings ▸ About,
  **Report a Bug** and **Request a Feature** stayed greyed out ("This build cannot send reports"),
  **Detailed Diagnostics** could not be turned on and no diagnostics were sent. 0.8.3 has them:
  bug reports and feature requests go to Sentry and to the developer's Discord, diagnostics to
  Sentry and Mixpanel (while Send Diagnostics is on), and Detailed Diagnostics can be switched on.
- **Customize shows the widget as the island does.** With the island at its small size, Customize's
  editor laid the widget out again for the smaller cells: its texts were larger than on the island
  and Now Playing's line lay over the artist. The editor, its panels and the saved versions'
  previews now use the layout the island draws.
- **"update available"** sits a little way in from the pill's end, and Notchev looks for a new
  version five times a day (twice before).

### Energy

Activity Monitor's Energy Impact for the worst second, old and new back to back on a MacBook Air M5.
Nothing looks different, except that Siri now cross-fades on the charger as it always did on battery.

- **The panel opening on hover** (after ten seconds or more, as most openings are): 128–144 → 60–70.
  Its page is built during the hover delay, on the efficiency cores, and the opening only shows it.
- **Opening Customize:** 3700–3850 → about 600 (an opening and closing: 10.4 J → 1.5 J). **Closing
  it:** 1000–1250 → about 110. The zoomed widget is a picture drawn once while it grows in, and the
  panels slide in without being drawn again at every frame.
- **Siri closing its app gallery:** about 320 mJ → 105–142 mJ; opening it about 245 → 190 mJ. The
  fade style's shade is drawn once per size instead of at every opening and closing.

### Still to do

Still above 100 for a moment: opening Customize (building it), Siri's app gallery, and a typed
Siri search (most of it the system's Spotlight). The details and the method are in
docs/ENERGY-LOG.md.

### Updating

Settings ▸ About ▸ **Update Now** installs 0.8.3 in place and keeps your permissions (signed
exactly as 0.8.2). Or download **Notchev.dmg** below and drag it to Applications.

macOS 27 · MacBook with a notch (Apple silicon).

---

## What's new in v0.8.2

Notchev 0.8.2 fixes a Mac that froze after a permission Reset, Spotlight lists that came back
without apps, and replaces the diagnostics reports with Sentry and Mixpanel.

### Fixes

- **No more freeze after Reset.** Resetting Accessibility or Input Monitoring in Settings ▸ About
  could stall every key and click on the Mac until a restart: the volume and ⌘Space key listeners
  stayed in place as their permission went. They now stop before the reset and come back once the
  permission is allowed again, and never switch themselves back on without it.
- **Spotlight always lists your apps.** A search waited for every source at once (Spotlight,
  files, the dictionary, Contacts); one that did not answer kept every row back, and "xcode" showed
  only Search the Web. Each source now gets a few seconds and is left out after that; the apps on
  disk come in at once, apps Spotlight found elsewhere (an Xcode in Downloads, with its Device Hub)
  are remembered, and names typed without spaces match ("appstore" finds App Store).
- **Currency conversions** offer to turn themselves on (Settings ▸ Spotlight ▸ Currencies) instead
  of listing nothing.
- **Updates show in the notch.** When a new version is out, the notch says "update available" with
  a green dot, like a screen recording in red; point at it for **Update** or ✕ (that version is not
  offered again). Notchev looks for one twice a day.
- **Screen recording:** the card under the pointer no longer repeats the red dot, and the line round
  the notch is fainter while it records.
- The volume keys are no longer reported as broken while the Mac is locked; the update's signature
  check no longer runs on the main thread.

### Diagnostics

Crashes, hangs and errors go to the developer through **Sentry**, and the hourly numbers (energy,
memory, which features run) through **Mixpanel**, both in the EU, under an anonymous id. Settings ▸
About ▸ **Send Diagnostics to the Developer** is on unless you turn it off, and nothing of it runs
between reports: no measurable battery use. **Detailed Diagnostics**, off unless you turn it on,
sends the full report every hour and watches crashes, hangs and energy closely, for tracking down a
problem (it uses noticeably more battery). Bug reports and ideas go to Sentry and, as before,
straight to the developer. What is sent is listed under the switches.

### Updating

Settings ▸ About ▸ **Update Now** installs 0.8.2 in place and keeps your permissions. Or download
**Notchev.dmg** below and drag it to Applications.

macOS 27 · MacBook with a notch (Apple silicon).

---

## What's new in v0.8.1

Notchev 0.8.1 is an energy update. Nothing looks or works differently: the same island, the
same Settings and the same Customize, for less energy. Every number below is Activity Monitor's
Energy Impact for the worst second, measured overnight on a MacBook Air M5, old and new back to back.

### At rest

- **0.0 at rest without music.** Settings ▸ About kept reading every permission every two seconds,
  even with Settings closed (six privacy-database requests and the Music, Spotify and Bluetooth
  checks each time). It now reads them only while About is on screen and System Settings is open
  (and for a minute after an Allow prompt).
- **With music:** between the equalizer's listening windows it reads 0.0; while it listens, at most
  about 0.5. Over 45 minutes of music: median 0.02, 99 % of seconds under 0.41, a short spike only
  at track changes.
- **Full-screen apps:** while one is open, every mouse move anywhere on the screen woke Notchev
  (about 6.5 for as long as the mouse moved). Now about 1.3; the menu bar stays covered near the
  notch exactly as before.

### Settings and Customize

- **Opening Customize:** 1800–2500 → 700–1250. **Closing it:** 500–600 → 230–320. The widget no
  longer draws itself again at every frame as it grows into place, the Open Widgets list is built a
  moment after Customize has come in, and Customize is taken down on the efficiency cores.
- **Closing Settings with a widget picked** in Settings ▸ Widgets: 1500–1900 → about 165.

### Still to do

Still above 100: letting go of a widget in Settings ▸ Widgets (Done), opening Customize, opening
Settings from the gear, the panel opening on hover, and Siri's app gallery. Memory at rest is about
205–230 MB with Settings prepared. The details and the method are in
docs/ENERGY-LOG.md.

### Updating

Settings ▸ About ▸ **Update Now** installs 0.8.1 in place and keeps your permissions (signed
exactly as 0.8). Or download **Notchev.dmg** below and drag it to Applications.

macOS 27 · MacBook with a notch (Apple silicon).

## What's new in v0.8

Notchev 0.8 is the biggest update so far. Every widget was rebuilt from the ground up on a
handful of building blocks, there is a completely new **Customize** editor to style every part of a
widget, the open island is now made of **cells** you size yourself, and you can save the whole
island as a **notch style** and switch between styles at any time.

> [!WARNING]
> This version uses even more energy than 0.7.3.2 and may have more bugs. A lot was rebuilt at
> once: if something looks or behaves wrong, please send it from Settings ▸ About ▸ Report a Bug.

### Widgets, rebuilt from the ground up

Widgets used to be 60-odd separate designs. In 0.8 they are built on **six bases**, and every
widget is one of them, so they all look, size and behave alike, and everything you can do with
one base you can do with every widget made of it:

- **Button**: a control you press or switch (Wi-Fi, Dark Mode, Screen Recording…).
- **Slider**: a level you drag (Volume, Display and Keyboard Brightness).
- **Label**: text that keeps itself current (Date & Time).
- **Live number with buttons**: a running value and its controls (Stopwatch, Timer).
- **Composite**: several parts working together (Now Playing).
- **Chart**: values over time (System, Battery Chart, Daily Usage).

On top of them come readouts, a ring, a list, a ruler, a row of files, a clock dial and a day grid.

**54 widgets** in six categories:

- **Media**: Now Playing, Volume.
- **Time**: Date & Time, Stopwatch, Timer, World Clock, Clock Face, Calendar.
- **Controls**: Wi-Fi, Bluetooth, AirDrop, Dark Mode, Night Shift, Keep Awake, Microphone, Mute,
  Sound Output, True Tone, Stage Manager, Low Power Mode, Screen Mirroring, Mission Control, Show
  Desktop, Apps, Emoji & Symbols, Display Sleep, Lock Screen, Focus, Screenshot, Calculator,
  Voice Memos, Notes, Clock, Home, and the new **Screen Recording**.
- **Battery**: Battery, Battery Chart, Daily Usage, Battery Time, Battery Health, Charge Cycles,
  Power, Temperature, Charger, Last Charge.
- **System**: System, the new **Memory**, Display Brightness, Keyboard Brightness, Uptime, Disk
  Space.
- **Tools**: Siri, Clipboard, Shelf.

#### New widgets

- **Screen Recording**: one click records the screen the notch is on, with the pointer and without
  the island itself. While it records, a thin red line, the time and a red dot run around the
  notch; rest the pointer on it for the time and a large red **Stop**. When it is saved, a
  thumbnail slides in at the bottom right as macOS's own does: click it to open the movie, drag it
  to the right to put it away, drag it anywhere else to use the file, or right-click for the usual
  menu (Save to Desktop / Documents, Show in Finder, Delete…). macOS's Stop in the menu bar now
  goes away as soon as the movie is saved.
- **Memory**: how much memory is in use, counted as Activity Monitor counts it.

#### Widgets that changed

- **Timer**: scroll the ruler to a length and start it. The ruler has a look of its own (colour,
  tick ends, material, corners), you can switch on hours and seconds, and **+1** adds a minute.
- **Clock Face**: the dial is styled like any button (symbol size, position, colour, edge), here or
  in another city.
- **Daily Usage**: its bars take the Battery Chart's look; the three colours mean light, moderate
  and heavy days.
- **Shelf**: choose how many files it shows (2–4); they are square tiles that fill the widget and
  are laid out again when you resize it, never stretched. AirDrop and Clear appear from four
  columns.
- **Battery**: the time left fits at any size, and on power it says **Charged** or **On Hold**, or
  **Calculating…** while macOS works it out.
- **Every button** now takes clicks over its whole drawn shape, not only around its symbol.
- **Smaller cells** show a widget as the same widget drawn smaller, never squeezed or with parts
  left out.

#### Not back yet

Screen Time, Up Next, Countdown, Network, AirPods Battery, Shortcut, App Launcher and Photo Frame
are not rebuilt yet. If you had them on your island they are **kept, not deleted**, and come back
in the version that brings them back.

### The new Customize editor

Pick a widget in Settings ▸ Widgets (or right-click it on the island ▸ **Edit…**) and choose
**Customize**. Customize grows out of the notch over the whole of Settings: the widget sits in the middle on graph paper, as large as the
room allows, with panels around it.

- **Pick any part** of the widget in the editor (a title, a time, a button, the progress line, a
  chart, the ruler, a calendar's days) and set it in the panel on the right:
  - **Texts**: size, style and typeface, how many lines it may take and how it shrinks to fit,
    alignment, colour, and a background of its own with its corners.
  - **Buttons**: material (Liquid Glass or solid), shape and corners, fill, and the symbol's
    colour, size and position.
  - **Progress lines**: the bar, the knob, the ends, the played and the remaining colour, and
    where the times sit.
  - **Charts**: colours for low, medium and high, percent lines and corners.
  - **Rulers and day grids**: colour, ticks, ends, fill and material.
- **Move and resize** each part on the editor; it snaps to guides and to the widget's edges, and
  parts in a corner stay concentric with the widget's corner. **Below / Above** decides which part
  is drawn over another where they overlap, and **Copy Size / Paste Size** makes one part exactly
  as large as another.
- **The widget itself**: its background, the background's colour and strength, and the widget's
  own settings (a city for a clock, how many files for the Shelf, and so on).
- **Undo and Redo** (⌘Z, ⌘⇧Z), **Before / After** to compare with how the widget looked when you
  opened it, **Reset Element** and **Reset Widget**.
- **Save Widget / Open Widgets**: keep a look as a named version and open it again on any widget of
  the same kind. The list opens out of its button: rename versions in place, see a picture of each
  on hover, open one (Undo takes it back), delete one or all.

### Settings ▸ Widgets

- **Drag a widget from the gallery** straight onto the island: it lands where you drop it (or the
  nearest free place) and takes the background most of your widgets already have, so it matches.
- **Undo and Redo** on the island too (⌘Z, ⌘⇧Z): moving, resizing, adding and removing widgets.
- The **page picker** in the stage's header now picks the page you are editing, like the one under
  the stage.

#### A new Size editor: the panel is made of cells

The open island is now a board of **square cells**: you choose their size, the gap between them and
how many columns and rows there are, and the panel is exactly as large as they make it.

- **Drag the island's edges** (or the Width and Height sliders) to add or take away one column or row
  at a time. Widgets keep their cells, so they never change shape: they only grow or shrink with
  the cells.
- **Cell size**: smaller cells fit more widgets in the same room, larger ones fewer and larger. The
  **gap** keeps the panel's size and leaves the widgets a little smaller or larger.
- Up to **18 columns** and **6 rows**, cells from 27 to 60 pt. A widget that no longer fits goes to
  **Didn't Fit**, with its look kept, and can be put back when there is room.
- **Reset Size** puts back exactly what you had when you opened Size: the cells, the gap, the
  columns and rows, the ready-made size and every widget where it was.
- **Ready-made Size** opens out of its button with a picture of the island at each size, from Extra
  Small to Extra Large.
- The editor was redesigned: the island's desktop unfolds down to the controls at the bottom of the
  window when you switch to Size, and the grid's cells are shown as dots.

#### Notch styles

**Save Notch Style** (beside the Widgets title) keeps the **whole island** as it looks right now:

- every page's widgets, each with its look, its parts and its place,
- the top bar and its pages,
- the cells, the gap and the ready-made size,
- the island's surface, its colour, the music bars and the volume's style.

**Open Notch Styles** lists them: rename them in place, rest the pointer on one to see its home
page, **Open** one to switch the whole island to it (the one in use says **Current**), or delete one
or all. Keep a calm style for work and a busy one for the weekend, and switch in one click.

### The island

- **Swipe between pages**: a two-finger sideways swipe on the open panel turns its pages. The
  Timer's ruler and the Shelf's files keep their own scrolling.
- **The recording card**: while recording, the notch shows a larger timer and a red Liquid Glass
  **Stop** side by side.
- Settings shows the app's real icon.

### Updating

Settings ▸ About ▸ **Update Now** installs 0.8 in place and keeps Accessibility, Input Monitoring
and your other permissions: it is signed exactly as 0.7.3.x. Or download **Notchev.dmg** from the link at the top
and drag it to Applications.

macOS 27 · MacBook with a notch (Apple silicon).

## What's new in v0.7.3.2

- **The anchored window, Release beside the notch**: the app's name and Release now fit in full,
  in a black band on both sides of the notch with the window right under it, and nothing below
  the window any more (no black bar). While something plays, they sit just outside the music
  icons, as if the notch were a little wider.
- **Release under the window**: the bar under it is slimmer (22 pt), and the window reaches almost
  to the screen's top.
- **App gallery icon size**: Settings ▸ Spotlight ▸ App Gallery ▸ Icon size, from Small to Extra
  Large; the gallery's window grows with the icons, so a row keeps its number of apps.
- **Settings on a larger MacBook**: on the 14.2" and 16.2" Pro and the 15.3" Air it takes the same
  share of the screen as on the 13.6" Air, instead of staying 1180 × 740.

## What's new in v0.7.3.1

Updates that keep your permissions, every permission explained, and the island sized for each
MacBook's screen.

- **Updates install themselves**: Settings ▸ About ▸ **Update Now** downloads the new version,
  checks that it is intact and signed exactly like the copy you have, puts it in its place and
  reopens Notchev. No disk image, no dragging, and Accessibility, Input Monitoring and the
  others stay allowed. (From this version on: this one is installed the old way.)
- **Permissions, one by one**: About lists every permission on its own row. Open one to see each
  feature it turns on and whether that feature works right now, where its switch is in System
  Settings, step by step, and **Allow…** / **Reset…** (for a switch that is on but belongs to an
  older copy).
- **⌘Space on macOS 27**: it also needs **Input Monitoring**; Notchev now asks for it, says so
  in Settings ▸ Spotlight when it is missing, and diagnostics no longer report it as running when
  macOS refused it.
- **Volume and brightness keys after unlocking**: if macOS refuses the key tap right after the screen
  is unlocked, it is tried again after 1, 3 and 8 seconds instead of staying off until a restart.
- **Every notched MacBook**: the 13.6" and 15.3" Air and the 14.2" and 16.2" Pro are recognised by
  their panel, and the open island is drawn at the same physical size on each (the 14" and 16" Pro
  about 13 % larger in points). External displays are unchanged.
- **A nicer disk image**: a dark window with an arrow onto Applications.

## What's new in v0.7.3

The same island and the same Settings, for a fraction of the energy: nothing looks or moves
differently. Activity Monitor's Energy Impact, before → after:

- **Settings opens and changes pages without a cost spike**: it is built once a few seconds after
  launch, unseen, and kept; the widget gallery's pictures are there at once. A tour of every page
  ~510 → 15–23, opening it the first time 134–157 → 20–24 (it takes the keyboard only with the
  first click in it). About 110 MB more memory.
- **Scrolling Settings ▸ Widgets** ~1400 → ~12 and no more dropped frames: a trackpad scroll moves
  the page on the window server and the page itself once it stops; the ends stretch and spring back
  as before. The same for every Settings page.
- **Siri**: its lists are read ahead and kept, searches run on the efficiency cores (typing a first
  word after launch 377 → 286, the first opening 79 → 71).
- **At rest** the app no longer wakes up at all (the clipboard is looked at every five seconds once
  nothing has been typed or clicked for a minute).
- **The panel's pages** slide in from their side of the header as they fade in.
- Details: docs/ENERGY-LOG.md; how it was done:
  docs/OPTIMIZATION-PLAYBOOK.md.

## What's new in v0.7.2

Customize rebuilt from the ground up, more of every widget to style, and a battery page laid out
like the iPhone's Battery Usage.

- **Resizing and dragging, from scratch**: an element's outline is exactly its frame. Keep Shape
  on gives four corner handles and scales it as a whole; off gives eight. Text keeps its own size:
  wider fits more words, taller adds lines (or, switched off, grows the letters), narrower cuts the
  text or shrinks it (Too Long: Cut / Shrink) without changing its height. Nothing limits how large
  an element gets or where it goes.
- **Inspector**: Layer (In Front / Behind, offered only where elements overlap), Frame and Keep
  Shape, Text (wording, most lines, too long, lines when taller, alignment), Font (style with
  italic, weight, size, colour). The rarer settings are out for now.
- **Buttons**: shape, corners, material (Glass, Tinted Glass, Solid, Outline, None), button colour
  and icon colour — previous and next included. **Bars**: the shape of their ends and a knob where
  the fill ends (circle, pill, square, line) in a colour of its own; the times under Now Playing's
  line take a colour too. **Pictures**: corners, border, shadow, colour strength, opacity.
- **Now Playing**: Back and Forward by seconds (off until switched on; the seconds set on each).
  Size L runs the cover out to the widget's edges; previous/next and the progress bar have S, M, L
  of their own. The row of buttons makes room for what is switched on and never runs out of the
  widget.
- **Behaviour** says what each setting does and when; Only Active and Dim Inactive appear only
  where a widget has an idle state.
- **Battery page, like the iPhone's Battery Usage**: the chart in hourly bars (grey, green while
  charging under a cap, red when low); new widgets **Daily Usage** (the last eight days, a click
  picks a day for the chart too, with the iPhone's "more / less than usual" sentence), **Screen
  Activity** (the displays on and off that day) and **Last Charge**. The page is laid out anew once
  (the old one kept aside).
- Fixes: the Elements list's symbols on the white theme; Daily Usage on a low widget.

## What's new in v0.7.1

The same island for far less of the window server's work: what Notchev costs macOS to draw,
not only what it costs itself. Everything looks and moves as before, apart from Settings' plain
background.

- **Settings**: touring the pages takes about two thirds less of the window server (13.1 → 4.3 J);
  General left open went from 0.8 W to 0.02 W (its animation picture now plays only when it moves
  and while it is in view).
- **Opening the island**: 10 opens and closes 7.8 → 4.4 J in the window server; the open panel on
  a playing track about half (its progress line now really steps twice a second).
- **At rest with music**: 17.7 → 14.5 mW (the fade's soft black is drawn once, not blurred again
  for every frame of the bars).
- **Settings' background and sidebar are a plain material** instead of glass, in the same greys;
  the segmented bars and buttons keep their glass.
- How it was measured (the app, the window server and coreaudiod together, with a real pointer):
  docs/ENERGY-LOG.md, docs/PERFORMANCE-TESTS.md
  and `Scripts/perf/ws/ws_bench.py`; the method, for the next round:
  docs/OPTIMIZATION-PLAYBOOK.md.

## What's new in v0.7

Every widget is editable down to its parts, the top bar is yours to arrange, a window can be held
under the notch, and Spotlight reaches people, events and words.

- **Customize a widget**: Settings ▸ Widgets ▸ Customize (or right-click a widget ▸ Customize). The
  widget grows out of its place on the stage into a one-widget editor: an outline of its parts, an
  inspector for the widget and for each part (show or hide, size, weight, colour, alignment,
  corner), and the widget itself on a canvas. Unlock the layout and every part becomes a frame you
  move and resize on a grid, with guides, align and distribute, spacing, flip, duplicate, decorations
  and a density control; what no longer fits waits in a "Didn't fit" tray. Everything is undoable
  and a widget without changes looks exactly as before.
- **57 widget kinds** (26 new): readings of the battery (time, health, cycles, power, temperature,
  charger, a chart), controls (sound output, mute, True Tone, Stage Manager, Low Power Mode, Screen
  Mirroring, Mission Control, Show Desktop, Apps, Character Viewer, Display Sleep), time (world
  clocks, an analog clock, a month calendar, Up Next from Calendar, a countdown), system (network
  speed, disk space, uptime, AirPods battery) and tools (a Shortcut, an app launcher, the clipboard,
  a photo frame).
- **Top bar and size**: Settings ▸ Widgets ▸ Top Bar arranges the bar beside the pages: which items
  (clock, now playing, toggles, screenshot, lock, release window…), on which side, in which order;
  items that do not fit go into an overflow menu. Size changes the panel's size and the widget grid
  by dragging its handles, and widgets that no longer fit park safely.
- **Size by cells**: Settings ▸ Widgets ▸ Size now works in cells. Add columns (one at each side at
  once) or rows (at the bottom) and every widget keeps its cells and its place about the notch, so
  more cells are simply more room. The cells keep their size and the panel grows with them, or
  turn on Keep Panel Size and the cells and the gap get smaller instead. Cell width, height and gap
  have their own sliders; the most used controls sit right under the stage.
- **Moving and resizing parts** of a customized widget lands exactly where the outline showed and
  comes back exactly when dragged back (checked on ten widgets, every part, every handle). A
  part's S, M, L size in Settings ▸ Widgets now works in a customized layout too: it scales the
  part's frame about its middle.
- **Window Anchor**: hold another app's window centred under the notch. "Anchor Front Window" in the
  menu bar item or Spotlight (⌘5, or ⌘↩ on a window in ⌘6), `notchisland://anchor/front`, or drag a
  window to the notch: the island shows where it will land. It stays put (moved, it goes back;
  resized, it stays centred at its new size), is let go when you drag it away, zoom it or close it,
  and remembers its size per app. With "Live copy when covered" a live picture floats above the
  windows that cover it (asks for Screen Recording the first time; click it to bring the real
  window forward). Needs Accessibility; each part can be switched off under Settings ▸ Live Activities ▸
  Window Anchor.
- **Spotlight**: ⌘8 People & Calendar (contacts: call, message, email, copy; your coming events), a
  word's definition from the system dictionaries, bookmarks from Safari, Chrome, Arc and Brave,
  content search and more folders for files, Quick Look with Space or ⌘Y, Reveal in Finder with ⌘R,
  time zones ("time in Tokyo", "15:00 London in Budapest"), date maths ("30 days from now"), more
  units and, if you turn it on, currencies (the European Central Bank's daily rates; what you type
  is never sent).

## What's new in v0.6

A battery page, a Spotlight that reaches the whole Mac, widgets you can have more than once, and
another energy round.

- **Battery page**: a fourth page in the open island (on Macs with a battery). Click the battery at
  the top, or pick it beside Home, Timer and Shelf. The level, how long until full or empty, the
  battery's maximum capacity and cycle count, the charger's watts, and an iPhone-style chart of
  today with charging, sleep and display-off times ("Last charged to 100 % at 7:40"). The history
  of the last 8 days stays on the Mac and is recorded without waking it. Chart style (bars, area,
  line), range (today, 24 h, 48 h), colours and captions: Settings ▸ Live Activities ▸ Battery
  Page, or right-click the chart.
- **Spotlight reaches more**:
  - **⌘5 System**: the island's own commands (its pages, Settings panes, keep open, edit a widget),
    Control Center switches (Wi-Fi, Bluetooth, Dark Mode, Night Shift, Focus…), about 65 System
    Settings panes by name or synonym, and Lock Screen, Sleep, Turn Display Off, Screen Saver, Show
    Desktop, Mission Control, Restart, Shut Down, Log Out and Empty Trash (asks first).
  - **⌘6 Windows**: running apps and their windows; Return switches, ⌘H hides, ⌘Q quits.
  - **⌘7 Emoji**: find an emoji by name; Return pastes it, ⌘C copies it.
- **Widgets**:
  - The same widget more than once, each with its own settings: right-click a widget ▸
    Duplicate.
  - Widgets in the panel's bottom corners follow the panel's curve, and Now Playing's cover takes
    corners that match its padding.
  - The widget gallery is grouped into Media, Timers, Controls, Battery, System and Tools.
- **Energy** (Activity Monitor, worst 5 s, v0.5.1 → v0.6, both on battery):
  - Opening Settings 501 → 425 (−15 %), Siri's app gallery 48 → 41 (−16 %), flicking between
    the panel's pages 53 → 49 (−8 %), opening the panel 12.8 → 12.4. The battery page opens on
    less than the home page (7.5).
  - Siri's glow now runs entirely in macOS's render server; app icons are kept on disk; typing in
    Spotlight does less work per key.
  - Not met yet, and written down: the first search after a launch (the new sources: +18 %), fast
    repeated opening of the panel and Siri, and Settings, still far above 30. Every number, what
    changed and what was tried and left out: docs/ENERGY-LOG.md and
    docs/PERFORMANCE-TESTS.md (also inside the app).

## What's new in v0.5.1

Less energy for the same island: every animation looks and moves as before.

- **Settings opens on about 40 % less energy**: Activity Monitor's peak about halved.
- **Opening the panel** drops under 30 in Activity Monitor (38 before); Siri's rooms, the timer
  page and the volume card that runs out to macOS's own take less too (the card's peak 28 → 5).
- **Music bars**: fewer wake-ups between analyses, no audio-device restart for every banner, and
  almost no work while the music is silent.
- **AirPods**: the headphones' details are read with one process instead of two, off the main
  thread.
- **About 10 MB less memory** at rest.
- The measurements, before and after, and the tests behind them ship with every copy:
  docs/ENERGY-LOG.md and docs/PERFORMANCE-TESTS.md
  (also inside the app).

## What's new in v0.5

Spotlight that finds every app, an Update button, and Settings that look native down to the corners.

**Spotlight** (called Siri before)
- **Every app is found:** tools that live inside other apps (Xcode's Device Hub, Instruments,
  Simulator…), macOS's own user apps (Screen Time, Paired Devices…) and apps outside the
  Applications folders. Names written together are split at their capitals, so "hub" finds
  DeviceHub.
- **↑/↓ show where you are:** the row the keys moved to is marked in the theme's colour.
- The selection sits in the panel's rounded corner exactly.
- In Settings the page is now called **Spotlight**, with a magnifying glass.

**Updates** (Settings ▸ About)
- Notchev looks up the newest version itself. **Download Update** saves it into your Downloads
  folder and opens it: quit Notchev, drag it onto Applications and choose Replace. macOS checks
  it like any download.

**Settings**
- Every button is the system's own, in a capsule; the main actions are highlighted.
- The choice bars (Follow the Music / Animation, the shortcut, the widths…) have their final width
  as soon as the page opens, instead of widening on the first click.
- Every grey card is rounded concentric with the controls in its corners, as in macOS's own
  settings; switches, text fields and footnotes are laid out as there.
- The widget studio's stage and gallery cards match too.

**Diagnostics** (for testers who turned them on)
- macOS's own harmless log messages are listed apart, each explained, and no longer counted as
  errors. Being offline is a wait, not a failure.
- More honest findings: an update or a new build is not an unclean exit, battery energy is judged
  only after half an hour on battery, only new crash reports count, and apps missing from macOS's
  Spotlight index are shown as found by Notchev rather than as a problem.
- Reports list what Spotlight knows that the app list leaves out, so a missing app can be traced.

**Fixes**
- No more errors from audio devices that have just disconnected, or from wallpaper pictures that
  are gone.

For v0.4.6 – v0.4.10 (liquid volume and AirPods cards, AirPods noise control, the theme colour,
calculations in Spotlight, screenshots in bug reports, a much lighter battery footprint), see the
**[Releases page](https://github.com/vdavid0814/notch-island-public/releases)**.

---

## What's new in v0.4.5

Report bugs and ideas straight from the app, and optional diagnostics that help find problems on
your Mac.

**Report a Problem or Suggest a Feature** (Settings ▸ About)
- **Report a Bug:** what happened, what you expected, how to make it happen and how often.
- **Request a Feature:** your idea and why it would help.
- Both go straight to the developer, with the app's state attached if you allow it. Without a
  connection they are kept and sent later.

**Diagnostics** (Settings ▸ About ▸ Diagnostics, off by default in this version; on by default
since v0.8.2)
- Crashes, hangs and errors go to the developer through Sentry, and the hourly numbers (energy,
  memory, which features run) through Mixpanel, both in the EU, under an anonymous id. A full
  report (the Mac, macOS, displays and sound devices, permissions, every setting and feature's
  state, whether Spotlight finds your apps, Notchev's log and crash reports) goes when you send
  one, after a crash and when something stops working or uses unusually much energy.
- **Energy:** Notchev's own use in milliwatts, CPU, wakeups and memory, a reading every 10
  minutes, on battery and on the charger, plus the battery's health and the apps using the most
  energy.
- Every number is compared with the developer's Mac on the same version; anything unusual is
  flagged at once.
- **Preview Report…** shows exactly what would be sent. Never sent: your clipboard, the files on the
  Shelf, what you search for, or what is playing.

---

## What's new in v0.4.4

Music bars you can choose, a steady privacy dot, and smoother motion.

**Music bars** (Settings ▸ General ▸ Music Bars)
- **Follow the Music or Animation**, chosen separately **on battery** and **on the charger**: e.g. only a set animation on battery (nothing is listened to, no purple dot) and following the music on the charger.
- **Listen more often while charging:** on the charger the bars take a new reading every 1.8 s (0.8 s of listening, 1 s of rest) and move at 60 fps; on battery 2 s of listening in every 8, at 12 fps.
- **The purple dot no longer flashes:** while music plays the audio capture stays open and only the analysis rests, so macOS's indicator stays on steadily instead of blinking every few seconds.
- **Smoother changes:** a new reading crossfades into the old motion over 0.6 s (place and speed), a beat cut off mid-swell eases down instead of snapping, and after silence the bars drift back to breathing from where they are.
- The bars move 10% faster while following the music; silence returns them to breathing after 1 s.
- The analysis window is 1920 samples (Accelerate's DFT, no padding).

---

## What's new in v0.4.3.1

- Settings ▸ General starts with a note: Notchev is still in beta; if some gestures don't work, check in About that its permissions are allowed, then quit it and open it again from Applications with Spotlight.

---

## What's new in v0.4.3

Far less energy for the island's everyday moves, a Settings opening without leftovers, and a pill
that stays put.

**Energy** (MacBook Air M5, battery, Activity Monitor's Energy Impact, worst 5 s, against v0.4.2)
| | v0.4.2 | v0.4.3 |
|---|---|---|
| Opening and closing the panel fast, over and over | 85 | 27–34 |
| Hovering in and out fast, over and over | 67 | 20 |
| Siri's app gallery, first opening | 285 | 86 |
| Settings ▸ Widgets | 222 | 157 |

- The closed panel is kept for 10 s, so opening it again only shows it; its clocks and monitors stand still meanwhile.
- The Fade style's glass is parked out of sight at the pill instead of being taken down and set up again.
- The panel and Settings no longer resize their window on close or after opening.
- Siri reads Apple Intelligence's availability, the app list and the gallery's first icons ahead, in the background.
- Pictures, icons and covers are decoded on the efficiency cores; Settings' teardown after closing runs there too.

**Fixes**
- **Opening Settings from the panel:** the panel's widgets no longer stay on the growing island for half a second; Settings and its pages come in on time, cross-faded by the system.
- **The pill no longer disappears** for a few seconds after closing the panel while music plays.

**Known issues**
- Settings' first opening still costs about as much as in v0.4.2 (Energy Impact ~140).

---

## What's new in v0.4.2

More precise pointer tracking in Siri and on the island's edge, covers that no longer vanish, and
smoother moves between Siri's views.

**Pointer**
- **The island closes where you visibly leave it:** the slack around its edge is 2 pt instead of 8, so it no longer stays open under a pointer just below it.
- **Siri follows the pointer precisely:** the row or app under the pointer is worked out from where the pointer is at every move, so the gaps between rows, a list scrolled under a resting pointer and a move inside the row the arrow keys just left all select correctly.
- The selection plate is a faint light plate as in the system's Search window; it follows the pointer closely, and next to the island's bottom corners its own corners round with them.

**Now Playing**
- **Covers no longer disappear after a while:** the same track reported again without its cover (after sleep, or when Now Playing moves between sources) keeps the cover it had, and a cover Music delivers late is asked for again after 2, 4 and 8 s.
- A player's short silence between two tracks no longer makes the pill leave the notch and come back.
- The equalizer reads the music again between beats (its analyses read silence, so the bars followed only the beats).

**Siri**
- Between the field, the list and the app gallery the glass follows the outline as it moves; the gallery no longer reflows its grid while the island resizes, and what shows under the field cross-fades.

**Look & Settings**
- **Fade:** its clear glass has a 25 % touch of the warm brown (was 10 %).
- Sliders and steppers in Settings keep their length while the value beside them changes.

**Energy**
- **⌘Space** only watches the keyboard while its modifier is held: typing anywhere no longer wakes the app (Energy Impact ~0.2 while typing before).
- On battery, pages in the panel swap with a plain cross-fade.
- Settings reads the Login Items state off the main thread.
- At rest 0.0; after a stress run of fast opening, hovering, page switching and Settings, memory stays flat at ~38 MB (no leaks) and the rest is 0.0 again.

---

## What's new in v0.4.1

The island opens and closes on the render server, an equalizer that breathes to the beat, covers
that cross-fade without a gap, a warmer Fade — and far less energy while music plays.

**Opening and closing**
- **The island's outline is animated by the system's render server.** SwiftUI draws the panel once, still, and a mask plays the spring: the app no longer redraws every frame while the island moves. The content is revealed by the growing outline.
- The glass no longer clicks into place when the island lands.

**Now Playing**
- **The equalizer breathes to the music:** the bars move on the render server between short listening windows, with a soft lift on prominent kicks (bass) and cymbals (treble); neighbouring bars pull each other 15 %. Steadier after a track or volume change, no clicks.
- **Covers cross-fade** with a small spring when the track changes, and the old cover stays until the new one arrives (no empty cover in between).

**Siri**
- **⌘C in Clipboard** copies the selected item — no click on it needed.
- The app gallery keeps its app list and icons between openings.

**Look**
- **Fade:** the black clears 5 % earlier down the middle and 2 % earlier along the sides, over a longer ramp; its clear glass has a 10 % touch of the warm brown from the macOS 27 light wallpaper.

**Energy** (MacBook Air M5, release build, Activity Monitor's Energy Impact)

| | v0.4 | v0.4.1 |
|---|---|---|
| At rest with music playing | 1.3–1.4 | mostly 0.0–0.3 |
| Opening the panel once | ~19–28 | ~13 |
| Opening and closing it fast, over and over | ~115 | ~83 |
| Hovering in and out fast, over and over | ~124 | ~71 |
| App CPU per open + close | ~304 ms | ~180 ms |

- The timer's ruler is drawn as a plain picture until the pointer is on it.
- Pictures (covers, wallpapers, icons) are decoded on one low-priority thread.

**Known issues**
- The corner's edge light can look slightly jagged in some openings.
- At rest the Energy Impact can rise to ~1 while other windows change a lot (the full-screen check reacts to them).
- The open's small overshoot bounce is gone for now.

---

## What's new in v0.4

An equalizer that follows the music, Siri's clipboard history, a Fade style like the iPhone's
Siri, the app's own icon — and about half the memory.

**Now Playing**
- **The equalizer follows the music.** The five bars beside the notch — bass on the left, treble on the right — move with what is actually playing, in the cover's colours, as tall as the cover opposite them; neighbouring bars lift each other a little. macOS asks once for **System Audio Recording**: the sound is only measured, never recorded or kept. Without the permission (or in a quiet intro) the bars breathe as before.
- With the Fade style, the compact pill's edge no longer glows for ~3 s after the island closes into it.

**Siri**
- **Clipboard history (⌘4):** the last 50 copied texts, kept on this Mac only; texts that password managers mark as concealed are never kept. Return pastes the selection where you were typing. It can be switched off in Settings ▸ Siri.
- Lists are exactly as tall as their rows (up to the list height) and do not rubber-band when everything fits.
- The app gallery no longer jumps to the bottom while you scroll with the pointer over it.

**Look**
- **Fade** fades like the iPhone's Siri: black through about two thirds of the island, easing slowly out, clearing along the sides and the bottom in a mild V, with the glass's own edge light.
- A much fainter text halo on the see-through styles.
- Notchev has its own icon (Finder, the Dock, the disk image).

**Energy and memory** (measured overnight on a MacBook Air M5, the release build)

| | v0.3.2 | v0.4 |
|---|---|---|
| At rest | 26–28 MB | 19–21 MB |
| At rest after using Settings, Siri and the rest for hours | 82–91 MB | 42–44 MB |
| Volume / brightness key (peak) | 72–122 MB | 21–30 MB |
| AirPods / timer-finished banner (peak) | 73–95 MB | 30–32 MB |
| Opening Settings (peak) | 158–197 MB | 71–84 MB |
| At rest with music playing | 1.0–1.25 % CPU, Energy Impact 1.7 | 0.9–1.0 % CPU, Energy Impact 1.3–1.4 |

- The volume and brightness sliders, symbol animations (the volume symbol, the AirPods and timer bounces) and the native controls in Settings no longer set up ~40 MB of graphics memory each time they appear.
- Freed memory goes back to the system: after Settings or Siri close, the app returns to about where it was.
- The wallpaper pictures in Settings are decoded at the size they are shown, in the form the system displays directly: Settings ▸ General open 95 → 57 MB.
- The equalizer's audio analysis wakes the Mac half as often.
- Settings ▸ Widgets left open: ~3.5 % CPU (was ~10 %).
- No leaks: hours of opening, closing and resting, a hundred opens in a row, memory flat to 0.1 MB. Energy Impact stays below 50 in every animation (opening the panel ~28, Siri's app gallery ~45).

**Known issues**
- Opening and closing the island costs about the same CPU as in v0.3.2.
- Settings ▸ Widgets left open uses ~3.5 % CPU: its live widget previews redraw every second.
- Switching between Settings pages can reach ~84 MB for a moment.

---

## What's new in v0.3.2

Browser playback that resumes reliably, a preview-wallpaper picker, widget element sizes
that always differ, timer and Siri fixes, and less memory after Settings.

**Now Playing**
- **Safari (and other browsers) resume after a long pause.** A browser suspends a background tab that has been paused for a few minutes, and the page then ignores every Now Playing command (play, toggle, seek, even the keyboard's play key). An unanswered play is now sent again with the browser brought forward for a moment; the focus then returns to the app you were in.
- Play and pause from the island are always the explicit command, never a toggle, so a paused video is never "paused" again.
- **Next and previous work on web videos.** When a page does not handle them, next goes to the end of the video (the page's autoplay moves on) and previous back to its start.
- The equalizer bars beside the notch take a faint tint of the cover's colour.

**Widgets**
- **Small, Medium and Large always look different.** Text is measured against the room it has; where the room caps it, Large takes all of it and Medium and Small a step and two below. Rings (battery, volume, brightness, CPU/RAM) and the percentage and icon inside them follow their element sizes too.
- The widget search in Settings is the system's own search field.

**Timer**
- Dragging the minutes past 0 no longer leaves the seconds at 0:01; 0:00 can be passed through and cannot be started.
- The ruler reads its value from the scroll itself: no jumps back while scrolling, a haptic on every step, and it starts on its value when the island reopens.

**Siri**
- Typing a suggestion's name ("application", "files", "shortcuts") lists it first, so Return opens it.
- The window is as tall as the results it shows, up to the full list.

**Settings**
- **Preview Wallpaper** (General): your own desktop, the macOS default wallpaper in dark or light, or a black-and-white test pattern — used by every picture in Settings and by the widget studio. "Your Desktop" now shows the wallpaper that is really on screen, including the system's moving wallpapers.
- The pictures of each setting show a real menu bar, the notch and the chosen wallpaper.
- The widget studio always shows the whole island.
- The title bar reads just "Settings".

**Memory**
- After Settings closes: ~57–88 MB instead of ~119 MB. The decoded wallpapers are released, Settings runs in a view graph of its own that goes with it, and freed memory is handed back to the system after Settings and Siri close.

**Known issues**
- Settings ▸ Widgets left open uses ~10 % CPU in this build (measured over 20-second windows); being investigated.
- Opening and closing the island costs about the same CPU as in v0.3.1.

---

## What's new in v0.3.1

An energy and memory update. Nothing looks or behaves differently; it just costs far
less. Measured on a MacBook Air (M5) with music playing, CPU as a share of one core
over 30-second windows.

**Memory — peaks stay below ~130 MB everywhere**
- Opening the panel peaks at ~40 MB instead of ~145 MB; Settings at ~100 MB instead of
  ~420 MB; the Siri app gallery at ~50 MB instead of ~285 MB; banners at ~40–80 MB.
- The cause: Liquid Glass drawn in the island's own outline was rasterised again for
  every frame of an animation. The glass is now drawn in a shape the system renders
  directly, and the exact outline comes from a clip.
- A 4.7-hour test (music playing, screen locked) stayed flat at 23 MB: no leaks.

**CPU**
- Opening and closing the panel costs less than half as much as before (about 0.35 s of
  CPU for open + close instead of ~0.9 s): springs stop once they are visually settled
  instead of running on for another second, and a morph animates only the island's
  outline, so the content inside is no longer laid out again on every frame.
- Settings ▸ General at rest: ~0.03 % instead of ~15 % (the animation-length preview
  now runs on Core Animation).
- Settings ▸ Widgets at rest: ~1.8 % instead of ~2.5 % (the live preview updates on its
  own).
- The open panel: the Now Playing progress line moves on Core Animation, and the
  System widget no longer animates every reading (it kept the panel redrawing).
- Idle with music: ~0.00 %; with the screen locked: ~0.002 %.
- The hover diagnostic (`demo/hover`) no longer opens and closes the island in a loop.

---

## What's new in v0.3

**Settings, rebuilt inside the notch**
- Settings grows out of the notch as a large page: sidebar of Liquid Glass, a soft
  black-to-grey fade, and an ⓘ next to every option that explains it on hover.
- Settings that change the look show small pictures: surface style, island size,
  a live preview of the open/close animation, the volume style, AirPods, battery.

**Look**
- Island surface: **Liquid Glass**, **Black** or **Fade** (black at the notch fading
  into glass). Switching between them no longer freezes the app.
- Five sizes: Extra Small, Small, **Standard** (default), Large, Extra Large.
- Header: native tab bar for Home / Shelf / Timer, a menu-bar-style battery icon.
- Widgets sit closer to the island's edge, with the same gap at the side and bottom.

**Widgets**
- Arrange the Home page on a live copy of your desktop: drag to move, drag a corner
  to resize (smoother now), arrow keys, ⌘-click several widgets to change their
  colour, background and opacity together.
- Every widget: colour, background (None / Plate / Colour / Artwork) with an opacity
  slider; one-cell widgets are always a single circle.
- Labels adapt to every size instead of being cut to “…”.
- **New widgets:** Date & Time, System (CPU and memory), and Control Center style
  controls — Calculator, Voice Memos, Screenshot, Notes, Lock Screen, Focus, Clock,
  Home — next to Wi-Fi, Bluetooth, AirDrop, Dark Mode, Night Shift, Keep Awake,
  Microphone.
- Now Playing: a wide, thick progress line with larger times; neutral buttons that
  can each get their own colour and opacity.
- Timer: set hours and seconds too, a cleaner ruler when switching units.

**Live Activities**
- **AirPods connected:** picture, name, and the battery of the left and right
  earbud and the case. It covers macOS's own AirPods card (or waits for it, or
  stays away — your choice).
- Volume and brightness: **Minimal** style beside the notch (default) or the banner
  under it; how long every notice stays up is adjustable.

**Siri in the notch**
- Many new options: shortcut (⌘/⌥/⌃ Space), swipe down on the notch to open,
  search delay, matching (word starts / anywhere / fuzzy), results per kind, which
  folders to search, app gallery columns / rows / order, answer length, web search
  engine, window width and list height.
- Inside Applications, Files or Actions a click on the field goes back.

**Performance**
- Settings used to take up to ~700 MB of memory while opening; now ~100 MB.
- Previews and background checks only run while they are on screen.

**New defaults:** hover delay 100 ms, close delay 100 ms, animation 400 ms,
volume/brightness Minimal for 1.5 s, AirPods card 5 s.

---

## Download

**[⬇ Download Notchev (.dmg)](https://github.com/vdavid0814/notch-island-public/releases/latest/download/Notchev.dmg)**, and get your key at **[notchevapp.com](https://notchevapp.com)**.
Every click with pictures: [notchevapp.com/start](https://notchevapp.com/start)

1. Open the downloaded `Notchev.dmg`.
2. Drag **Notchev** onto the **Applications** folder.
3. Open Notchev from Applications (or Spotlight).
4. The first time, macOS says it cannot verify the app, because it is not
   notarized by Apple. Click **Done**, then open **System Settings → Privacy &
   Security**, scroll down and click **Open Anyway** next to Notchev, and
   confirm. This is needed only once.
5. Paste the license key from your purchase and click **Activate**.
6. As it starts for the first time, a full-screen welcome goes through what its features
   need, one after another, and shows where to click: **System Audio Recording** (the music
   bars), **Calendars** (coming events), **Input Monitoring** and **Accessibility** (⌘Space,
   and the volume and brightness keys) and a few more. Allow the ones you want, skip the
   others. On macOS 27.3 and later, Accessibility is a list called
   **System & App Protection Override** where every app is added by hand; Notchev
   opens it and shows the steps beside it. **Automation** for Music or Spotify is asked
   for once you play something. At the end you choose whether to send diagnostics.
   Settings ▸ About ▸ Permissions shows each permission, what it turns on and where its
   switch is.
7. Later versions install themselves from Settings ▸ About ▸ **Update Now**, keeping
   your settings and permissions.

Needs a Mac with Apple silicon and **macOS 27** or later. It is made for a MacBook
with a notch, and works on screens without one too.
All releases: [Releases](https://github.com/vdavid0814/notch-island-public/releases).

---

## What it does

| State | When | Looks like |
|---|---|---|
| **Idle** | nothing to show | just the notch; an invisible hover target, no glass |
| **Compact** | a timer, stopwatch or music is running | glass hugging the notch, never taller than it: artwork + equaliser, or the countdown |
| **Banner** | volume/brightness key, charger plugged/unplugged, low battery, timer finished, a file drag somewhere on screen | drops just below the notch, auto-dismisses; volume/brightness have a live slider |
| **Expanded** | hover (≈0.2 s), click, menu or URL | the panel: Home (Now Playing + timer + shelf), Shelf, Timer |

* **Now Playing** — Music and Spotify out of the box (broadcast notifications +
  in-process AppleScript with timeouts); every player with the optional adapter.
* **Volume & brightness** — replaces the system HUD (needs Accessibility; it asks
  once). Keys it cannot act on (HDMI outputs, external displays) are left alone.
* **Battery** — plugged in / unplugged / fully charged / 20 · 10 · 5 %, each once.
  Optimised-charging holds say "Plugged In", never "Charging". Desktop Macs show
  no battery UI.
* **Shelf** — drag files onto the notch; they persist, drag back out anywhere,
  AirDrop or share them.
* **Timers** — countdown (with a finish banner, sound and haptic) and stopwatch.

Settings open in the notch (menu bar icon ▸ Settings…, the gear in the island,
or `notchisland://settings`).

---

## Permissions

| Feature | Needs | Without it |
|---|---|---|
| Island, timers, shelf, battery, showing volume/brightness | nothing | — |
| Replacing the system volume/brightness HUD | Accessibility | the system HUD stays |
| Music / Spotify artwork and position | Automation (per app) | title/artist still appear; Settings shows the status |
| The equalizer following the music | System Audio Recording (measured only, never recorded) | the bars breathe |

---

## Privacy

No advertising, and no account in the app. What the app sends, and where:

| What | Where | Turning it off |
|---|---|---|
| Diagnostics: energy, errors, features in use and the Mac's model under a random ID; a full report after a crash or fault, which can include what you typed into search, Shelf files with their folders, the model of your headphones and your apps, and your name if you filled it in. Your account's, your Mac's and your devices' names and the song playing are left out | Sentry and Mixpanel (EU) | On unless you say no, at the first opening or in Settings ▸ About ▸ Send Diagnostics |
| Bug reports and requests you write, with what you attach | Sentry (EU) and Discord | Only when you press Send |
| Looking for a new version (and, with diagnostics on, comparison figures) | GitHub | The update check has no switch |
| Your license key, a code made from the Mac's hardware ID and the Mac's model: when you put the key in, then once a day | notchevapp.com (Cloudflare) | Needed to use the app |
| Lyrics: the title, artist and length of a song, or of a video in a browser | lrclib.net | Only where you show lyrics |
| Exchange rates in search | European Central Bank | Off by default |
| Pictures in Siri's answers | Wikipedia | Only while you use Siri AI in search |
| A Spotify cover macOS doesn't hand over | Spotify's servers | With Now Playing |

As with any website, each of these also sees your internet address. A web search
or ChatGPT opens in your browser only when you choose it.

To show your AI agents, Notchev adds its hooks to the settings of Claude Code,
Codex, Antigravity and Vibe where they are installed, by itself, and keeps a copy of
each file. It also listens to T3 Code on your Mac, and through it to the computers
T3 Code is connected to. What it learns this way stays on your Mac. Settings ▸ AI Live
Activities ▸ **Show AI agents** turns all of it off and takes the hooks out again.

## Third-party

The downloadable app bundles [ungive/mediaremote-adapter](https://github.com/ungive/mediaremote-adapter)
(BSD 3-Clause License, © 2025 Jonas van den Berg and contributors) to read Now
Playing from browsers and video apps; its license is inside the app at
`Contents/Resources/MediaRemoteAdapter/LICENSE`.

Crash and error reports use the [Sentry Cocoa SDK](https://github.com/getsentry/sentry-cocoa)
(MIT License, © 2015 Sentry), which includes code from KSCrash, fishhook and
others; their licences are inside the app at
`Contents/Resources/ThirdPartyLicenses/`.
