# Dictation reliability and BetterWispr 0.2 comparison

[Français](DICTATION-PARITY.fr.md)

The table compares the public release notes with the open source baseline
`9e7ce8ef` and the local `dev/scribwave` branch. ScribWave's changes use
the open source code and build on the local `696c73f` patch series.

| Public releases | Already in the baseline | Gap and priority |
| --- | --- | --- |
| **0.2.0** · Models and translation | The model catalog includes Cohere Transcribe 2 and Nano. Users can request translation for the current dictation. [PR #141](https://github.com/opennookorg/betterwispr/pull/141) · [PR #113](https://github.com/opennookorg/betterwispr/pull/113) | A persistent target language, announced in 0.2.1, is a product choice to evaluate. ScribWave keeps its existing model selection. |
| **0.2.0** · Shortcuts, capsule and sound | Hold, hold-only and toggle behaviors, reversible remapping, a hideable capsule with edge placement, and options to duck or mute other apps. [PR #104](https://github.com/opennookorg/betterwispr/pull/104) · [PR #145](https://github.com/opennookorg/betterwispr/pull/145) · [PR #142](https://github.com/opennookorg/betterwispr/pull/142) | Separate simultaneous hold and hands-free shortcuts, double-tap Fn and dragging the capsule remain lower-priority conveniences. |
| **0.2.0–0.2.1** · Paste destination and clipboard | Paste when the tracked app and field still match, manual copy fallback, conditional clipboard restore, and configurable send keys by app. [PR #86](https://github.com/opennookorg/betterwispr/pull/86) | **Addressed** · local temporary pastes carry the `org.nspasteboard.TransientType` marker. Clipboard managers that honor the convention can skip these copies. Background paste and voice triggers for sending are outside this change. [Issue #121](https://github.com/opennookorg/betterwispr/issues/121) |
| **0.2.0–0.2.1** · History and performance | Clear all, search, retention, a dictation duration limit, a list for history, and live dictation preview. [PR #114](https://github.com/opennookorg/betterwispr/pull/114) · [PR #87](https://github.com/opennookorg/betterwispr/pull/87) · [PR #94](https://github.com/opennookorg/betterwispr/pull/94) | The history list is ungrouped. Home statistics still compute on display. Measure with a large synthetic history before carrying over the deferred statistics patch. [Issue #130](https://github.com/opennookorg/betterwispr/issues/130) |
| **0.2.1–0.2.2** · AirPods and new inputs | Capture follows input changes and retries a silent startup. For each input, the previous exact-zero check stopped at the first signal. [PR #88](https://github.com/opennookorg/betterwispr/pull/88) | **Addressed** · two seconds of consecutive digital zeros from a Bluetooth input during dictation trigger an interruption. Finalization keeps the samples already written and the existing retry flow is available if those samples meet the speech amplitude gate. Physical sample loss and Bluetooth playback quality require hardware qualification. [Issue #122](https://github.com/opennookorg/betterwispr/issues/122) |
| **0.2.2** · Home, microphone and correction | Home shows the selected or automatic microphone and links to Settings. Selected text cleanup has a configurable shortcut. History editing and vocabulary learning are available. [PR #52](https://github.com/opennookorg/betterwispr/pull/52) | Direct selection from Home, showing the actual capture device after a switch, and the dedicated last-dictation correction flow remain to be evaluated. Prioritize testing input changes with real hardware. |

Meeting notes already support Markdown export. Apple Shortcuts integration,
note formatting and the wider export and CLI changes are outside this
dictation pass. ScribWave keeps its own privacy policy and existing speech
connectors.

Public notes [0.2.0](https://github.com/opennookorg/betterwispr-releases/releases/tag/v0.2.0),
[0.2.1](https://github.com/opennookorg/betterwispr-releases/releases/tag/v0.2.1) and
[0.2.2](https://github.com/opennookorg/betterwispr-releases/releases/tag/v0.2.2).
Pasteboard marker convention [NSPasteboard.org](https://nspasteboard.org/).

## Qualification in a test account

Eight isolated macOS cases passed against the app's capture and clipboard
code. The synthetic CAF retained the samples written before interruption.
A named AppKit pasteboard verified the marker, its exceptions and protection
of a newer copy. The full build and the following interface checks are pending.

- Dictate a synthetic phrase into TextEdit with clipboard retention on and
  off. Verify a single paste, restoration of previous test content, preservation
  of a newer copy and manual copy if the field or app changes. Also verify
  Screen Sharing and a clipboard manager that recognizes the marker.
- Start a synthetic dictation with Bluetooth input and interrupt and restore
  the input. Check the capsule and retry from the available audio. Repeat by
  stopping dictation during the interruption, muting the Bluetooth microphone
  deliberately, and pausing as usual with the built-in microphone.
- Run the focused cases in a separate build directory beforehand when CPU,
  disk space and quota allow it.

```sh
scribwave_scratch="$(mktemp -d "${TMPDIR:-/tmp}/scribwave-dictation.XXXXXX")"
swift test -j 2 --scratch-path "$scribwave_scratch" --arch arm64 \
  --filter 'dictation(RetriesSilentStartup|RequiresConsecutiveZeros|FinalizationSees|MarksOnlyTemporary|ManualPasteClears)'
```
