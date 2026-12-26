# macOS permissions

## What the old test bundle establishes

Read-only inspection of the installed BetterWispr 0.1.6 test bundle found
the identifier `org.betterwispr.app.test-pr-113`, an ad hoc signature with
no TeamIdentifier, and a designated requirement consisting of the code
hash. Its three entitlements cover Apple Events, audio input and Calendar.
It includes microphone and system audio purpose strings. The separate
installed 0.2.2 bundle reports `org.betterwispr.app`. ScribWave’s source
manifest sets `fr.blancconseil.scribwave` and declares the same three
entitlements for a future signed build.

macOS uses the designated requirement to recognize previously authorized
code. A rebuilt ad hoc test binary may have a different hash even when it
keeps the same bundle identifier. This explains a plausible trigger for
repeat prompts. This inspection did not establish the exact cause of an
individual prompt or the user’s private permission database. A first
grant for the distinct ScribWave identity can still be required.
[Apple TN3127](https://developer.apple.com/documentation/technotes/tn3127-inside-code-signing-requirements/).

## Behavior in this change

| Function | Trigger and result |
| --- | --- |
| Microphone | Onboarding, Settings or an explicit start of dictation or meeting recording can request access when macOS reports that it has no decision. Dictation, meeting capture and the app button share a single in-flight request. After a denial, a later explicit button click opens the Microphone settings. A restriction is shown as such. |
| Accessibility | Paste, modifier-only shortcuts and selected-text cleanup continue to depend on macOS trust. The first explicit request while untrusted can show the system prompt. Further clicks in the same app process open Accessibility settings. The activation check reads current trust without a prompt. If a modifier-only shortcut needs to be re-registered, ScribWave waits until dictation or key capture permits it. |
| Screen recognition and system audio | Unchanged in this patch. Screen text has its own opt-in in Style. Meetings and audio ducking can use a Core Audio tap and may engage the system audio permission independently of microphone access. |
| Apple Events and Calendar | Unchanged in this patch. The media integration currently preflights Apple Events at startup when applicable. This is a separate source of prompts from Accessibility, microphone or system audio. Calendar remains an optional integration. |

No approval is cached or copied between apps or restarts. Only the record
of whether ScribWave itself asked for Accessibility and the pending
microphone request are kept in memory. The OS remains the authority.
[Microphone status](https://developer.apple.com/documentation/avfoundation/avcapturedevice/authorizationstatus%28for%3A%29) ·
[Accessibility prompts](https://developer.apple.com/documentation/applicationservices/1459186-axisprocesstrustedwithoptions?language=objc) ·
[Core Audio taps](https://developer.apple.com/documentation/CoreAudio/capturing-system-audio-with-core-audio-taps).

## Keeping preferences across updates

For a private replacement, ask ScribWave to quit normally and wait for it to
exit before swapping the bundle. This lets ScribWave restore any temporary
internal keyboard mapping. A recovery that verifies and restores the exact
old mapping can reapply the saved choice after a forced restart. Manual
disabling and recovery without that proof keep their existing safety behavior.

Keep the installation path, bundle identifier, Developer ID and designated
requirement stable. Preserve the existing ScribWave application support and
preferences. macOS decides whether each authorization survives. Temporary
per-app grants still expire under the system’s rules.

## Qualification when resources permit

1. In a separate macOS test account, check the freshly launched ScribWave
   build before interacting with it. Exercise the microphone action in
   onboarding and Settings, including multiple clicks during the prompt,
   denial, return from Settings and real microphone access with a
   synthetic recording. Test a simultaneous meeting and dictation request.
2. Starting from that test account’s normal permission state, click Allow
   Accessibility and dismiss the first prompt. Click again and verify that
   the settings pane opens. Grant permission there, return to ScribWave
   and test a modifier-only shortcut and paste into a scratch document.
   Independently exercise screen text and a meeting audio tap so that
   their prompts are identified separately.
3. Once signing is explicitly authorized, compare the bundle IDs,
   entitlements and default designated requirements of two successive
   test builds signed with the same approved ScribWave identity and
   installed at the same test location. Reopen and check whether macOS
   retains each grant. Legacy BetterWispr installations and the user’s
   existing permissions stay untouched.
   [Apple’s distribution-signing guidance](https://developer.apple.com/documentation/xcode/creating-distribution-signed-code-for-the-mac?changes=__3).

The package test suite `PermissionRequestsTests` supplies fictitious
authorization states and avoids a real recording or permission change.
A syntax check and isolated policy exercise do not qualify the graphical
flow or the persistence of macOS grants between builds.

## Résumé français

Le bundle PR #113 était signé ad hoc, sans identifiant d’équipe, et son
exigence désignée reposait sur l’empreinte du binaire. Un nouveau build ad hoc
peut donc être reconnu comme un autre code. L’identifiant de ScribWave est
distinct et macOS peut demander une première autorisation.

La dictée, les notes de réunion et le bouton Microphone partagent une seule
demande en cours. Après un refus, un nouveau clic ouvre les Réglages Système.
Pour l’Accessibilité, le premier clic explicite peut déclencher la demande
macOS. Les suivants ouvrent le panneau correspondant. L’état est relu au
retour dans l’app. L’audio système et l’enregistrement de l’écran restent
distincts. La validation réelle attend un compte de test et deux builds dont
l’identité de signature a été approuvée.


Pour une mise à jour privée, quitter ScribWave normalement avant de remplacer
le bundle. ScribWave restaure ainsi l’action d’origine de la touche micro
et relit le choix enregistré au démarrage. Garder le dossier de données,
les préférences, l’emplacement de l’app et son identité de signature.
macOS décide de la durée des autorisations, notamment celles accordées
temporairement à une autre app.
