# The widget system

How a widget is laid out, drawn and customized. Every kind goes through the same few types, so they
share one look and Customize works alike for all of them.

```
IslandWidget (what is stored: options, offsets, scales, styles, looks)
   │
   ├─ WidgetLayouts.layout(widget, room)   → WidgetLayout: a slot per part        (pure, no views)
   │        one file per kind: Features/Widgets/Layout/Kinds/…Layout.swift
   ▼
WidgetPlacement.parts(of:in:)              → [PlacedPart]: the slots with Customize's changes applied
   │        moves, sizes, boxes, the button's shape, pictures grown to the edges, other widget sizes
   ▼
WidgetCanvas(widget:room:) { part in … }   → draws each part at its frame; the kind only says what it shows
            WidgetText · WidgetButton · its own drawing (a line, a ring, a chart, a list)
```

Customize's editor and inspector read the same `PlacedPart`s and write through `WidgetPlacement`, so
what is outlined, dragged, typed and drawn is one thing (*Customize* below).

## The types

| Type | What it is |
| --- | --- |
| `WidgetRoom` | The widget's inside (`size`), the padding round it, the widget's corners, parts with nothing to show now (`hidden`), buttons that say a word now, by its width (`words`: Listen Again), how large a name is whole on one line, on two and on three (`whole`: what the sound plays on, copied text), and the song Now Playing shows (`song`, a `SongRoom`: its words and how tall a box each needs). |
| `WidgetSlot` | A part's place in the layout and what it is: `.text(TextSlot)`, `.button(ButtonSlot)` or `.drawing` (`isRound`: a line bent round, a ring or a dial). |
| `TextSlot` | How a text is set before Customize: size, the size it is cut at where it cannot be whole (`least`), what gives where it is too long (`overflow`: a list's rows are cut, all as large), weight, design, alignment, lines, tone (primary, secondary, the widget's colour), the widest text it comes to show, how tall the box is that its layout gives it (`box`: every text has one from the start, *The box* below), whether it shares its room with the text beside it (`sharesRoom`: Now Playing's title and artist), the largest its letters are whatever its box (`limit`: an artist is never larger than the title), and its `unit` ("%", "GB": the text's end, set smaller and dimmer). `.value`, `.name`, `.caption` are the three kinds of text there are. |
| `ButtonSlot` | How a button is drawn before Customize: its anchor, its symbol's share. |
| `WidgetLayout` | The slots and an `arrangement` number. Between two sizes with the same arrangement, what was placed by hand is taken along (`WidgetCarrying`); between different ones it is left to the layout. |
| `PlacedPart` | A slot with its frame, style, look and layer — ready to draw. |

## Rules of a layout

- **A function of the widget and its room alone**, never of what a value reads now: nothing moves as that changes. What
  little a layout has to know of the words its room says (`words`, `whole`, `song`). A part switched on
  that has no room gets no slot (`WidgetLayouts.hasRoom` then shows it off in Customize).
- **A text's frame is measured in letters**: its top is the capitals' top, its bottom the last baseline. It is
  *all the room there is* for that text, as wide as that can go; its alignment says where in it the letters stand. A text
  that gets longer shrinks in it, so the frame is as wide as the usual readings need at full size. Two texts, or a text and a button, line up by what is seen. `LayoutKit.band(size)` is one line's height.
