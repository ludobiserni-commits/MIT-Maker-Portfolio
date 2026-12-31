# Build journal

## Learning to track development

Bubblenotes is the first project of this scale I have ever built. When I started, I did not yet understand the importance of Git and version control, so the public Git history starts from the current working codebase rather than day one. That was a concrete engineering lesson: development is now tracked in Git going forward.

## Build notes

The source folder did not contain Git metadata. File timestamps show activity but do not establish the order or intent of design decisions, so this journal does not present them as a verified chronology.

1. **Initial problem:** I wanted a faster, more versatile way to take notes while studying. No dated sketch or screenshot is included yet.
2. **First prototype:** The earliest prototype has not been documented with a dated artifact in this repository.
3. **Canvas and document model:** The source contains `lib/models/note_document.dart`, `lib/canvas/canvas_view.dart`, and `lib/canvas/canvas_state.dart`. Their original development dates are not known.
4. **Auto-layout bottlenecks:** The engine handles directed and neutral links, cycles, tree, radial, and force-based placement. Tree traversal removes back edges; force placement uses a fixed iteration budget; radial rings can crowd uneven nodes. Dated reproducible failure examples have not yet been added.
5. **Collaborator contribution:** Nikolai Carnaghi — helped design and debug parts of the auto-layout function. He is not presenting an MIT Maker Portfolio this year. A dated before/after image has not yet been added.
6. **Current usable build:** The Flutter app includes handwriting, text, bubbles, connectors, tables, images, local autosave, exports, OCR, optional Drive sync, and localization. A reviewer-accessible demo capture has not yet been added.
7. **Next investigation:** Test crowded graphs, mixed dimensions, multiple roots, cycles, and narrow bounds; record actual outcomes rather than estimated performance.

## Evidence slots

- Initial sketch: not included yet.
- Early prototype: not included yet.
- Auto-layout before/after: not included yet.
- Failure case and explanation: not included yet.
- Current app demonstration: video link pending; a video up to 2:00 can instead be attached directly in SlideRoom.
