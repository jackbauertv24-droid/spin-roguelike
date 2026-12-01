# T22 share fixes and QA hooks

## Share and copy

- Registered the web helper as a named JavaScript interface so Godot can call it. The earlier code tried to use the JavaScript object returned by eval as a bridge interface.
- Web result taps disable input accumulation for the result screen and invoke Clipboard and Web Share directly in the release handler. Each tap gives immediate feedback. Clipboard success reports **Link copied!**. Clipboard denial or absence opens a dismissible panel with the challenge link selected for manual copying.
- Web Share submits the rendered PNG as a file. Unsupported, denied, and canceled shares leave a visible instruction to use **Save PNG**. The download action remains available.

## QA hooks

- `qa_bowl=1` through `3` selects a starting bowl. Adding `qa_phase=boss` opens the corresponding boss encounter immediately. `qa_god=1` protects RPM from loss while preserving attack, knockback, and parry behavior.
- QA runs retain seed resolution, display a QA marker, and disable result sharing. Challenge URLs strip QA flags. The normal simulation uses its existing defaults when no valid QA hook is present.

## Verification

- Godot 4.7.2 passed **452 checks with zero failures**, including QA parameter validation, direct entry into all three boss encounters, RPM protection, seed compatibility, and the existing deterministic balance suite.
- The single-threaded release Web export built successfully. The exported bridge code resolved the named interface in a Node test. Node mocks covered synchronous Clipboard and Web Share calls, copied URLs, selected-link fallback, dismissal, stale callback protection, and the Save PNG message.
- Live browser replay and native share-sheet display remain unverified. Playwright was unavailable on the worktree's module path, and Chromium was unavailable on its command path.
