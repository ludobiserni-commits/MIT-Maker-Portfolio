# Bubblenotes

**Demo video:** pending.  
**Source:** [GitHub repository](https://github.com/ludobiserni/MIT-Maker-Portfolio/tree/main/projects/bubblenotes)

## Motivation

I wanted a fast, versatile personal note-taking app that could make studying and note-taking quicker. Bubblenotes combines handwritten and typed material on a canvas, with bubbles and connectors for organizing ideas.

## Working features

- Infinite canvas and fixed-size pages with bubbles, connectors, handwriting, text, tables, and images.
- Selection, drawing tools, undo/redo, and local autosave.
- OCR for handwritten strokes, PDF and PowerPoint export, and portable `.bnote` files.
- Optional Google Drive sync and Italian/English localization.

## In progress and known limitations

The auto-layout engine is still imperfect. It supports tree, radial, and graph/original layouts. It builds directed and neutral edges from the selected bubbles, detects strongly connected directed components, derives hierarchy levels, then places nodes and relaxes overlaps inside the available bounds.

Known trade-offs:

- Tree layout removes back edges found during depth-first traversal to make a cyclic graph drawable. That produces a spanning-tree-like view and can omit relationships from the placement structure.
- The force-based graph/original layout runs a fixed 250 simulation steps, then a 160-step overlap relaxation loop. The fixed iteration budget gives predictable work, but does not guarantee a globally clean arrangement for dense or irregular graphs.
- Radial placement groups bubbles by computed level and spaces each ring uniformly. Uneven bubble sizes or many nodes at one level can still create crowded layouts.
- Layout positions are clamped to bounds. A selection wider or taller than the available area can therefore remain crowded at the edges; the scale adjustment is capped at 0.60.
- Multiple roots, neutral connections, self-links, directed cycles, anchored bubbles, and mixed bubble dimensions affect the result. Current tests cover self-connections and core editor regressions, not all dense or mixed-size graph cases yet.
- Layout computation updates hierarchy and loop metadata on selected bubbles, so a layout is also a state change, not only a visual rearrangement.

## Architecture

Main modules:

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

- **Initial public snapshot (Dec 31, 2026, `7cbb900`):** Flutter app with canvas, document model, local `.bnote` storage, exports, OCR, optional Drive sync, and three auto-layout modes.
- **Input and stability fixes (Jan 2, 2027, `37a3eec`):** fixed folder-move dialog disposal, corner resize without scaling bubble contents, zoom-scaled border grab threshold, multi-touch pointer cancellation, 3-finger redo tracking, curve-based arrow hit-testing and enabled arrow filters, and multiline newline handling in text boxes, tables, and PDF rendering.

## Quickstart

Requires Flutter and Dart compatible with the constraint in `pubspec.yaml` (`^3.12.1`). From this directory:

```sh
flutter pub get
flutter test
flutter run -d windows
```

Running on Windows requires the Flutter Windows toolchain; on a connected Android device, run `flutter run` directly. No packaged executable or public web demo is published yet.

## Roadmap

- Document auto-layout edge cases with concrete graph examples.
- Add before/after screenshots showing layout changes.
- Expand tests for cycles, multiple roots, dense graphs, mixed bubble sizes, and tight bounds.
- Publish a demo video once finalized.

## Credits and collaborators

I built Bubblenotes primarily independently. Nikolai Carnaghi helped design and debug parts of the auto-layout function. He is not submitting an MIT Maker Portfolio this year.