- **Margins**: letters start `room.textMargin` in (11 pt from the widget's edge), a round part in a corner
  stands where `room.rect(size, in: .bottomLeading)` puts it (concentric, as far from the side as from the
  bottom), a round part on one row where `room.rowButton()` is.
- **Two arrangements for most kinds**: on one row (`room.isRow`) everything on one line, the caption over the
  value (`LayoutKit.pair`); taller, a header at the top and the main thing at the bottom (`room.captioned`). What is
  there alone stands in the middle (`room.centered`).
- **One type for one arrangement**, whichever kinds have it: a time among its buttons (`TimeAndButtons`: the timer, the
  stopwatch, a recording), rows and columns of like things (`ListColumns`: apps, copied lines, files), the title, figure
  and day over a chart (`UsageHeader`), dials side by side (`DialRow`). Widgets next to each other on a page read as one row.
- **A name is never cut**, nor is a value: there are shorter wordings, smaller letters and a second line, and
  what is needed less gives way to it (a control's state to its name).
- **A control on its own is its widget**: one cell wide or one row, the whole tile is the button.
- **Room is shared, not squeezed**: what is small beside its neighbour makes the neighbour smaller first; what
  still has no room is left out, the least needed first.
- **Room is used**: a wide widget's texts and buttons are larger, not further apart, and where one part has the width to
  itself they stand in its middle (`NowPlayingLayout`: from twice as wide as high). A size never shows less than a
  smaller one does.
- **Sizes of type** come from `LayoutKit` (`captionSize`, `nameSize`, `points`), not from numbers of a kind's own.
- Colours of its own only where they mean something (the timer's orange, a chart's).

## Texts (`TextFit`, `WidgetText`)

A text is set at the largest size that fits its frame in width *and* height, up to the size its slot gives it; in
a box of its own from Customize it grows with the box, short texts to about twice that size (`TextSlot.most`) and no
further. **Shrink** (what every text does on its own, `TextSlot.overflow`) means: exactly as small as it takes to be
whole, on as many lines as show it largest. A paragraph — three lines and more — is not set under 8.5 pt by itself
(`TextFit.lowestInLines`; a little smaller where its longest word would not fit a line there), anything else
and lines set in Customize not under 7 (`TextFit.lowest`); only a text that is
not whole there is cut with "…", in its widget's own room at a size that still reads well (`TextSlot.least`). **Cut** is
always at the one size, "…" at the end. A figure is never cut, also not where it is set to be: it gets smaller, and only
where it really is wider than its box. A new line is taken where the letters are more than 12 % larger for it
(`TextFit.gain`); its lines are of even length. A word is never broken. Lines are broken and placed by `TextFit` and
drawn exactly there by `WidgetText`; alignment is across and up and down, with room under the last line for what hangs
there whether this text has it or not, so a line stays where it is as its words change. `shorter:` gives shorter
wordings (the first that fits is shown), `widest:` the widest it comes to read (so the letters keep their size as a
number changes).

`TextStyle` is what Customize sets of it, each field nil or plain until it is set. There is **one size** (`size`; nil:
Auto, the above) and **one number of lines** (`maxLines`; nil: the slot's, or in a box as many as it holds). A size or
lines set are what is drawn: the text's room, or its box, grows to hold them as they are set (`EditedParts.styling`,
`WidgetPlacement.textRoom`: on two lines as on one), inside the widget; on more lines, into the room that is free over and
under it (`EditedParts.free`) and not over its neighbours while the letters can be read so. The Lines bar counts every click
from the widget as it was before the first (`ElementEditing.setting(lines:)`): 1, 4, 1 comes back to the same box.
What is still too long for it gets smaller or is cut (`overflow`). Boards of older versions had a largest and a smallest size and a shrink switch: `LegacySizing` reads those and turns
them into the one size.

### The box (`WidgetLayout.boxed(in:)`)

**Every text of every kind stands in a box from the start** (`TextSlot.box`), as Now Playing's first did: the outline, the
handles, the guides, the gaps and the snapping go by it, and it is the same whatever the text reads now. A layout gives the
frame the letters stand in; the box is made of it in one place, for all kinds: up by what an accent reaches over the capitals
(0.19 of the size; a figure 0.03), down by what hangs under the line (0.21; a figure, for its comma, 0.1), but no more than half
the way to a text over or under it, all the way to anything else, and to five points before the widget's edge (a figure one). The
letters are where the layout put them: a figure in the middle of more room than it takes is in the middle as it is seen, though
its box reaches further down. Letters grow with a box made larger in Customize: words to one and a half times, figures to three and
a half (`TextSlot.most(in:)`), on more lines where it got taller. **A box is not made smaller than its text is whole in** at its
smallest: the handle stops there (`SongTexts.holding`).

### Now Playing (`NowPlayingLayout`, `SongTexts`)

Its rules are at the top of `NowPlayingLayout`, and every number in it follows from them: five points between any two parts
and to the edge (more only where the widget's corner is rounder), the cover as large as the widget lets it be, everything
beside it between the same two lines. The title comes first: with less room the parts give way in a fixed order — back and
forward, the playback line, previous and next, the cover — until only the title and Play are left. A slot is just as large
as what is drawn in it, so a gap that is measured is the gap that is seen.

**Its title and its artist share one room** (`TextSlot.sharesRoom`), each in its box, the same whatever plays; the letters fit
into it, up to a size in proportion: the title's at most a tenth larger than the artist's, however short it is (`NowPlayingLayout.artistShare`). Only a song that is not
read in those two boxes has the room shared out by how long it is (`SongTexts.fit` → `WidgetRoom.song`): every number of lines for
one is tried with every number for the other, and the pair read best is taken — the title before the artist, both whole. **What is
done to one of the two leaves the other as it is seen** unless it is in the way: the room is shared by the plain texts, not by
how one is styled (`SongTexts.plain`), and in boxes made by hand the artist keeps to the size noted with them
(`SongTexts.limit`, `noted`). Nothing is ever cut: letters
get smaller, on more lines, then what is only added to a title goes (`SongTitle.wordings`, `.name`, `.withoutLast`), and on one
row a title that could not be read over its artist has the artist's room as well.
A name with no space in it (a file's) goes on after one of its signs — `_ . - / +` — or, with none, anywhere
(`TextFit.ends`): that alone is broken, and only in such a box.

**Buttons count as they look**: a layout asks how wide each is in the shape and size it was given (`Buttons`), so one made
larger, or a circle where a capsule was, has its room from the others.

**With the song's words** (its Lyrics element, off in a new widget; `NowPlayingWordsLayout`) the player is laid out by the same
code as without them, in the widget's first cells, and the words are a column at its right, as in the Lyrics widget. The rules,
each held by a test of `SongWithWordsTests`:

- **The player is never narrower than six cells** (`playerCells`), the size it is whole at with its cover, names, line and
  buttons, and the words have two or more (`wordCells`), a third of a wider one. So a widget has them from 8 × 2 on
  (`hasRoomForWords`); smaller it is as without them, the switch in the settings is off with "No room at this size", and nothing
  on the widget offers them. Made larger, they are back.
- **The words cost the player nothing** (`thePlayerIsAsItIsWithoutThem`): every part is where it is in a widget as wide as the
  player alone.
- **They come second** (`theWordsComeSecond`): a third of the widget at most, in letters no larger than the title's.

`SongWithWordsPictures` draws all of it at every size (`NI_INSPECT=<folder>`), the buttons' glass as grey shapes.

They have their room only while there is something to read (`NowPlayingWordsState`): a video, a podcast or
a song nobody wrote down is drawn as if the element were off, and the next song starts as the last one was, so that nothing jumps
while it is looked up. **The two ways are two arrangements**: what was moved in Customize with the words is not what was moved
without them (`IslandWidget.otherArrangements`, `showingSongWords`), and either comes back as it was, also over a size too small
for the words (`landedWithOrWithoutSongWords`). **The settings decide
whether there are words** (the element); a double click on the title or the artist only puts them away for now and brings them
back (`IslandWidget.hidesSongWords`, outside undo), and in the settings they stay on. `SongWordsSwitch` says so by a faint mark
after the last letter, where there is room for one. Off in the settings, nothing on the widget offers them. Only `NowPlayingWords` reads the line being sung.

**Something else on the widget changes** (a part switched on or off, a button made larger) once a text was moved by hand: its
box goes along with its room. The widget notes what was on it as its texts were placed (`IslandWidget.arrangedLook`,
`noteArranged`); drawn with something else on it (`isRelooked`), `WidgetCarrying(refitting:)` puts each box as far from the edges
of the room it has now as it was from those of the one it had, off everything that is there. Nothing is written for it: switched
back, everything is as it was. The next edit writes down what is seen.

**Taken to another size** (`WidgetCarrying.apart`), a box ends five points before what it was off as it was made, or as near as
it was there; the title's and the artist's never touch. What counts is what is covered, a background with its box
(`PlacedPart.plate`). A size set at one size of the widget is there no more than its room lets it be. On an island of another
scale everything is where it was put.

Moved or sized in Customize, both texts get a box each just where they are seen (`EditedParts.taking`), the same with every
song; the one the editor gave the *other* text is marked (`IslandWidget.held`, `SharedTexts.swift`): that is no one's setting
and goes with the last thing placed by hand (`rejoin`). A colour, a typeface, a size or lines alone take nothing: they still
share. A box made too small for a longer title reaches into the free room round it, no more than needed and five points off
what is there (`SongTexts.grow`) — the box stored stays as it was made, and with a shorter title it is drawn so. A box also
notes how tall the text's own room was (`BoxSize.room`: the letters are as much larger as the box is taller), how large its letters
were, and a sum of the words it was made with (`words`; the words themselves are not stored), so the same song reads the same in
it. A background goes into the box as that is seen, not round it (`EditedParts.backed`).

A part placed by hand stays at that size, though it would have given way there (`NowPlayingLayout.keeps`). Drags and handles
also hold five points from the other parts and from the widget's edge (`ElementDrag.gap`).

### Texts inside a drawing (`InnerParts`, `InnerText`)

A time under a playback line, a value and a name in a dial, the unit by a ruler's marker are parts of their
drawing: `InnerPart.line` and `.text(id)`. They are the same `WidgetText`s — `PlacedPart.innerText(id, frame,
slot, style:, offset:)` gives each its place in the drawing — so a box, a size, an alignment or a background
works in a ring as it does anywhere. `isPart: false` is a caption that only goes along in such a text's type
(a dial's word, a graph's scale). The drawing's styles, scaled to the size it is drawn at, are in
`PlacedPart.texts`.

### A graph's key (`GraphKey`)

How far back a graph reaches — a button, which opens the ruler that sets it — and the names of its lines, each after
the dot its line ends in. `GraphKeyWay.ways` lists the ways to say it, the best first; `GraphCaptions` takes the first
that fits. The names of two or more lines come before all else and are there at every size a graph is laid out at: the
time gets shorter, then all the graph's letters a little smaller (a size set in Customize is kept, and this step comes
after the next), then the names go on a row of their own, and the time goes last. A graph too low for rows (under 56 pt)
has the names alone, one under another beside its lines. `ChartLook` says what of it is shown and where; `GraphRows`
gives the plot the rest.

## Buttons (`ButtonLook`, `WidgetButton`)

Every button is Liquid Glass on its own (`ButtonLook.glass`), a widget's main one tinted in the widget's
colour, a switch filled with it while on. A kind says otherwise in `WidgetKindSpec.standardLooks` (a readout's
symbol is a symbol alone, the timer's Start a capsule, the buttons on both sides of Play lower capsules on its middle:
`sideGlass`). `role` is what the button is for; what its look
leaves on Auto is coloured by it.

## Customize (`Views/Settings/Studio`)

While a widget is edited (`isElementEditing`) every part tells what it shows and where (`.shows(…)` →
`ShownWidget`): the text it reads, the size its letters got, the symbol on a button. `EditedParts` puts that
together with the widget and its room, and is all the editor and the panels talk to:

- **reads**: `frames` (as seen: a text without a box is its letters), `outlines` (what is dragged, and the numbers in
  Frame: such a text's is the box it would get, with room for what hangs under it, so a number typed is the number
  shown and one more never makes the letters smaller), `sizes(of:)` (the slider's range, ending where the text would
  no longer be drawn as set), `fitted(_:)`, `keepsShape(_:)`;
- **writes**, each giving back the edited widget: `putting` a part at a frame, `sizing`, `aligning`, `moving`,
  `styling` a text (with room for its size and lines), all through `WidgetPlacement.set`.

`CustomizeBand`, under the editor, is the picked part larger: a line's or dial's parts, a shape, a button's symbol; a
text that changes (a title, a copied line) short, as it is now and long, each where the widget would set it, with its size,
its lines and whether it is cut (`TextSamplesPanel`).

`WidgetElementEditor` is the stage (drags in `ElementDrag`, resizes in `ElementResize`, both pure geometry on
whole points, sticking to the other parts, the widget's middle and its margins — a centre on a centre exactly, to the
half point); under it the picked part large —
`InnerPartsPanel` for a line, a ring, a dial, a ruler, `ButtonSymbolPanel`, `FigurePanel` — and beside it the
inspector, one file per kind of part in `Inspector/`.

Opening Customize writes a widget down at the size it is now (`WidgetPlacement.rebased`); only looked at, it is put back as
Customize closes (`WidgetStudio.putBack`).

On a widget that is one button (`isFixed`) the button is only styled; shapes over it are moved and sized.

## Another size (`WidgetArrangement`, `WidgetCarrying`)

**Each size keeps its own arrangement.** Where things are and how large (`WidgetArrangement`: places, scales, a text's
size, lines, box and alignment, a button's shape and size, a picture's fit, a line's thickness) belongs to the size it was
set at; colours, type, material and symbols are the widget's at every size. `designSize` is the size of what is set now; the
others wait in `IslandWidget.arrangements` (the last 12). Everything that changes a widget's size goes through
`landed(on:)`, and everything that changes a widget through `WidgetBoard.update`, which notes the size the first thing was
set at (`noteArrangedSize`). So back at a size it stands exactly as it was left there, whatever was changed elsewhere in
between; at the size it had before anything was set, as it comes. A size it never was arranged at takes the *nearest*
arrangement along (`inEachArrangement`: the same whichever way it came there), and that is written down for the new size
only once something is changed there (`WidgetPlacement.rebased`).

**Taking along** goes by each part's own place in the layout, not by the widget's size: moved three points down it is three
points down there, a box over its whole room is over the whole of it there, a button half as large again is that. Texts
go by the side their letters stand at, so what stood in one line does at every size. Then the whole is
looked at (`isSound`): where a part comes over another or out of the widget that did not (what is drawn: out of the widget's
margin), everything goes a quarter,
a half, three quarters or all of the way back to the layout's own places *together*; no part is left behind alone.
A shape added goes by the widget: as far from its nearer edges, in its own proportions unless it reaches across it.
A button made larger and a text given more lines are that at another size where there is room, one after the other, and as
the layout has them where they would come over something (`WidgetCarrying.settled`); on a larger or smaller island, the same
cells, they stay as they were set.

**Added or dropped, a widget is as large as the room there is** (`WidgetBoard.nearest`, `landing`): the kind's own size
if that is free, else the one that fills the room best (`sizes`: the largest that takes no more of the board, then the nearest
to its shape; a clock three cells long stands upright in a gap one cell wide), down to one cell. A widget moved over a gap too small for it gets
as small as the gap, and is as it was where there is room again.

`version` 6 is this system. A widget stored before it keeps its version until Customize changes it; until then
`WidgetPlacement.current` turns it into today's terms as it is drawn. Where one of its parts was placed by hand,
every part keeps the place and size it had: `LegacyLayout` still knows the old layouts, `LegacyText` and
`LegacyButton` how texts and buttons were set in them, `LegacyPlacement` puts the two together. Where nothing was,
it takes today's layout in its own colours and looks. An element version 5 had no room for is off at that size alone
(`IslandWidget.leftOut`).
A kind that is not only placed but drawn another way now (whole units, a readout's figure on the caption's edge, System's
loads on one row, the shelf's files) has `WidgetConfig.drawsAsBefore` from that conversion: its layout and view keep to what
version 5 drew. Put back in Customize at every size, the widget loses it. To compare, draw every kind at every size in both
versions with one part moved, then with all of them moved, and look at what differs: `LegacyPlacementTests` holds what
that found.

## A new kind

1. Its `case` in `IslandWidgetKind` and its row in `WidgetSpecs.table` (elements, which are texts, buttons…).
2. `Layout/Kinds/<Kind>Layout.swift` and its line in `WidgetLayouts.layout`.
3. Its view: a `WidgetCanvas` with a `switch part.id`.
4. `Scripts/test.sh` (`WidgetLayoutTests` checks every kind at every size), then record its pictures
   (`NI_SNAPSHOTS=record Scripts/test.sh --filter WidgetSnapshotTests`).

## Tests that show what is wrong

- `WidgetLayoutTests`, `WidgetLookTests`, `CoreKindsTests`: every kind at every size and scale — inside the widget,
  clear of each other, legible, nothing cut, corners alike.
- `WidgetResizeTests`: every kind, each of its parts moved, sized and boxed in turn, at every size — nothing over another,
  out of the widget or out of line — and back at its own size exactly as it was. `WidgetSizesKeptTests`: every setting is
  its size's own, through Customize's own steps, the app quit in between. `WidgetLandingTests`: where an added or dropped
  widget lands.
- `WidgetPlacementTests`, `EditedPartsTests`, `TextSettingsTests`: what Customize writes is where the part then is, over
  every kind; `GestureModelTests` the same for every drag and handle at every size (in a process of its own).
- `EditorDriveTests`, `InnerPanelDriveTests`, `InspectorWritesTests`, `WidgetPressTests` press and drag in a hosted editor,
  panel or widget.
  `TextFuzzTests` and `PlacementFuzzTests` set random texts, styles and places. `InspectorWorksTests` finds a setting of the
  inspector that changes nothing. All of them in processes of their own (`NI_DRIVE`, which `Scripts/test.sh` sets).
- `NI_INSPECT=<folder> Scripts/test.sh --filter CustomizePictures` draws Customize for every sort of part.
- Liquid Glass is not drawn offscreen: how a button looks is checked in the running app.
