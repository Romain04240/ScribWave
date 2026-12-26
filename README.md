<!-- ScribWave’s banner is a transparent PNG exported from a static SVG based on the native ScribWave mark. -->
<p align="center">
  <img src="docs/community/identity/readme-banner.png" width="100%" alt="ScribWave">
</p>

<h1 align="center">Local-first dictation for macOS</h1>

<p align="center">
  <a href="README.fr.md">Lire en français</a> ·
  <a href="CONTRIBUTING.md">Contribute</a> ·
  <a href="https://github.com/Romain04240/ScribWave/issues">Issues</a> ·
  <a href="https://github.com/Romain04240/ScribWave/discussions/1">Community discussion</a>
</p>

<p align="center">
  <a href="https://github.com/Romain04240/ScribWave/releases/download/scribwave-v0.1.0/ScribWave-0.1.0-build4-arm64.zip"><strong>Download ScribWave 0.1.0 (.zip)</strong></a> · <a href="https://github.com/Romain04240/ScribWave/releases/tag/scribwave-v0.1.0">Release notes, ZIP and Corresponding Source</a>
</p>

> **ScribWave 0.1.0 is stable.** Apple silicon Macs, macOS 14 or later. Signed with Developer ID, notarized by Apple, and distributed with SHA-256 checksums. Existing beta installations receive the stable update through ScribWave.

## Pause, edit and resume in the capsule

Pause to revise the draft, resume speaking in the same capsule, then review what will be inserted. The review bubble expands to show longer text. After editing the final text, choose **Insert** or **Copy**.

| Pause and edit | Resume dictation |
| --- | --- |
| <img src="docs/community/identity/gallery/stable-0.1.0/pause-en.png" alt="Pause and edit" width="100%"> | <img src="docs/community/identity/gallery/stable-0.1.0/resume-en.png" alt="Resume dictation" width="100%"> |

<p align="center">
  <img src="docs/community/identity/gallery/stable-0.1.0/review-en.png" width="760" alt="Review with explicit insertion">
</p>

## App overview

The first public beta introduced the setup, migration and help screens below. The capsule above shows the stable release. All captures use demonstration content.

<p align="center">
  <img src="docs/community/identity/gallery/onboarding.png" width="760" alt="ScribWave’s welcome screen introducing local dictation">
</p>

| Reversible workspace import | Keyboard shortcuts and appearance |
| --- | --- |
| <img src="docs/community/identity/gallery/migration.png" alt="Import preview with a detected BetterWispr workspace" width="100%"> | <img src="docs/community/identity/gallery/settings.png" alt="ScribWave settings for appearance and dictation shortcuts" width="100%"> |

| Built-in help center | Dictation recovery capsule |
| --- | --- |
| <img src="docs/community/identity/gallery/help-center.png" alt="Built-in feature guides and paste assistance" width="100%"> | <img src="docs/community/identity/gallery/capsule.png" alt="Native dictation recovery card with Paste help and Copy again actions" width="100%"> |

## What you can do

| Area | Features |
| --- | --- |
| **Dictation** | On-device speech, keyboard shortcuts, a redesigned capsule and text insertion into the active app with macOS permission. Optional remote providers require explicit selection. |
| **Vocabulary and history** | Personal vocabulary, learned corrections, local dictation history and on-demand translation. |
| **Migration** | Selective, reversible local import of compatible BetterWispr history, vocabulary and settings; the original workspace is not replaced. |
| **Help and accessibility** | Contextual paste recovery and a built-in help center with 13 feature guides, shortcuts and permission guidance. |

Unzip the download and move ScribWave to Applications. If macOS permission needs to be renewed, see **Help → Paste help** inside ScribWave. When reporting reproducible problems, use fictitious text.

The official distribution is free of charge. Local dictation does not require a paid subscription. [Privacy and optional services](PRIVACY.md).

## Help shape ScribWave

Reproducible bugs, accessibility feedback, translations and focused pull requests are welcome. Use fictitious dictation examples in reports and tests. The community discussion is a good place to introduce a proposal. [Contribution guide](CONTRIBUTING.md) · [Open issues](https://github.com/Romain04240/ScribWave/issues) · [Roadmap and verification](docs/community/NEXT-STEPS.md).

## Origin and licensing

ScribWave is an independent continuation of the public BetterWispr source at [`9e7ce8ef`](https://github.com/opennookorg/betterwispr/commit/9e7ce8ef71428796128b757c610fd10c89f89540), including Romain’s [PR #113](https://github.com/opennookorg/betterwispr/pull/113). We thank original author Kartik Labhshetwar and the historical contributors. Their attribution, license terms and Git history are preserved. [Provenance](docs/community/PROVENANCE.md) · [Full contributor credits](docs/community/CREDITS.md) · [Attribution](NOTICE).

<p align="center">
  <img src="docs/community/identity/gallery/contributors.png" width="620" alt="ScribWave’s native About view showing credited contributions and their PR links">
</p>

The native About view in English, captured from the version 0.1.0 beta interface. [Full contributor credits](docs/community/CREDITS.md).

The maintained native source is **GPL-3.0-only** from this source cutover. Earlier Apache-2.0 grants, third-party terms and contributor copyrights are preserved. The first beta includes its Corresponding Source and notices; historical audit notes document the scope and limitations. [Source license and scope](COPYRIGHT.md) · [Historical Apache license](LICENSES/Apache-2.0.txt) · [Binary distribution audit](docs/community/LICENSE-AUDIT.md).

To prevent accidental changes, the main branch is protected: updates go through a pull request, and deletion or force-push is blocked. This does not change the license, access to the project, or anyone’s ability to propose contributions.
