# Choosing and writing the cards

Use the approved [highlights](0.9.4-highlights.png) and [Features](0.9.4-features.png) as a standard for clarity and hierarchy. Teach the new release’s own behavior. Avoid recycling a headline or animation simply because a Swift case already exists.

## Decide what deserves attention

Start with the moments a person encounters during a day. What happens when they open the island, change a song, adjust a setting, drop a file or switch pages? What can they now accomplish without leaving the island? What stopped interrupting them?

Compare candidates in this order.

1. **User priority.** A requested emphasis beats an inferred ranking. “Amúgy jó minden” means preserve the surrounding design. “Méretezés és kiemelések” means the important items need more visual weight in their existing slots. “Csak a szövegekre” limits the work to copy.
2. **Impact.** Prefer a new task, a major change to a familiar interaction, or a broad improvement over a small cosmetic correction. Consider frequency and how much effort or confusion disappears.
3. **Clarity.** Describe an observable difference in one short sentence. If the best description is “improved experience”, investigate the code further.
4. **Value of the picture.** Reserve the wide space for a change that needs width, time or two states. A compact comparison or several examples can explain a wide-reaching change in a small tile.
5. **Coverage.** Check whether a different subject would teach more. Group the same behavior across multiple apps or controls. Separate a feature from its customization if the second card lets someone try or discover something meaningful.

### Worked example from 0.9.4

| Slot | Reader takeaway | What makes the illustration informative |
| --- | --- | --- |
| 0 | A click previews a shelf file, a double-click opens it | The cursor points to a file and its preview unfolds below the file strip |
| 1 | A two-finger swipe moves the page and can spring back | A hand moves between recognizable Home and Shelf destinations |
| 2 | Widgets expand and retreat with the island | The app’s real opening preview plays alongside an explanation |
| 3 | The motion also applies to daily controls and banners | Brightness and volume appear first, followed by AirPods, music and charging |
| 4 | The main Settings action is visually distinct | Native glass buttons include one prominent action |
| 5 | The user can tune the bounce | A local slider changes the adjacent opening preview and the spring curve |
| 6 | Volume and brightness controls dismiss automatically | A real control and a timer cue explain when the card goes away |

The battery glyph changed, but a large battery picture only advertised a familiar icon. Its behavior belongs under Fixes. The Spotlight gallery’s smoother first opening belongs under Performance. Both facts remain discoverable. Slots 2, 3 and 5 answer different questions: what moves, where else it happens, and how to change it. Slot 6 explains dismissal rather than another animation.

If the next release centers on one feature, map the workflow: the new outcome, how to start, what can change, a second useful action, then the limits. If it centers on fixes, lead with a concrete interruption removed. For a performance release, let a trustworthy before-and-after comparison earn prominent space. Avoid seven pictures of the same state.

## Write for a glance

Use everyday American English, sentence case and active verbs. Use the actual UI labels and capitalization. Keep the same noun throughout for the same object. Avoid slogans, build jargon, exaggeration and unexplained technical terms. Mention the app name when two apps are involved. A switch, notification, card, menu or slider needs a specific owner or object.

| Surface | Job | Starting target |
| --- | --- | --- |
| Center summary | Name the two or three biggest changes in one sentence | About 12–18 words, two rendered lines maximum |
| Highlight title | Name a new action or a visible difference | Usually 2–5 words. One line except the wide tile |
| Side caption | Explain the trigger, result or distinction | About 9–15 words, up to three lines |
| Wide caption | Explain what to watch in the demonstration | About 12–18 words, up to five lines beside the picture |
| Compact caption | Identify the control or consequence in a glance | About 6–10 words, up to two lines |
| More Details | Give an action and the result, location, exception or default | One or two sentences, generally 15–25 words |
| README and authorized GitHub notes | Explain the same change in context | Usually two sentences per substantive point |

These are editing targets. The actual rendered lines decide fit. Read the title and caption together. Remove repeated opening phrases such as “You can now” when the verb alone works. Keep a necessary “can”, “only”, “when” or “if”. Do not turn optional behavior into a guarantee for everyone.

### Example rewrites

| Ambiguous | Better title | Caption that explains the change |
| --- | --- | --- |
| Opens like iPhone | New opening animation | Widgets grow with the island as it opens and fold back into the notch as it closes. |
| New Bounce slider | Adjust the bounce | Drag to preview the opening. Set your bounce in Settings → General. |
| Shelf preview on click | Preview files on the shelf | Click a file to preview it on the island. Double-click to open it in its app. |
| Song shown once | No duplicate notifications | Hide Apple Music’s song notification while the island shows the new track. |
| Browsers optional | Choose browser notifications | Choose whether the island shows new song and video titles from your browser. |
| Music’s setting kept | Restore Apple Music alerts | Turn off New Track to restore your previous notification setting. |
| Darker black | Stronger dark tints | In Clear mode, black tint opacity increased from 30% to 60%. |

Use only examples supported by the version being described. “New animations all around” works because the caption names volume and brightness and the picture demonstrates several real cases. Alone, “New animations” leaves the reader guessing.

**Bad card test.** Hide the picture. Can you name the actual feature and what changed? Hide the caption. Can you tell why that picture is on the card? Read this one tile without its neighbors. Does “it” still have exactly one meaning? If any answer is no, change the text or the picture.

### Give each length a job

