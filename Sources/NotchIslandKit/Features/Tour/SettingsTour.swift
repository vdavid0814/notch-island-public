import Observation

/// A step of the tour: a headline alone, or a part of Settings brought forward (`SettingsFocusView`).
nonisolated enum TourFocus: String, CaseIterable, Sendable, Equatable {
    /// "Let's Set Up Your Notch", over the whole screen (`TourWelcomePanel`).
    case welcome
    /// "Let's Start With the Basics", over Settings blurred.
    case basics
    /// General ▸ Appearance: what the island is made of.
    case appearance
    /// General ▸ Size when open: how large the island opens.
    case size
    /// General ▸ Opening and Animation: how fast the island grows out of the notch.
    case animation
    /// General ▸ Theme: the island's colour.
    case theme
    /// "Now Let's Set Up Your Widgets", over the Widgets page blurred. As it begins the island is
    /// emptied: Home and Shelf alone, nothing on Home (`AppModel.emptyIslandForTour`).
    case widgets
    /// Home's widgets, one at a time, each Added from its card in the gallery and put where the
    /// tour's island has it (`TourBlueprint`); after Now Playing, its ± seconds switched off.
    case addNowPlaying, nowPlayingSeek, addTimer, addRecording, addSystem
    /// On the real stage, Settings dimmed but clear round it: every widget picked with ⌘-click,
    /// then their plate lowered together from 40 % to 20 % (`isHandsOn`).
    case pickAll, plate
    /// A page of the user's made from the "+" beside the stage's pages (a Battery page), then built
    /// as the tour's battery page is (`TourBlueprint.battery`): each widget Added, Battery Chart made
    /// bigger and Battery moved on the stage itself (where to, outlined), Usage by App's title
    /// switched to Energy, Battery's parts down to its time left. Only on a Mac with a battery.
    /// Usage by App's title is switched on the island itself (Settings closed, the rest of the screen
    /// blurred: `TourIslandPanel`); Battery's time left, once its parts are switched, ringed on the
    /// stage (`timeShown`, a headline that goes on by itself).
    case newPage
    case addBatteryChart, resizeChart, addDailyUsage, addAppUsage, usageEnergy, addBatteryLevel, moveBattery, batteryParts,
         timeShown, addBatteryHealth
    /// The stage's Size: opened, the page shown made a row taller by the handle under the island
    /// and wider by one at its side (each outlined), then that size given to every page — or kept
    /// for this one (`skipTitle`) — and the page's own size taken back by Reset Size (passed over
    /// where it has none: given to every page).
    case openSize, resizeIsland, resizeWider, applyAllPages, resetSize
    /// The stage's Top Bar: opened, Siri dragged out of the right bar, Shelf moved to the end of
    /// the left one's pages.
    case openTopBar, removeSiri, shelfLast
    /// Button Colour: a colour for every button (nothing picked), then one button picked and
    /// coloured alone (`colourOneItem`, green).
    case colourAll, colourOne
    /// Last, with the rest of the island done: Now Playing, Timer, then Screen Recording (System is as it comes), from as they come to as the
    /// tour's island has them, by hand in Customize, every change a step of its own and nothing set
    /// for the user (`TourBlueprint.look`). Hands on, over Customize, the headline in the band under the
    /// editor: a part ringed in the editor until it is picked, then the row that sets it; a part to
    /// move or size has its place outlined in the editor.
    case customizeNowPlaying, coverFit, coverOpacity, artistAutoSize, artistAutoLines, artistBold, artistPlace, artistLargest, titleAutoSize, titleAutoLines, titleColour, titlePlace, titleLargest, progressColour, playGlass, previousGlass, previousShape, previousPlace, nextGlass, nextShape, nextPlace, closeNowPlaying
    case customizeTimer, timerElements, rulerPlace, timePlace, timeSize, timeAlign, timerGlass, timerShape, timerColour, timerPlace, cancelGlass, cancelSize, cancelSymbol, cancelPlace, closeTimer
    case customizeRecording, recordingGlass, recordingSize, recordingSymbol, recordingAutoSize, recordingLines, recordingSmallest, recordingPlace, closeRecording

    /// The page of Settings it is on; nil: over the screen, Settings not needed.
    var pane: IslandSettingsPane? {
        switch self {
        case .welcome: nil
        case .basics, .appearance, .size, .animation, .theme: .general
        case .widgets, .addNowPlaying, .nowPlayingSeek, .addTimer, .addRecording, .addSystem, .pickAll, .plate: .widgets
        case .customizeNowPlaying, .coverFit, .coverOpacity, .titleAutoSize, .titleAutoLines, .titleColour, .titlePlace, .titleLargest,
             .artistAutoSize, .artistAutoLines, .artistBold, .artistPlace, .artistLargest, .progressColour, .playGlass, .previousGlass,
             .previousShape, .previousPlace, .nextGlass, .nextShape, .nextPlace, .closeNowPlaying, .customizeTimer, .timerElements,
             .rulerPlace, .timeSize, .timeAlign, .timePlace, .timerGlass, .timerShape, .timerColour,
             .timerPlace, .cancelGlass, .cancelSize, .cancelSymbol, .cancelPlace, .closeTimer,
             .customizeRecording, .recordingGlass, .recordingSize, .recordingSymbol, .recordingAutoSize, .recordingLines, .recordingSmallest, .recordingPlace, .closeRecording: .widgets
        case .newPage, .addBatteryChart, .resizeChart, .addDailyUsage, .addAppUsage, .addBatteryLevel, .moveBattery,
             .batteryParts, .timeShown, .addBatteryHealth: .widgets
        case .usageEnergy: nil
        case .openSize, .resizeIsland, .resizeWider, .applyAllPages, .resetSize, .openTopBar, .removeSiri, .shelfLast,
             .colourAll, .colourOne: .widgets
        }
    }

    /// A headline alone: it goes on by itself after this long (or at a click). Nil: a part to
    /// choose on, which goes on once a choice is made.
    var hold: Duration? {
        switch self {
        case .welcome: .milliseconds(2600)
        case .basics: .milliseconds(2200)
        case .widgets: .milliseconds(2600)
        case .appearance, .size, .animation, .theme: nil
        case .addNowPlaying, .nowPlayingSeek, .addTimer, .addRecording, .addSystem, .pickAll, .plate: nil
        case .customizeNowPlaying, .coverFit, .coverOpacity, .titleAutoSize, .titleAutoLines, .titleColour, .titlePlace, .titleLargest,
             .artistAutoSize, .artistAutoLines, .artistBold, .artistPlace, .artistLargest, .progressColour, .playGlass, .previousGlass,
             .previousShape, .previousPlace, .nextGlass, .nextShape, .nextPlace, .closeNowPlaying, .customizeTimer, .timerElements,
             .rulerPlace, .timeSize, .timeAlign, .timePlace, .timerGlass, .timerShape, .timerColour,
             .timerPlace, .cancelGlass, .cancelSize, .cancelSymbol, .cancelPlace, .closeTimer,
             .customizeRecording, .recordingGlass, .recordingSize, .recordingSymbol, .recordingAutoSize, .recordingLines, .recordingSmallest, .recordingPlace, .closeRecording: nil
        case .timeShown: .milliseconds(3500)
        case .newPage, .addBatteryChart, .resizeChart, .addDailyUsage, .addAppUsage, .usageEnergy, .addBatteryLevel, .moveBattery,
             .batteryParts, .addBatteryHealth: nil
        case .openSize, .resizeIsland, .resizeWider, .applyAllPages, .resetSize, .openTopBar, .removeSiri, .shelfLast,
             .colourAll, .colourOne: nil
        }
    }

    /// Its headline: `lead` plain, `highlight` in What's New's colours, and a line under them.
    var headline: (lead: String, highlight: String, line: String?) {
        switch self {
        case .welcome: (String(localized: "Let's Set Up"), String(localized: "Your Notch"),
                        String(localized: "A few quick steps, one at a time."))
        case .basics: (String(localized: "Let's Start With"), String(localized: "the Basics"),
                       String(localized: "Its look, its size, how it moves and its colour."))
        case .appearance: (String(localized: "Choose Your"), String(localized: "Notch Style"), nil)
        case .size: (String(localized: "Choose Your"), String(localized: "Island Size"), nil)
        case .animation: (String(localized: "Choose Your"), String(localized: "Animation Speed"), nil)
        case .theme: (String(localized: "Choose Your"), String(localized: "Colour"), nil)
        case .widgets: (String(localized: "Now Let's Set Up"), String(localized: "Your Widgets"),
                        String(localized: "Everything on your island is a widget."))
        case .addNowPlaying: (String(localized: "Add"), String(localized: "Now Playing"), nil)
        case .nowPlayingSeek: (String(localized: "You Can Turn Any Element"), String(localized: "On and Off"),
                               String(localized: "For example, turn off Back / Forward on Now Playing."))
        case .addTimer: (String(localized: "Add a"), String(localized: "Timer"), nil)
        case .addRecording: (String(localized: "Add"), String(localized: "Screen Recording"), nil)
        case .addSystem: (String(localized: "Add"), String(localized: "System"), nil)
        case .pickAll: (String(localized: "Pick Widgets to Change"), String(localized: "Their Background"),
                        String(localized: "Pick all of them: hold ⌘ and click each widget on the island."))
        case .plate: (String(localized: "Here You Can Change"), String(localized: "Their Background"),
                      String(localized: "For example, lower the plate from 40 % to 20 %, for all of them at once."))
        case .customizeRecording: (String(localized: "Now"), String(localized: "Screen Recording"),
                                 String(localized: "Click Customize on Screen Recording."))
        case .recordingGlass: (String(localized: "Put the Button"), String(localized: "on Glass"),
                             String(localized: "Click the button, then Glass."))
        case .recordingSize: (String(localized: "Make It"), String(localized: "Bigger"),
                            String(localized: "Under Background, drag Size to 190 %."))
        case .recordingSymbol: (String(localized: "Its Symbol"), String(localized: "Bigger Too"),
                              String(localized: "In the panel under the editor, drag Size to 230 %."))
        case .recordingAutoSize: (String(localized: "Let the Name"), String(localized: "Fit Itself"),
                                String(localized: "Click the name, then turn on Auto size."))
        case .recordingLines: (String(localized: "Give It"), String(localized: "Two Lines"),
                             String(localized: "Under Lines, set 2 lines."))
        case .recordingSmallest: (String(localized: "Let It Shrink"), String(localized: "to 4 pt"),
                                String(localized: "Drag Smallest to 4 pt."))
        case .recordingPlace: (String(localized: "Fit the Name"), String(localized: "to the Outline"),
                             String(localized: "Drag it there, then drag its handles to the outline's size."))
        case .closeRecording: (String(localized: "Screen Recording Is"), String(localized: "Done"),
                             String(localized: "Click Done."))
        case .newPage: (String(localized: "Home Is Done. Now a Page for"), String(localized: "Your Battery"),
                        String(localized: "Click +, pick the battery symbol, then Create Page."))
        case .addBatteryChart: (String(localized: "Add"), String(localized: "Battery Chart"), nil)
        case .resizeChart: (String(localized: "Make It"), String(localized: "Bigger"),
                            String(localized: "Drag Battery Chart's corner to the outlined 5 × 3."))
        case .addDailyUsage: (String(localized: "Add"), String(localized: "Daily Usage"), nil)
        case .addAppUsage: (String(localized: "Add"), String(localized: "Usage by App"), nil)
        case .usageEnergy: (String(localized: "Usage and"), String(localized: "Energy"),
                            String(localized: "In this widget you can see what used the most energy and battery. Click the button to switch between the two."))
        case .addBatteryLevel: (String(localized: "Add"), String(localized: "Battery"), nil)
        case .moveBattery: (String(localized: "Move"), String(localized: "the Widget"),
                            String(localized: "Drag Battery where the outline goes, under Daily Usage."))
        case .batteryParts: (String(localized: "Elements Change"), String(localized: "What It Shows"),
                             String(localized: "For example, turn off Battery and Percentage, and turn on Time remaining."))
        case .timeShown: (String(localized: "Now It Shows"), String(localized: "Time Remaining"),
                          String(localized: "As you can see, how long your Mac will last on its battery."))
        case .addBatteryHealth: (String(localized: "Add"), String(localized: "Battery Health"), nil)
        case .openSize: (String(localized: "You Can Change"), String(localized: "Your Pages' Size"),
                         String(localized: "Let's try it: click Size, in the stage's corner."))
        case .resizeIsland: (String(localized: "You Can Make It"), String(localized: "Taller"),
                             String(localized: "Drag the handle under the island down to the outline."))
        case .resizeWider: (String(localized: "Or"), String(localized: "Wider"),
                            String(localized: "Drag a handle at the island's side out to the outline."))
        case .applyAllPages: (String(localized: "Apply to"), String(localized: "All Pages"),
                              String(localized: "A new size is only for the page you are on. Apply to All Pages gives it to every page."))
        case .resetSize: (String(localized: "You Can"), String(localized: "Reset the Size"),
                          String(localized: "Click Reset Size: the page goes back to the size every page has."))
        case .openTopBar: (String(localized: "Let's Edit"), String(localized: "the Top Bar"),
                           String(localized: "Click Top Bar, in the stage's corner."))
        case .removeSiri: (String(localized: "Add and Remove"), String(localized: "Buttons"),
                           String(localized: "For example, remove Siri: press and hold it, then drag it out of the top bar."))
        case .shelfLast: (String(localized: "Change the"), String(localized: "Layout"),
                          String(localized: "Press and hold Shelf, then drag it to the right side."))
        case .colourAll: (String(localized: "Colour"), String(localized: "Your Buttons"),
                          String(localized: "Click Button Colour and pick a colour: with nothing picked, every button and page takes it."))
        case .customizeNowPlaying: (String(localized: "Now Let's Make It"), String(localized: "Your Own"),
                                  String(localized: "Click Customize on Now Playing."))
        case .coverFit: (String(localized: "Grow the Cover"), String(localized: "to the Edges"),
                       String(localized: "Click the cover, then To Edges."))
        case .coverOpacity: (String(localized: "Let the Cover"), String(localized: "Fade Back"),
                           String(localized: "Drag Opacity down to 70 %."))
        case .titleAutoSize: (String(localized: "Now the Title:"), String(localized: "Fit Itself"),
                            String(localized: "Click the title, then turn on Auto size."))
        case .titleAutoLines: (String(localized: "Let It Take"), String(localized: "More Lines"),
                             String(localized: "Turn on Auto lines."))
        case .titleColour: (String(localized: "Give It"), String(localized: "the Cover's Colour"),
                          String(localized: "Under Colour, click Artwork."))
        case .titlePlace: (String(localized: "Fit the Title"), String(localized: "to the Outline"),
                         String(localized: "Drag it there, then drag its handles to the outline's size."))
        case .titleLargest: (String(localized: "Limit the Title"), String(localized: "to 15 pt"),
                           String(localized: "Drag Largest to 15 pt."))
        case .artistAutoSize: (String(localized: "Let the Artist"), String(localized: "Fit Itself"),
                             String(localized: "Click the artist, then turn on Auto size."))
        case .artistAutoLines: (String(localized: "Let It Take"), String(localized: "More Lines"),
                              String(localized: "Turn on Auto lines."))
        case .artistBold: (String(localized: "Make It"), String(localized: "Bold"),
                         String(localized: "Click B."))
        case .artistPlace: (String(localized: "Fit the Artist"), String(localized: "to the Outline"),
                          String(localized: "Drag it there, then drag its handles to the outline's size."))
        case .artistLargest: (String(localized: "Limit the Artist"), String(localized: "to 15 pt"),
                            String(localized: "Drag Largest to 15 pt."))
        case .progressColour: (String(localized: "Give the Line"), String(localized: "the Cover's Colour"),
                             String(localized: "Click the line, then Artwork under Progress."))
        case .playGlass: (String(localized: "Put Play"), String(localized: "on Glass"),
                        String(localized: "Click Play, then Glass."))
        case .previousGlass: (String(localized: "Now Previous"), String(localized: "on Glass"),
                            String(localized: "Click Previous, then Glass."))
        case .previousShape: (String(localized: "Make It"), String(localized: "a Capsule"),
                            String(localized: "Click Capsule."))
        case .previousPlace: (String(localized: "Fit It"), String(localized: "to the Outline"),
                            String(localized: "Drag it and its handles onto the outline."))
        case .nextGlass: (String(localized: "Now Next"), String(localized: "on Glass"),
                        String(localized: "Click Next, then Glass."))
        case .nextShape: (String(localized: "Make It"), String(localized: "a Capsule"),
                        String(localized: "Click Capsule."))
        case .nextPlace: (String(localized: "Fit It"), String(localized: "to the Outline"),
                        String(localized: "Drag it and its handles onto the outline."))
        case .closeNowPlaying: (String(localized: "Now Playing Is"), String(localized: "Done"),
                              String(localized: "Click Done."))
        case .customizeTimer: (String(localized: "Now"), String(localized: "the Timer"),
                             String(localized: "Click Customize on the Timer."))
        case .timerElements: (String(localized: "Choose"), String(localized: "What It Shows"),
                            String(localized: "Turn on Set seconds, turn off Unit name."))
        case .rulerPlace: (String(localized: "Make the Ruler"), String(localized: "Taller"),
                         String(localized: "Click the ruler, then drag it and its handles onto the outline."))
        case .timeSize: (String(localized: "Make the Time"), String(localized: "27 pt"),
                       String(localized: "Drag Size to 27 pt."))
        case .timeAlign: (String(localized: "Align It"), String(localized: "to the Right"),
                        String(localized: "Under Lines, click the right-aligned button."))
        case .timePlace: (String(localized: "Fit the Time"), String(localized: "to the Outline"),
                        String(localized: "Click the time, drag it there, then drag its handles to the outline's size."))
        case .timerGlass: (String(localized: "Put the Button"), String(localized: "on Glass"),
                         String(localized: "Click the play button, then Glass."))
        case .timerShape: (String(localized: "Make It"), String(localized: "a Capsule"),
                         String(localized: "Click Capsule."))
        case .timerColour: (String(localized: "Make It"), String(localized: "Orange"),
                          String(localized: "Under Background click Colour, type FF9230 under Hex, press Return."))
        case .timerPlace: (String(localized: "Move the Button"), String(localized: "Onto the Outline"),
                         String(localized: "Drag it there."))
        case .cancelGlass: (String(localized: "Now the ✕"), String(localized: "on Glass"),
                          String(localized: "Click ✕, then Glass."))
        case .cancelSize: (String(localized: "Make It"), String(localized: "Smaller"),
                         String(localized: "Under Background, drag Size to 80 %."))
        case .cancelSymbol: (String(localized: "Its Symbol"), String(localized: "a Little Bigger"),
                           String(localized: "In the panel under the editor, drag Size to 105 %."))
        case .cancelPlace: (String(localized: "Move It"), String(localized: "Onto the Outline"),
                          String(localized: "Drag ✕ there."))
        case .closeTimer: (String(localized: "The Timer Is"), String(localized: "Done"),
                         String(localized: "Click Done."))
        case .colourOne: (String(localized: "Or Colour"), String(localized: "Just One"),
                          String(localized: "For example, click \(Self.colourOneItem.title) above, then pick green: only \(Self.colourOneItem.title) turns green."))
        }
    }

    /// A second way on, beside doing what the step asks: a button under its headline.
    var skipTitle: String? {
        if self == .applyAllPages { return String(localized: "Skip This Step") }
        // On an outline by hand: it may look right before the numbers say so.
        return lookPart?.row == .place ? String(localized: "It Fits") : nil
    }

    /// Its headline in one line ("Make It Bigger"): what the pill names as the step to come.
    var title: String {
        let headline = headline
        return "\(headline.lead) \(headline.highlight)"
    }

    /// Done on Settings itself, not on a copy brought forward: Settings is dimmed but not blurred,
    /// and clicks go through round the part.
    var isHandsOn: Bool {
        customizes != nil || [.pickAll, .plate, .newPage, .resizeChart, .moveBattery,
         .openSize, .resizeIsland, .resizeWider, .applyAllPages, .resetSize, .openTopBar, .removeSiri, .shelfLast,
         .timeShown, .colourAll, .colourOne].contains(self)
    }

    /// Done on the stage's island itself (its part is the stage).
    var isOnStage: Bool { [.pickAll, .resizeChart, .moveBattery, .resizeIsland, .resizeWider].contains(self) }

    /// Its stage's island as it began, for the size it wants (a row more, a column more each side).
    var resizes: Bool { self == .resizeIsland || self == .resizeWider }

    /// Its headline inside its part, not over or under it: the stage in Size mode, tall, the
    /// island at its top and the desktop free under it.
    var headlineInside: Bool { resizes }

    /// The widget it changes in Customize.
    var customizes: IslandWidgetKind? {
        switch self {
        case .customizeNowPlaying, .coverFit, .coverOpacity, .titleAutoSize, .titleAutoLines, .titleColour, .titlePlace, .titleLargest,
             .artistAutoSize, .artistAutoLines, .artistBold, .artistPlace, .artistLargest, .progressColour, .playGlass, .previousGlass,
             .previousShape, .previousPlace, .nextGlass, .nextShape, .nextPlace, .closeNowPlaying: .nowPlaying
        case .customizeRecording, .recordingGlass, .recordingSize, .recordingSymbol, .recordingAutoSize, .recordingLines, .recordingSmallest, .recordingPlace, .closeRecording: .screenRecording
        case .customizeTimer, .timerElements, .rulerPlace, .timeSize, .timeAlign, .timePlace, .timerGlass, .timerShape,
             .timerColour, .timerPlace, .cancelGlass, .cancelSize, .cancelSymbol, .cancelPlace, .closeTimer: .timer
        default: nil
        }
    }

    /// Customize is what it asks for.
    var opensCustomize: Bool { self == .customizeNowPlaying || self == .customizeTimer || self == .customizeRecording }
    /// Customize's Done is what it asks for.
    var closesCustomize: Bool { self == .closeNowPlaying || self == .closeTimer || self == .closeRecording }
    /// Done inside Customize, which is open for it.
    var isInCustomize: Bool { customizes != nil && !opensCustomize }

    /// The part it sets in Customize, and the row of the panel beside the editor it is set in
    /// (`place`: in the editor itself, onto an outline): the part is ringed in the editor until it is
    /// picked, then the row.
    var lookPart: (part: ElementID, row: TourRow)? {
        switch self {
        case .coverFit: (.artwork, .fit)
        case .coverOpacity: (.artwork, .opacity)
        case .titleAutoSize: (.trackInfo, .autoSize)
        case .titleAutoLines: (.trackInfo, .autoLines)
        case .titleColour: (.trackInfo, .letterColour)
        case .titlePlace: (.trackInfo, .place)
        case .titleLargest: (.trackInfo, .largest)
        case .artistAutoSize: (.artist, .autoSize)
        case .artistAutoLines: (.artist, .autoLines)
        case .artistBold: (.artist, .bold)
        case .artistPlace: (.artist, .place)
        case .artistLargest: (.artist, .largest)
        case .progressColour: (.progress, .played)
        case .playGlass: (.playbackButtons, .material)
        case .previousGlass: (.previousButton, .material)
        case .previousShape: (.previousButton, .shape)
        case .previousPlace: (.previousButton, .place)
        case .nextGlass: (.nextButton, .material)
        case .nextShape: (.nextButton, .shape)
        case .nextPlace: (.nextButton, .place)
        case .rulerPlace: (.ruler, .place)
        case .timeSize: (.readout, .size)
        case .timeAlign: (.readout, .alignment)
        case .timePlace: (.readout, .place)
        case .timerGlass: (.timerActions, .material)
        case .timerShape: (.timerActions, .shape)
        case .timerColour: (.timerActions, .background)
        case .timerPlace: (.timerActions, .place)
        case .cancelGlass: (.timerCancel, .material)
        case .cancelSize: (.timerCancel, .background)
        case .cancelSymbol: (.timerCancel, .symbolSize)
        case .cancelPlace: (.timerCancel, .place)
        case .recordingGlass: (.controlButton, .material)
        case .recordingSize: (.controlButton, .background)
        case .recordingSymbol: (.controlButton, .symbolSize)
        case .recordingAutoSize: (.controlName, .autoSize)
        case .recordingLines: (.controlName, .lines)
        case .recordingSmallest: (.controlName, .smallest)
        case .recordingPlace: (.controlName, .place)
        default: nil
        }
    }

    /// The button `colourOne` colours alone: Battery, on a Mac without one Settings.
    static var colourOneItem: HeaderItem { BatteryAvailability.hasBattery ? .battery : .settings }

    /// The battery page's steps: its making, and its widgets'. Only on a Mac with a battery.
    static let batteryPage: [TourFocus] = [.newPage, .addBatteryChart, .resizeChart, .addDailyUsage, .addAppUsage,
                                           .usageEnergy, .addBatteryLevel, .moveBattery, .batteryParts, .timeShown,
                                           .addBatteryHealth]

    /// On the page the tour made (`newPage`), not on Home.
    var isOnNewPage: Bool { self != .newPage && Self.batteryPage.contains(self) }

    /// The widget elements it has switched, each to on or off (`elements`).
    struct Element: Sendable, Equatable {
        let kind: IslandWidgetKind
        let id: ElementID
        let on: Bool
    }

    /// Elements of a widget on Home switched in its settings, their tiles ringed where they are.
    var elements: [Element] {
        switch self {
        case .nowPlayingSeek: [Element(kind: .nowPlaying, id: .seekButtons, on: false)]
        case .batteryParts: [Element(kind: .battery, id: .batteryGlyph, on: false), Element(kind: .battery, id: .percentage, on: false),
                             Element(kind: .battery, id: .timeRemaining, on: true)]
        default: []
        }
    }

    /// Its parts ringed where they are, over the blur, not lifted larger: an elements step's tiles.
    var isRinged: Bool { !elements.isEmpty }

    /// How long a choice made on it shows before the tour goes on: on the island, time to see
    /// what the switch shows.
    var afterChoice: Duration {
        if self == .usageEnergy { return .seconds(3) }
        // Customize coming or going is what shows: no part left to wait over.
        return opensCustomize || closesCustomize ? .milliseconds(350) : SettingsTour.afterChoice
    }

    /// Every element the tour has switched on `kind`: the Add step puts the widget on Home with
    /// each the other way, for its step to switch.
    static func switched(on kind: IslandWidgetKind) -> [Element] { allCases.flatMap(\.elements).filter { $0.kind == kind } }

    /// The widget a step works on that an earlier step Added: put there first where the tour came
    /// to the step by its link.
    var needs: IslandWidgetKind? {
        switch self {
        case .resizeChart: .batteryChart
        case .usageEnergy: .appUsage
        case .moveBattery: .battery
        default: customizes ?? elements.first?.kind
        }
    }

    /// The widget an Add step puts on Home.
    var widgetKind: IslandWidgetKind? {
        switch self {
        case .addNowPlaying: .nowPlaying
        case .addTimer: .timer
        case .addRecording: .screenRecording
        case .addSystem: .systemStats
        case .addBatteryChart: .batteryChart
        case .addDailyUsage: .batteryUsage
        case .addAppUsage: .appUsage
        case .addBatteryLevel: .battery
        case .addBatteryHealth: .batteryHealth
        default: nil
        }
    }

    /// The step after it (`allCases` is the tour's order); nil: the tour ends.
    var next: TourFocus? {
        let all = Self.allCases
        return all.firstIndex(of: self).flatMap { all.indices.contains($0 + 1) ? all[$0 + 1] : nil }
    }
}

