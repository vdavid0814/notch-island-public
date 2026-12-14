# Directing the seven highlights

This is the primary design brief for a full release. Read it before choosing the seven stories. Use the existing canvas, center, materials and navigation. The release determines the subjects and pictures.

## What to preserve from the approved screen

View these three **real frames** from 0.9.4 in order. Compare them at the same size. They are checkpoints, not a video or a timing specification.

1. [The reveal](0.9.4-highlights.png) shows an expanded shelf preview, open widgets, the 80% curve, the active Home page and brightness.
2. [The pause](0.9.4-rest.png) shows the notch at rest while the picture’s own title and caption still explain the motion. The tile never collapses or shifts the center.
3. [A different state](0.9.4-swipe.png) shows a new page selected, the hand on the opposite side and a volume banner instead of brightness. No label moves to make space.

Preserve the visual hierarchy, generous sizing, legible captions and relationship between cause and result. An older screenshot may show “Smoother app gallery” and an author line. The final choice was a wider-reaching animation story and no visible credit. Treat a screenshot supplied for layout as a visual reference. Follow the user’s latest explicit decisions on content.

## Choose the lead before arranging the grid

Finish this sentence in ordinary language: “After this update I can ___, and when I ___ I’ll notice ___.” If the best answer is a list of nouns or components, go back to the product. Ask which one difference the user would want someone to remember tomorrow.

Make a short comparison of plausible leads. For each, consider the action that changed, how often it happens, how much friction disappears, who benefits and what a picture could actually prove. An explicit request for a lead wins. Otherwise prefer the newly possible task or most consequential everyday change. Rare but serious problems can outweigh frequency. The effort of drawing a demo is never a reason to demote a major feature.

**Elimination test.** Hide the three top tiles. If the remaining four communicate the actual release better, reorder. If a reader sees the top three only, they should be able to describe the point of the release. If a tiny polish item survives just because it has a beautiful icon, move it to details and tell the more important story. When two release themes are genuinely comparable, use the upper sides to give both room.

## Direct each slot

Fill the slots in the order below. Encode them in array order 0 through 6 afterward. Use the [sizing guide](visuals.md) for exact geometry. The suggested media are choices, not a fixed sequence of effects.

| Priority and slot | Question this card answers | Composition at the reference size | Failure to catch |
| --- | --- | --- | --- |
| Lead · 2, wide above title | What is the signature change? | Roughly 443 × 166 pt. Show the strongest action on the left. Explain its visible result on the right. Use the width for a transformation, sequence or a measured comparison. | A row of generic buttons takes the largest space while the main feature is tiny. |
| Major · 0, upper left | What can I do now? | Roughly 215 × 271 pt. A large demonstration with a recognizable trigger and result. A file and its preview, a query and its results, or a control and the changed object should be visible together when possible. | A small distant screen with most pixels spent on wallpaper. |
| Major · 5, upper right | What else matters, or what can I control? | Same generous height. Use the other major outcome or a real control with a visually linked result. Explain how to try it here and where the permanent option lives. | A fake working switch, a curve with no subject, or a second image teaching exactly what slot 2 teaches. |
| Supporting · 1, lower left | How does an everyday action work differently? | Roughly 215 × 222 pt. Show a gesture, a short sequence or a comparison. Give an arrow a clear origin and destination. | A hand or arrow without the objects it affects. |
| Supporting · 6, lower right | What problem no longer gets in the way? | Same height. Use a real example plus one small cue for time, selection, restoration or dismissal. State the condition in words. | A symbol that could equally mean enabled, disabled, timed or restored. |
| Compact · 3, below center left | Where else does this apply? | Roughly 215 × 141 pt. One legible close-up or a sequence of related examples. Name the most familiar two in the caption. | A montage of unreadably small screenshots or four logos standing in for a behavior. |
| Compact · 4, below center right | What useful difference can I recognize immediately? | Same size. A cropped native control, a clear before/after pair or one tightly labeled fact. | A complex workflow squeezed into two lines. Promote it and exchange slots. |

These dimensions describe the 920-point reference crop. Do not hardcode pixels. Keep the 0.9.4 reading order and proportions even when the subject changes. The question per slot can change. Every tile still needs a distinct reason for being there.

## Make the picture earn its space

For each slot, produce one concise working line with **reader action → visible result → title → caption → exact scene → supporting detail → proof**. Keep the working lines out of the UI. Start with the hardest picture. It often reveals missing information about the actual interaction.

- A title tells the reader what changed. The caption tells them when it happens, what to do or what remains under their control. The illustration demonstrates the result. Three repetitions of the same words waste a card.
- Keep the subject large enough to identify at a glance. Use a tight crop around the action and leave enough surrounding UI to know where it happens. A cursor, highlight or small overlay belongs at the point of change. Decorative lights go behind the subject. Preserve the subject’s color and silhouette.
- When the user needs to understand movement, use a real moving example in the lead or another major slot. A static picture may be better for a comparison, a precise value or a permission rule. Never substitute decorative animation for the action itself.
- An optional control should visibly affect its neighbor or its own sample. Keep the cause and result close. Avoid a diagram that appears interactive but is inert. If direct manipulation would be unsafe, use a labeled demonstration with illustrated input and no live side effects.
- Plan time like space. Let the lead reveal first. Other loops may hold an informative result, demonstrate a gesture later, or move only on interaction. Avoid simultaneous resets, several flashing highlights and a page full of empty start states. Keep captions and card frames stationary.
- If the approved action needs a video, plan a starting state, cue, action, result, readable hold and reset. Capture the real feature when choreography or timing is the claim. Use a matching native preview for live controls. For a sequence of examples, use verified stills with restrained transitions. Record the distinction honestly in the handoff.

### Worked storyboards

**New opening animation.** Start on the actual notch. Expand the outline and widgets together. Hold the fully open view long enough to recognize the widgets. Retract toward the notch and pause. The caption describes both directions. The adjacent preview slider changes that same animation. Reduce Motion shows a complete open state.

**Preview files on the shelf.** Start with a visible file strip. Put the pointer on one identifiable thumbnail. Show the matching image opening directly beneath the strip. Hold the result longer than the reset. A viewer can see where the preview opens. The caption adds what a double-click does. Details explains switching files, and Good to Know explains closing and permissions.

**New animations all around.** The wide card has already shown how opening works. This compact scene teaches scope. Start with brightness and volume, then show other verified banners. A separate timer cue on the controls card explains auto-dismissal. The distinct questions justify both tiles.

**A different release, hypothetical example.** Suppose users can now search shelf files, preview a multipage PDF and drag an attachment into a draft. The wide tile can show the file moving to the draft and the attachment appearing. Upper left can show a query narrowing the shelf to the matching file. Upper right can show a page changing in the PDF. A useful summary is “Find a file on the shelf, check its pages and drag it straight into a draft.” Use safe sample data, never send the draft, and only use these features if the new build supports them. Avoid turning “search”, “typing a query” and “finding a match” into three separate highlights.

## Review this page twice

**Before coding.** Read only the proposed center sentence and the three main titles. Check that they describe the same release. For each large slot, finish “This deserves more space than ___ because ___.” If the reason is that the illustration already exists, choose again. Recheck that the reader’s most important change has a real example.

**After rendering.** Open the result beside the approved reference. At normal size, identify the main feature in the first few seconds. Then watch a whole cycle. Look at the first frame, the busiest frame and a resting frame. Verify every caption against its picture. If the strongest contrast belongs to a minor card, soften its glow or enlarge the important subject. If the reader needs More Details to understand a highlight, rewrite the highlight. Fix the specific failing slot and verify it again. Keep the center fixed.
