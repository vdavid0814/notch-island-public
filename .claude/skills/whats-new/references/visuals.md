# Visuals, motion and sizing

Open [0.9.4-highlights.png](0.9.4-highlights.png) alongside the current Swift implementation. It shows the final approved arrangement over a clean desktop. This file is a visual reference for the agent. Do not ship it as an app asset or put a screenshot of What’s New inside What’s New.

## Protect the geometry

The page is a **centered composition of seven glass tiles**. Keep the four-column structure in `WhatsNewHighlights.bento(in:)`. Use a wide tile for the main demonstration with the image on its left and centered explanation on its right. On every other tile center the image above its title and caption. Keep the compact pair below the center, two cards down each side and Done at top right. Preserve the controls, focus, navigation and animation of the original page.

The 0.9.4 values below are checkpoints for visual comparison. Use the existing formulas so the page adapts to the available size.

| Element | Approved implementation |
| --- | --- |
| Columns | Gap from `InfoRow.spacing` (12 pt). One column is (available width − 3 gaps) / 4. Middle is two columns plus a gap |
| Side stacks | Upper tile gets 55% of the height remaining after one gap. Lower tile gets the remainder |
| Middle | Wide tile 33% of height, bottom pair 28%, centered title group takes the remainder after two gaps |
| Center | Version in capsule, 42 pt bold What’s New with cyan–blue–purple gradient on New, 14.5 pt two-line summary, blue glass More Details |
| Wide tile | 14 pt horizontal gap, 162 pt text column, 18 pt bold title up to two lines, 13.5 pt caption up to five |
| Other tiles | 7 pt picture-to-text spacing, 15.5 pt bold title on one line, 12.5 pt caption up to three lines on the sides or two in the bottom pair |
| Finish | 12 pt horizontal inset, 10 pt vertical on compact tiles and 12 elsewhere, 20 pt continuous corners, balanced gutters |

“Make it larger” usually means make the subject easier to see. First trim wasted wallpaper, switch to a better frame, remove redundant labels or move the story to a more suitable slot. Preserve the notch, controls, cursor target and result. Recheck the widest state of an animation. Shorten text before shrinking fonts. Never trade away the center, overlap neighboring cards or enlarge a trivial icon solely to fill space.

Use the existing translucent `.infoTileBackground`, bottom shading, restrained text shadows, and page-local contrast treatment in `WhatsNewContent`. Preserve the reader’s glass style and tint. The desktop should remain visible. Add a soft shadow in the subject’s color under the image, typically opacity 0.4–0.6 and radius 10–16 pt. Use a stronger glow for the active state only. Keep edges clean, avoid clipping shadows, and keep glow away from body copy. Check both Clear and Fade against a busy background. Avoid altering the material shared by the rest of the app.

## Match the illustration to the behavior

| Story | Show | Avoid |
| --- | --- | --- |
| A feature opens, collapses or moves | A short repeatable demonstration with the action and final state visible | A still icon with a motion-themed title |
| Click, drag or gesture | Target, pointer or hand cue, resulting state and enough time to read it | A floating hand with no destination |
| New option | Real setting name, selected state and visible consequence | A detached switch marked On |
| Before and after | Same content, scale, background and crop, with both states labeled | Two unrelated pictures or an unexplained percentage |
| Several affected surfaces | A sequence of distinct real examples, most useful first | The same screenshot in several tiles |
| Faster or lighter behavior | Measured comparison with units, baseline and direction, or a specific qualitative result | Estimated numbers or a speedometer with no metric |
| Change spanning two apps | Display app ownership and show which item is suppressed or restored | Two anonymous notifications and a slash |

For an album-color change, show several generated demo covers with matching title colors using `ArtworkDecoder.averageColorNow(…)?.accent`. A generic album cover alone says nothing about color matching. For dark tints, compare the same wallpaper and real tint values. Source the backdrop from `DesktopBackdrop(style: .systemLight, detail: .swatch)` or its dark counterpart. For button styling, use the app’s actual buttons with one highlighted primary action.

## Build the smallest useful scene

1. Read `ReleaseNotes.Highlight.Visual`, `HighlightVisual` and the existing per-release scenes. Reuse an accurate scene or add a clearly named enum case and local SwiftUI view. Match the initializer to the code on disk. A typical entry is:

   ```swift
   Highlight(title: String(localized: "Preview files on the shelf"),
             visual: .island(.shelfPreview),
             caption: String(localized: "Click a file to preview it on the island. Double-click to open it in its app."))
   ```

