# Build journal

## Learning to track development

Bubblenotes is the first project of this scale I built. When I started, I did not yet use Git, so the public repository begins from the working codebase rather than day one. That was a useful lesson, and all ongoing changes are now tracked in Git.

## Notes

- **Goal:** I wanted a fast, versatile personal note-taking app for studying, mixing handwriting, typed text, bubbles, connectors, tables, and images on one canvas.
- **Core architecture:** The document model, canvas view, and state live in `lib/models/note_document.dart`, `lib/canvas/canvas_view.dart`, and `lib/canvas/canvas_state.dart`, paired with local autosave, `.bnote` files, PDF/PowerPoint export, OCR, optional Drive sync, and Italian/English UI.
- **Auto-layout trade-offs:** The engine supports tree, radial, and force-based layouts with directed and neutral links plus cycle detection. Tree traversal drops back edges, the force pass runs a fixed iteration budget, and radial rings can crowd bubbles of very different sizes.
- **Collaborator:** Nikolai Carnaghi helped design and debug parts of the auto-layout function. He is not submitting an MIT Maker Portfolio this year.
- **Input and regression fixes (Jan 2, 2027, `37a3eec`):** Fixed folder-move dialogs, corner resize keeping bubble contents unscaled, zoom-scaled border grab margins, multi-touch pointer cancellation interrupting drag/menus, 3-finger redo counting, curve-based arrow hit-testing, and newline handling in text boxes, tables, and PDF rendering (`flutter test`: 54/54 passing).
- **Next steps:** Test crowded graphs, mixed dimensions, multiple roots, cycles, and narrow bounds, then add real screenshots and a short demo video to the repository.
