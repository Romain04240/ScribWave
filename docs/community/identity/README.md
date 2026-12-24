# ScribWave identity and verification

ScribWave was selected on 24 December 2026. The original project’s Go to
GitHub and issue links now point to ScribWave. The former funding link and
external changelog buttons have been removed. Historical credits link directly
to the public records on GitHub when selected.

## Inventory

| Surface | ScribWave development configuration |
| --- | --- |
| Identity | `ScribWave.app`, executable `ScribWave`, CLI product `ScribWaveCLI`, bundle identifier `fr.blancconseil.scribwave`. Internal Swift type and target names are retained for source compatibility. |
| Artwork | [ScribWave icon concept](icon-concept.png) inspired the new navy/green/amber SwiftUI speech waveform. The shared vector draws the app icon, menu-bar template, About and onboarding branding. The DMG stages the same app icon and uses a new color palette. The microphone, stop and recording controls in the capsule are functional symbols. |
| Local workspace | `~/Library/Application Support/ScribWave` for settings, transcription and meeting data, learned terms, failed audio, models, tools and sound overrides. No migration in this change. Removed the inherited cleanup of the shared FluidAudio speaker directory. |
| Settings and permissions | macOS uses the new bundle identity for preferences, app permission descriptions and login items. Keychain services use `fr.blancconseil.scribwave.*`. |
| Temporary material | `scribwave-` audio/shell prefixes used both when creating disposable files and when sweeping them. Model markers use `.scribwave-installed`. |
| Keyboard shortcuts | Carbon signature `SCRW`, dictation default Control–Command–Return and formatting default Control–Command–F8. Custom choices remain available, and the optional microphone remap continues to guard against existing keyboard mappings. |
| URL schemes | No custom scheme registered. The separately named `scribwave` MCP integration is over standard input/output and remains opt-in. |
| Privacy | An inert application telemetry bridge, off defaults, no manifest endpoint or key. Explicit integrations continue to work through their selected third-party endpoints. |
| Updates | Sparkle 2.11.1 remains dormant in standard builds. An independently signed channel is required for the distribution profile. |
| Attribution | Original LICENSE, historical archive, original attribution and bundled dependency licenses preserved. New [NOTICE](../../../NOTICE) accompanies the bundle. |

## Repository artwork

The English and French repository covers use [readme-banner.png](readme-banner.png),
exported from the original [static SVG](readme-banner.svg). The separate
[logo PNG](readme-logo.png) comes from [readme-logo.svg](readme-logo.svg).
Both reuse the geometry and colors of ScribWave’s native mark and have
transparent rounded corners. The SVGs contain no external assets or scripts.
The app icon and release packaging remain separate.

## Credit sources

[ContributorCredits.swift](../../../Sources/BetterWispr/Features/About/ContributorCredits.swift)
is the app’s source of truth. Each row links to a historical pull request
or commit. The original author is verified against the initial commit
`ac6e71e` and LICENSE. Where the archived commit used a display name or a
team name, the public PR author login was preferred. Mike Lyons is credited
as a co-author of `6b51601`, recorded in that public commit. Romain’s
historical work includes #89 and #113, while the ScribWave section credits
his role in this project via its repository. Automation identities and
co-author bots are excluded. Historical credits may include public work
outside the pinned source tree, such as #135–138. No integration or current
participation is inferred from those credits.

## Release update profile

Standard builds keep `ScribWaveUpdatesEnabled` false. The release profile
uses Sparkle 2.11.1 and requires an offline signature check of the initial
channel using only the ScribWave public key. The beta feed is
`https://raw.githubusercontent.com/Romain04240/ScribWave/main/updates/beta/appcast.xml`.
The app requires that feed, its ScribWave EdDSA public key, a signed feed
bound to the app’s bundle identifier and archive verification before
extraction. Signing failures never expire. Installer packages and automatic
installation are disabled. A status-menu action reviews an authenticated
update in Sparkle, where installation requires a user choice.
[First release procedure](../FIRST-RELEASE.fr.md#canal-sparkle-de-la-première-bêta) ·
[Official Sparkle settings](https://sparkle-project.org/documentation/customization/).

## Verify before distribution

The Mac’s load remained far above its ten logical CPUs, with more than
160 GB free. Swift syntax parsing and checks with local fixtures are
possible under these conditions. No app build or launch was performed.

When load is stable and disk space still exceeds 160 GB, use a fresh scratch
directory, for example:

```sh
scribwave_scratch="$(mktemp -d "${TMPDIR:-/tmp}/scribwave-build.XXXXXX")"
SCRIBWAVE_BUILD_DIR="$scribwave_scratch" bash scripts/build-app.sh debug arm64
swift test -j 2 --scratch-path "$scribwave_scratch" --arch arm64 --filter 'Localization|Shortcut|Telemetry|MCPServer'
```

1. Check the resulting app metadata, SwiftPM resources, licenses and icon at
   menu-bar and Finder sizes. In an isolated macOS account, open both windows
   from the app menu, menu bar, About and Settings with mouse and keyboard.
   Repeat in English and French. Confirm Command–W closes each independently.
2. With an empty synthetic workspace, confirm the unavailable update status,
   no update request or telemetry traffic, and no access to a synthetic
   sibling BetterWispr workspace. Verify shortcut registration and cancellation
   with synthetic text. Do not use the live account to grant test permissions.
3. Once ephemeral signing for an isolated test is authorized, use distinct
   test feed/key material and synthetic releases. Verify that Sparkle accepts a
   properly signed update and rejects unsigned or tampered appcasts, archives
   or release notes. The release route remains inactive until Romain approves
   the production public key, signing process and hosted appcast.
