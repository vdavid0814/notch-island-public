---
name: whats-new
description: >-
  Plan, write, illustrate and verify NotchIsland’s in-app What’s New page, ReleaseNotes.current,
  README release sections and GitHub release notes. Required before every git commit, git push,
  version change and gh release create, including small changes. Also use for What’s New copy,
  pictures, motion and review requests in English or Hungarian (újdonságok, kiadás, verzióváltás).
---

# NotchIsland What’s New

Build on the **approved final 0.9.4 page**. A reader should see the main change in motion, understand what they can do and know where to try it in a few seconds. Keep the title in the center. A request to change emphasis or sizing means improving the content and scale within the existing composition.

## Choose the scope first

- **Advice, wording or mock review only** — give the requested alternatives. If the user says “ne módosíts kódot”, leave files untouched.
- **Targeted edit** — change just the requested tile, copy, visual or page. Preserve the surrounding release work, navigation, version and unrelated user changes. A feature removed from highlights may still belong in More Details.
- **Full new page** — follow the workflow below. For each new release, replace stale content with verified changes. Reuse the page components and make release-specific visuals where needed.
- **Every commit or push** — read this skill and check the actual outgoing changes, including staged changes. Include newly user-visible behavior in the current notes per the project rules. Internal-only work needs no filler, automatic version bump or visual redesign. If there is no product change, check consistency and continue the requested operation.
- **Version or release work** — also follow [Release and verification](references/verification.md). Writing a page does not authorize committing, publishing, sending files, updating a live release or changing a download link. Respect the exact authorization for that release.

Read the repository’s `AGENTS.md` before acting. Paths in commands are from the repository root. Read the supporting files relative to this skill’s directory. Use the user’s language for updates and plain American English for in-app copy unless requested otherwise.

## 1. Establish what really changed

1. Read `Sources/NotchIslandKit/System/ReleaseNotes.swift` and the current README section. Check `Support/Info.plist` for the running version. Identify the last **shipped** version using release history, version commits and tags. A local tag can be several versions behind.
2. For a new page inspect the relevant commit bodies, working tree, index, new files, `DECISIONS.md` and user-facing changes in Settings and Views. Inspect only relevant, safe paths. Never dump a whole dirty tree that could contain secrets.
3. Check each shortlisted change against current code, the actual control label, tests or a live demonstration. Read the newest correction to a decision. For example, an early shelf design used Space, but the shipped preview opens with a click. Verify defaults, gesture, switch direction, required permissions, exceptions and what happens on exit.
4. Distinguish new capabilities, changes to existing behavior, fixes, measured improvements and limitations. A new picture in Settings is evidence of a change only when the behavior actually changed.
5. For performance claims use the measured build, unit, baseline and conditions in `docs/ENERGY-LOG.md` or verified release measurements. A slider value can come from its implementation. A stronger tint does not establish color accuracy. A smoother launch does not prove zero dropped frames.

Useful starting commands, scoped to the task:

```sh
git status --short -- Sources Tests README.md DECISIONS.md Support/Info.plist
git log -8 --format='%h %s' -- Support/Info.plist
git diff --stat -- Sources Tests
git diff --cached --stat -- Sources Tests
plutil -extract CFBundleShortVersionString raw Support/Info.plist
```

Once the base is verified, use `git log --format='%h %s%n%b' "$base"..HEAD -- Sources Tests DECISIONS.md` and `git diff --stat "$base" -- Sources`. Include relevant untracked sources separately. Do not equate lines changed with importance.

## 2. Design the first screen first

**This is the most important part of a new release.** Before writing Swift, open the [approved first screen](references/0.9.4-highlights.png) with an image viewer and read [First-screen direction](references/highlights.md). Apply it to every full page or redesign. For a single-card request, use the relevant slot rules and leave the other six alone.

1. Rank the verified outcomes in the reader’s language. Pick the strongest three **before** choosing visual assets. Put them above the center and at upper left and upper right (slots 2, 0, 5). Give the lead the wide demo unless the shape would hide the product. A narrow, tall main feature can lead from a side. Explain the tradeoff to yourself.
2. Write the center sentence from those outcomes. A related feature and its customization can share one phrase. Put the next two substantial changes on the lower sides (1, 6), then two clear, compact ideas beneath the title (3, 4). Challenge the weakest tile with the strongest omitted change. Do not rank by implementation effort, file count, recency or availability of a ready-made icon.
3. For each of the seven, pair a title and caption with a specific picture, gesture or sequence. Decide what someone sees *before*, *during* and *after* the action, which detail tab explains it, and how the first frame works without motion. Do this internally unless the user asks for a plan. Revisit the top three after seeing the rendered page.
4. Read [Writing and all four detail tabs](references/editorial.md) for copy and topic selection. A specific claim needs evidence. Keep unverified gains out. Avoid padding the grid with trivia. A full highlights page has seven tiles. The model also supports an explicitly intended details-only release. Never silently remove highlights from a requested page.

## 3. Preserve the composition

Use [Visuals, motion and sizing](references/visuals.md) for all picture, layout and interaction work. Inspect `Sources/NotchIslandKit/Views/Expanded/WhatsNewHighlights.swift`, `WhatsNewPage.swift` and the shared `AppInfoPage.swift` before changing the implementation.

The array has a spatial order. **The main story goes in slot 2**, even when it ranks first.

```text
┌─────────────────┬───────────────────────────────────┬─────────────────┐
│ 0  large left   │ 2  wide demo  ·  title + caption  │ 5  large right  │
│                 ├───────────────────────────────────┤                 │
│                 │        NotchIsland version        │                 │
├─────────────────┤             What's New            ├─────────────────┤
│ 1  lower left   │          two-line summary         │ 6  lower right  │
│                 │             More Details          │                 │
│                 ├─────────────────┬─────────────────┤                 │
│                 │ 3  compact      │ 4  compact      │                 │
└─────────────────┴─────────────────┴─────────────────┴─────────────────┘
```

Keep the gradient title, version capsule, summary, blue More Details button, top-right Done button, symmetrical spacing, translucent material and colored glow. No title bar redesign, top-level scrolling, eighth tile, visible author credit, model name, watermark or logo. Preserve an existing attribution in a source comment only. Never assign new work to a previous author.

## 4. Write and implement

- Write the center summary, seven title–picture–caption combinations and details as one set. Each caption adds a concrete action, consequence or condition. The picture contributes information beyond the words. A reader should understand each tile without opening the details.
- In `ReleaseNotes.current` use the actual `Highlight(title:visual:caption:)` initializer and localized text. Confirm each `visual` case renders the matching scene. Replace old artwork when the story changes. An app gallery icon row is wrong for a demonstration of banner animations.
- Use the existing `InfoCardGrid`, `InfoPageShell`, `InfoStat` and section model. Respect the full-row rules in [the editorial guide](references/editorial.md). Preserve Back, Done, tab selection, opening from Settings and size transitions.
- Keep changes local. A release’s photos and demos belong to What’s New. Do not change global blur, glow, preferences, real device state or other app behavior to make an illustration work.

## 5. Verify before finishing

Follow [Release and verification](references/verification.md) for the applicable scope. For UI work, build and run the release. Compare the first screen to its reference at actual size, watch the motion through a full cycle, test every live demonstration and inspect **each populated tab** against its matching reference. Compare with the reference images at normal size. Fix problems and retake the affected screenshots. Passing tests alone cannot establish readability.

Report what changed, where it is visible, the checks performed, and any unverified behavior or test failures. Link a safe screenshot when useful. Say explicitly if the app could not be run. Never describe a draft or local build as published.
