# Bubblenotes

**Demo video link:** pending. If the video is not publicly hosted, attach a video of no more than 2:00 directly in SlideRoom.  
**Source:** [GitHub repository](https://github.com/ludobiserni/MIT-Maker-Portfolio/tree/main/projects/bubblenotes)

## Motivation

I wanted a fast, versatile personal note-taking app that could make studying and note-taking quicker. Bubblenotes combines handwritten and typed material on a canvas, with bubbles and connectors for organizing ideas.

## Working features

- Infinite canvas and fixed-size pages with bubbles, connectors, handwriting, text, tables, and images.
- Selection, drawing tools, undo/redo, and local autosave.
- OCR for handwritten strokes, PDF and PowerPoint export, and portable `.bnote` files.
- Optional Google Drive sync and Italian/English localization.

These are implemented features described by the project source and README; platform-specific behavior still needs to be checked on the reviewer’s target device.

## In progress and known limitations

The auto-layout engine is still imperfect. It supports tree, radial, and graph/original layouts. It builds directed and neutral edges from the selected bubbles, detects strongly connected directed components, derives hierarchy levels, then places nodes and relaxes overlaps inside the available bounds.

Known trade-offs visible in the implementation:

- Tree layout removes back edges found during depth-first traversal to make a cyclic graph drawable. That produces a spanning-tree-like view and can omit relationships from the placement structure.
- The force-based graph/original layout runs a fixed 250 simulation steps, then a 160-step overlap relaxation loop. The fixed iteration budget gives predictable work, but does not guarantee a globally clean arrangement for dense or irregular graphs.
- Radial placement groups bubbles by computed level and spaces each ring uniformly. Uneven bubble sizes or many nodes at one level can still create crowded layouts.
- Layout positions are clamped to bounds. A selection wider or taller than the available area can therefore remain crowded at the edges; the scale adjustment is capped at 0.60.
- Multiple roots, neutral connections, self-links, directed cycles, anchored bubbles, and mixed bubble dimensions affect the result. The current focused test file covers directed and neutral self-connections; it does not establish that all these cases are resolved.
- Layout computation updates hierarchy and loop metadata on selected bubbles, so a layout is also a state change, not only a visual rearrangement.

## Architecture

The names below are taken from the current source tree.

```mermaid
flowchart TD
  Home[home_screen.dart] --> Editor[editor_screen.dart]
  Editor --> Session[document_session.dart]
  Session --> State[canvas_state.dart]
  State --> Layout[auto_layout_engine.dart]
  State --> Model[note_document.dart and stroke.dart]
  Editor --> Painter[canvas_painter.dart]
  Session --> Storage[note_storage.dart]
  Session --> OCR[ocr_service.dart]
  Session --> Drive[google_drive_sync_service.dart]
```

`AutoLayoutEngine.compute` receives a document, selected bubbles, bounds, and a layout variant, and returns bubble positions. `canvas_state.dart` and the editor/canvas code connect interaction to document state and rendering. `note_storage.dart` handles persistence and export; separate services cover OCR and Google Drive sync.

## Iterations

The source directory has no Git metadata, so an exact version-by-version history cannot be reconstructed. File timestamps show active changes on December 30–31, 2026, but they do not prove the order or intent of design decisions. This journal records the observable current state and leaves earlier iterations for dated evidence from the maker.

1. **Current usable build:** Flutter app with canvas, document model, storage, export, and auto-layout variants.
2. **Current auto-layout implementation:** graph classification, directed-cycle marking, tree/radial/force-based placement, bounds handling, and overlap relaxation.
3. **Next evidence needed:** add dated sketches/screenshots and real before/after examples from earlier builds; do not infer missing history from file timestamps.

## Quickstart

Requires Flutter and Dart compatible with the constraint in `pubspec.yaml` (`^3.12.1`). From this directory:

```sh
flutter pub get
flutter test
flutter run -d windows
```

The test command checks the tests included in `test/`. A full local run requires the Flutter Windows toolchain. This repository does not yet include a packaged executable or a public web demo.

## Roadmap

- Reproduce and document auto-layout failures with concrete graph examples.
- Compare the initial and revised layout behavior using dated screenshots or diagrams.
- Add tests for cycles, multiple roots, dense graphs, mixed bubble sizes, and bounds pressure as those cases are investigated.
- Publish an accessible working demonstration and state its platform requirements.

## Credits and collaborators

I built Bubblenotes primarily independently. Nikolai Carnaghi — helped design and debug parts of the auto-layout function. He is not presenting an MIT Maker Portfolio this year.
