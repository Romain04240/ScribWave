# ScribWave desktop check

[Français](INTEGRATION-CHECK.fr.md)

Use an existing macOS test session, a disposable TextEdit document and a
local model already available in that session. Open the debug app from its
test folder. Record the commit, version, bundle ID, archive SHA-256 and
macOS version. Keep your regular account's files and settings out of the test.

1. **Permissions.** In Settings → Permissions, check the Microphone and
   Accessibility rows. Start dictation. If access to the microphone is denied,
   check that capture stops and System Settings opens only after the next
   explicit click. Grant microphone access in the test session. Enable
   “Copy to clipboard” and verify that it works without Accessibility access.
   To test automatic paste, grant access in this session and check that subsequent
   actions reflect the grant. Keep Calendar and system audio capture off.
2. **Migration.** Set history retention to Forever. From onboarding or
   Settings, select the [sample workspace.json](../../Tests/Fixtures/WorkspaceMigration/BetterWispr/workspace.json).
   Use “Choose a workspace.json file…” for the fixture outside the usual
   BetterWispr folder. Review the preview, cancel and verify that the ScribWave
   workspace remains as it was. Reopen the import and select only vocabulary
   and history. The sheet should close and the parent should confirm the result.
   Open “Import report and restore…” to verify the counts by category.
   Check the correction “scrive ouève” → “ScribWave” and the French entry
   “Le carnet de test est prêt.” Preview the same file again and verify that
   there are zero additions. Advance onboarding and verify “Import report
   and restore…” still opens at the new stage and that restoring keeps that
   stage. Restore before
   making any other workspace change. Compare the source SHA-256 before
   and after.
3. **Paste.** With TextEdit in front, copy the sentinel text `SENTINEL-01`.
   Enable automatic paste and disable keeping a clipboard copy. Dictate
   “The blue notebook is on the table.” Verify one insertion in the document
   and that the clipboard returns to the sentinel after pasting. Repeat with
   the clipboard copy enabled and check that the dictation remains available
   to paste again.
4. **AirPods.** Select them as the input and dictate a short phrase. Simulate
   input loss after a few words by turning off the AirPods or changing inputs.
   If ScribWave reports a capture interruption with speech already recorded,
   check that retrying the retained recording is offered. If the Mac switches
   to another input and continues receiving a signal, record that outcome
   and retry the input loss check.
5. **Languages.** Open Settings and the import preview in English and French.
   Check the labels and keyboard navigation.

This procedure uses the debug app. Distribution requires qualifying the
Corresponding Source for the final binary, third-party build recipes including
the NeMo grammars, and the signed installer. [Packaging status](BINARY-PACKAGING.md).