2. Use real app photographs for the island, the existing production preview for an interaction, real native controls for settings, and system icons for named apps. No drawn island substitutes. `NSWorkspace.shared.urlForApplication(withBundleIdentifier:)` and `icon(forFile:)` respect the user’s icon style, including monochrome. Avoid relying on optional apps being installed. Use a meaningful fallback or skip absent assets safely. Avoid unofficial logos.
3. Scale from the actual available picture area. A fixed-size diagram can scale as a unit using the smaller width or height ratio. Preserve aspect ratio. Fit real content before adjusting crop. For a bare island photograph preserve the square top and rounded bottom. A desktop photograph uses a softly rounded rectangular frame.
4. Existing `.bars` and `.gauge` suit measurements. `.flow`, `.orbit`, `.iconStyles` and `.bubbles` suit genuine relationships or style variants. Use icons when they carry meaning, not as the default picture for every subject. Prefer a real control, real result or working demo whenever it conveys more.
5. Decorative controls must not consume clicks, take focus or appear to VoiceOver as actionable. Use `.allowsHitTesting(false)` and appropriate accessibility hiding on the illustration only. Keep the textual explanation accessible. Provide an accessible label and understandable value for each real interaction. Keep Done, Back and More Details operable.

## Treat motion as an explanation

When the change is about timing or interaction, demonstrate it in motion. A good sequence establishes the starting state, shows one action, holds a useful result, then resets quietly. Lead with the most informative example. Avoid a blank tile on entry, an endless rapid carousel or unrelated motion competing for attention.

Examples in `Views/Expanded/WhatsNewHighlights.swift` from the approved release:

- **Opening** uses `GrowthPicture` from Settings with photographed content and production animation parameters. The panel and widgets unfold together. Keep the open state legible and show how it closes.
- **Bounce** connects `StepSlider`, a graph from `Motion.notchOpenSpring` and the opening picture through one local `@State` value. The user can try it without changing their preference. Label the actual Settings destination. Use the same physics as the feature. Never invent a more dramatic curve.
- **ShelfDemo** reveals an actual file preview below the file strip. Its pointer marks the file. The result holds for about 4.5 seconds and the collapsed state for about 0.9 seconds. This is a demonstration of a result, not live access to the reader’s files.
- **SwipeDemo** uses the real Home and Shelf symbols. The hand moves opposite the changing selection with `PageSlide.Swipe` timing. The caption explains how to stop short.
- **BannerDemo** cycles through brightness, volume, AirPods, music and charging captures approximately every 2.8 seconds. These are illustrated transitions between photographs. If exact timing or shape is the subject, use the production animation or a real recording. Never claim that a staged sequence measures live behavior.

A looping in-app illustration can satisfy a request for a video-like demonstration. If the user specifically asks for recorded footage, capture actual behavior and verify playback. Keep clips silent, small, local, and free of private desktop content. Do not introduce a player dependency just to animate an existing SwiftUI control.

Use the app’s motion constants, issue animation work only when something changes, and use cancellable waits between states. Follow `isIslandPanelHidden` and `accessibilityReduceMotion`. A cached, hidden page may still exist in memory. Stop tasks while hidden, cancel on disappearance, and give Reduce Motion a complete informative still. Avoid display-link polling for a static hold, duplicate timers after reopening, or reducing FPS to save power. Preload or cache small images outside per-frame drawing. Keep preview state local and harmless. Do not save preferences, change the real volume, post notifications or touch user files from a demonstration.

## Capture real assets safely

- Prefer an accurate existing capture from `Support/SettingsPictures`. Check the image before choosing it. For new scenes use a running release build and the exact demo paths supported by `App/AppCommand.swift` and `App/DemoDirector.swift`. Confirm the URL’s side effects and restore any temporary demo state.
- Read `Scripts/settings-pictures.sh` before using it. A full retake can replace much more than What’s New. For a single new resource, use a targeted demo and a temporary capture. Never refresh the entire Settings library as a side effect.
- For level demos use the supported `NI_DEMO_LEVELS=1` process environment and demo routes. Verify the switch reached the intended PID without printing the rest of its environment. Do not use hardware keys or write real levels.
- `demo/picture?desktop=system&style=smoked&activity=volumeBanner` places the volume demo over the bundled desktop. The stored name `smoked` means Clear in this build. A subsequent `demo/brightness?level=0.82` can display the brightness example. Confirm the result visually and always end the picture scene with `demo/picture?on=0`, including on failure. Restore the original app launch configuration afterward.
- Compute the region from the display and current demo geometry. Capture the precise region with `screencapture -x -R "$x,$y,$width,$height" "$work/shot.png"`. Use an appropriate Retina source, then match the adjacent asset format. Inspect corners and the transparent background for a real track, personal filename, browser tab, clock, notification, account or unrelated screen. Retake anything unsafe. Keep QA screenshots out of shipped resources.
- Put only approved new app assets in `Support/SettingsPictures/WhatsNew/`. Use stable, descriptive filenames and load via `Bundle.main.url(forResource:withExtension:subdirectory:)` with `SettingsPictures/WhatsNew`. Confirm packaging in the built app. On macOS copying the new shot with `cp -X` avoids attaching Finder metadata that can break signing. Do not strip attributes from the whole project or weaken signing checks.
