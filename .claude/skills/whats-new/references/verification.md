# Release and verification

Choose checks according to the request. A review or skill-only edit does not require changing product files. A user-visible page change needs release-build evidence. A public release requires separate explicit authorization.

## Before commit, push or release

1. Read the actual staged or outgoing diff and check `ReleaseNotes.current` for newly observable behavior. Keep the notes cumulative for the pending release. Avoid rewriting unrelated changes already present in the working tree.
2. Keep the app’s actual version, notes and documentation consistent within the authorized scope. Read `Scripts/release-guard.py`. The current hook reads `CFBundleShortVersionString` in `Support/Info.plist`, the literal first argument of `static let current = ReleaseNotes(`, the README heading `## What's new in vX` and visible `Download NotchIsland vX` label. A release tag must match `vX`. Preserve the declaration shape the hook parses. Never bypass it.
3. For an authorized release write the longer README section and GitHub notes from the same verified changes. Put the most important user outcomes first, then the relevant topics. Use an extra sentence for context, where to find the option or what happens when it is off. Preserve older sections. Do not copy short in-app layout constraints or the “And many more…” placeholder into prose.
4. For a page-only edit leave the version, distribution links and published notes alone. If publishing is outside scope, keep any requested external notes as a draft. Do not take a version mismatch as approval to release, sign with another identity, change a download link, push to main or edit a live GitHub release.
5. The hook checks strings and reminds the agent. It cannot verify wording, visuals, privacy or whether important features were overlooked. A pass never replaces editorial review.

A read-only check can feed example input directly to the hook. This invokes no Git operation:

```sh
printf '%s\n' '{"tool_input":{"command":"git commit"}}' | CLAUDE_PROJECT_DIR="$PWD" Scripts/release-guard.py
```

Inspect the JSON decision. A denied operation can still produce exit code zero. Report any real mismatch and correct it only within scope.

## Run the page

Read the local build and test scripts. Use the repository root, an isolated temporary directory for verification captures, and the intended app bundle. Keep secrets and private screens out of logs and deliverables. Check the build script’s optional external uploads and avoid sending artifacts outside authorized scope. Avoid overlapping builds that write the same bundle. Never stop another worker’s build to speed up your own.

```sh
Scripts/test.sh --filter ReleaseNotesTests
CONFIG=release Scripts/run.sh
app="$PWD/build/NotchIsland.app"
open -a "$app" 'notchisland://whatsnew'
```

Confirm the running app is the expected build. A bare URL can open an older installed copy. Use the actual populated sections from `ReleaseNotes.current.sections`. Visit the page through More Details and Back as a real user, then target individual sections as needed.

```sh
open -a "$app" 'notchisland://whatsnew/details?topic=new'
open -a "$app" 'notchisland://whatsnew/details?topic=performance'
open -a "$app" 'notchisland://whatsnew/details?topic=fixed'
open -a "$app" 'notchisland://whatsnew/details?topic=known'
```

Open one at a time and inspect it before moving on. The window height changes by topic. Derive a suitable capture rectangle from the running display. An old hardcoded crop can hide a clipped last row. Inspect the full page at normal size and compare with the relevant reference images. For a review of a single edit, check nearby unaffected content for regressions.

### Compare what the reader actually sees

For a complete release, apply the [first-screen review](highlights.md) before checking the tabs. Then compare each visible page with its own example. A picture is a guide to hierarchy, not a byte-for-byte target. The fixtures live in this skill only.

| Screen | Check first | Reject the draft if |
| --- | --- | --- |
| [Highlights](0.9.4-highlights.png) | Main outcome, two supporting outcomes, center sentence, seven distinct captions | The feature that defines the release is missing, tiny or hidden behind More Details |
| [Alternate frames](0.9.4-swipe.png) | First, active, resting and reset states of every moving tile | A required example never appears, a reset moves the layout, or the motion implies a behavior the app lacks |
| [Features](0.9.4-features.png) | Read each row as a group of related actions | A user cannot tell how to use the main change or find its settings |
| [Performance](0.9.4-performance.png) | Conditions, comparison and user-visible result | The claim exceeds the measurements or an isolated change becomes a global promise |
| [Fixes](0.9.4-fixed.png) | Original symptom, corrected behavior and most helpful ordering | A reader cannot recognize what was fixed |
| [Good to Know](0.9.4-known.png) | Exceptions, changed commands and what still works | A limitation is buried, obsolete or presented without an available alternative |

For release work also compare the README and any authorized draft GitHub notes to the actual in-app page. Start with the same most important outcomes. Include additional context that could not fit in the compact captions. Keep exact names, optional behavior, baselines and caveats consistent.

## Acceptance checks

- **First glance.** The centered title, version, summary and More Details read as a single group. Done is reachable. The largest three visuals show the most important outcomes. All seven titles and captions make sense. No author attribution is visible.
- **Pictures.** The subject reads at final size. A 2× source viewed enlarged can conceal a tiny label. Check both the collapsed and expanded frame. No empty image, unintended placeholder, off-center crop, clipped glow, missing glyph, unfamiliar unlabelled number or duplicate decorative scene.
- **Motion.** Watch a full loop, including the last-to-first reset. Capture early, middle and late states. Derive the observation time from the actual sequence. For example, the five 0.9.4 banners held for 2.8 seconds each require at least 14 seconds plus a margin. Check the named examples are visually distinct. A single screenshot cannot validate a loop.
- **Interaction.** Try each sandboxed control at the minimum, default and maximum. Watch every linked picture change. Confirm the real setting stays unchanged, and the demo stops on dismissal. Check reopening, Reduce Motion and hidden-panel behavior where available. Never change real system settings to test a demo.
- **Typography.** Read every word in the actual panel. No ellipses, cut descenders, accidental line wraps, orphaned units, excessive shrinking or overlapping control labels. Check long titles and narrow columns. The version and target setting names match the build.
- **Glass.** Inspect the highlights and each populated details page on Clear and Fade. Use a clean and a visually busy safe background. Preserve transparency, material and local glow. Use temporary launch overrides as supported by the current app, for example `-ni2.glassStyle fade` or `-ni2.glassStyle smoked`. Verify they took effect and relaunch normally afterward. Avoid persistent preference writes.
- **Navigation.** Test More Details, Back, Done and opening from Settings. With two or more populated sections, test the section picker. With one section, confirm the picker is hidden. Check full, even rows, size transitions and no scrolling. Empty sections must stay absent.
- **Regression.** Run `Scripts/test.sh` including the separate widget snapshot process. Inspect actual results, not just the final build line. Compare failures with a pre-change baseline when available. Run `git diff --check` for edited files, check untracked assets and verify bundle resources and signing. Keep unrelated work intact.
- **Scope.** Verify no changes to ordinary Settings, volume, system behavior, release version, shared layout or publishing state were introduced by the page. Return the app to its normal configuration.

If a check fails, fix the cause and repeat the affected check. If a check cannot run, report the exact limitation. State what was actually observed, which tests passed or failed, and whether a failure was present before, unknown or introduced. Do not infer success from a mock-up, compiler output or an image that shows only one state.