/// A row of Customize's panel beside the editor that a step of the tour rings (`TourFocus.lookPart`).
nonisolated enum TourRow: Hashable, Sendable {
    case fit, opacity, autoSize, autoLines, largest, lines, smallest, letterColour, bold, size, alignment, played, material, shape, background, symbolSize, place
}

/// The tour through Settings, a step at a time (`TourFocus`): a welcome over the screen, then on
/// Settings one part of a page brought forward — the rest blurred, the part a little larger, a
/// headline over it. A choice made there goes on to the next step (About's Take the Tour,
/// `notchisland://tour/<step>`, `tour/end`).
@Observable final class SettingsTour {
    /// The step shown; nil: none.
    var focus: TourFocus?
    /// A choice was made on the part: it takes no other while the tour waits to go on.
    var hasChosen: Bool { choice != nil }
    /// What was picked on the part ("Fade", "Standard"), shown until the tour goes on.
    var choice: String?
    /// How many widgets the Widgets page has picked with ⌘-click (`WidgetsSettingsPage`).
    var pickCount = 0
    /// The page made on `newPage`, its later steps' board; the user's pages before it, to tell it.
    var page: ExpandedPage?
    var pagesBefore: Set<ExpandedPage> = []
    /// The panel of the page shown as `resizeIsland` or `resizeWider` began: it wants one row more,
    /// or wider (outlined).
    var panelBefore: PanelSettings?

    /// How long a choice shows on the part before the tour goes on.
    nonisolated static let afterChoice: Duration = .milliseconds(1500)

    /// The tour as it is now. Until Dec 1 a user from before got it after an update, once per version
    /// (`versionKey` kept, still left out of saved settings); now it only starts from Settings ▸ About.
    /// The settings to put back after it.
    nonisolated static let version = 1
    nonisolated static let versionKey = "ni2.tour.version"
    nonisolated static let restoreKey = "ni2.tour.restore"
}