For the shelf, the summary can say “Preview files on the shelf.” The highlight explains click versus double-click. The detail can add “Click another file to switch previews.” Good to Know explains how Esc depends on Accessibility access. The longer release note can combine these and mention the Close button. Avoid pasting the same sentence into every surface.

For a reversible setting, state what is temporarily changed, when it is restored and who owns it. A previous value may have been off. An arrow from Off to On alone would imply a false guarantee. For a number, show the metric, units, direction and comparable baseline. “60%” without a label could mean transparency, opacity, brightness or a speed gain.

## Organize More Details

Read `ReleaseNotes.sections`, `columns(_:)`, `rows(_:)`, `cardCount(_:)` and `InfoCardGrid` before choosing counts. In the approved implementation:

Open each matching reference when working on a tab. Match the density and reading order. Counts in the pictures describe this release only.

### [Features](0.9.4-features.png) — what can I do?

Write the main user action first. Follow it with the most valuable next action, then a shortcut, option or way to recover. Each row should have a theme that a reader could name. Each card should also stand alone because people scan across the grid in different orders.

The reference uses three rows of three. Row one goes from opening a shelf preview to copying a subject to navigating a full shelf. Row two explains how opening looks, where to adjust it and how to move between pages. Row three covers controls, tactile steps and button styling. The first screen demonstrates the gesture. Features tells the reader how to perform it again. Add one useful fact beyond the highlight, such as a menu path, a condition or what the next click does.

### [Performance](0.9.4-performance.png) — when will I notice a difference?

Name the exact wait, hitch, battery cost or resource use. Distinguish the first opening from subsequent use, and one affected action from the whole app. Put the reader’s experience first and add the cause only when it clarifies the result. “Open the island right after launch” identifies a moment. “Faster everywhere” does not.

The reference pairs Spotlight and opening on launch, then typing responsiveness and transitions. With no trustworthy numbers, use ordinary qualitative cards only for verified observations. If a number is supplied, inspect its source, units, hardware and comparison. Use three measured `Stat` cards only when all three are relevant and verified. With stats, use three or six regular items underneath for six or nine total. Never invent a third metric. One strong number can be a regular card with its baseline.

### [Fixes](0.9.4-fixed.png) — what stopped going wrong?

Lead with the most disruptive symptom. Describe where the issue appeared and what happens now. Reproduce the problem or confirm the change from evidence before calling it fixed. Keep details like a particular power state if they explain why the issue mattered. The reference puts the battery glyph here because the important detail is the bolt remaining visible at a charge limit. It would take too much room on the first screen for that small a change.

“Switches show their state immediately” works because the body says they used to look inactive until the first click. “Fixed UI bugs” does not let a reader recognize their issue. Avoid blaming users, repeating internal ticket names or advertising the same fix again as a feature.

### [Good to Know](0.9.4-known.png) — what might surprise me?

Prioritize changed behavior, lost commands, prerequisites and reliable alternatives. Name the affected command and give the escape route first. If permissions are involved, say exactly which action needs access and what still works without it. Keep genuinely current caveats only.

The reference groups shelf actions and changes in its first row. The second row covers how long controls stay open, what Bounce affects and the macOS volume exception. “Click Close on the shelf. With Accessibility access, you can also press Esc while the pointer is over the island.” gives a usable route even if permission is denied. Avoid a vague warning like “Esc needs access” with no fallback.

### Across the four tabs

For every main highlight, locate the supporting detail. For every repeated subject, identify the additional fact on each surface. A demonstration of a temporary setting, its permanent location and the limit of that setting can all deserve space. Three copies of the same headline and sentence do not. If the action changes, update the affected screenshot, captions, detail cards and any in-scope release copy together.

Ordinary full grids are 4 (2×2), 6 (3×2), 8 (4×2), 9 (3×3), 12 (4×3), or 16 (4×4). Sixteen means fifteen real cards and `ReleaseNotes.manyMore` last. Never use that filler elsewhere. Rows normally measure 160 pt. Four-row layouts use 132 pt. Titles must stay on one line. Start around 26 characters in three columns and 20 in four. For the shortest cards aim for at most three short body lines, roughly 65 characters. Use a unique title per section for identity, a meaningful SF Symbol and a consistent tint. Reuse an existing info-page feature’s symbol and tint when appropriate.

If five items compete, check whether two describe the same task and can become one clear card, or whether a sixth verified action deserves its own card. Preserve essential caveats. Leave an empty topic out. When facts cannot fill a section, fold relevant details into related cards without misclassifying them. Never invent filler, weaken tests, add empty cells or force scrolling.

### When a topic has only one or two facts

Check the whole release, including changes buried in commit bodies, before deciding a topic is too small. If the remaining item explains another card, keep it with that action. A smoother first search belongs with finding files when it is the same verified interaction. A battery glyph adjustment unrelated to search does not. Keep isolated minor items in the longer authorized release notes or the draft for the next release review. Mention any material omission in the handoff. Never lose a permission requirement, removed feature or other significant caveat just because a tab is short. Put it with the affected action, replacing a lower-priority sentence if necessary.

If the user explicitly requires every item in-app and the existing grid cannot represent the facts honestly, flag the exact conflict. Preserve the approved layout until the user chooses a different scope. The four-item minimum applies to a populated topic, not to every kind of change in every release.
