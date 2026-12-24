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

> **Source preview.** ScribWave’s independent identity is in the source. The development branch contains a local migration workflow that still needs macOS qualification before reaching the public preview. The macOS app and installer still need validation. Keep your existing dictation app while ScribWave is being tested.

## Explore the source

| Area | What’s in the code |
| --- | --- |
| **Dictation** | On-device speech models, a compact recording capsule, and text insertion into the active app with macOS permission. Optional remote providers require explicit selection. |
| **Vocabulary and history** | Personal vocabulary, learned corrections, saved dictations and on-demand translation. |
| **Migration in preparation** | Selective local import from BetterWispr is implemented on the development branch. The public preview awaits validation of the import and restore workflow. |

The project aims to keep local dictation usable without a paid key or subscription. The official distribution will be free of charge. [Privacy and optional services](PRIVACY.md).

## Help shape ScribWave

Reproducible bugs, accessibility feedback, translations and focused pull requests are welcome. Use fictitious dictation examples in reports and tests. The community discussion is a good place to introduce a proposal. [Contribution guide](CONTRIBUTING.md) · [Open issues](https://github.com/Romain04240/ScribWave/issues) · [Roadmap and verification](docs/community/NEXT-STEPS.md).

## Origin and licensing

ScribWave is an independent continuation of the public BetterWispr source at [`9e7ce8ef`](https://github.com/opennookorg/betterwispr/commit/9e7ce8ef71428796128b757c610fd10c89f89540), including Romain’s [PR #113](https://github.com/opennookorg/betterwispr/pull/113). We thank original author Kartik Labhshetwar and the historical contributors. Their attribution, license terms and Git history are preserved. [Provenance](docs/community/PROVENANCE.md) · [Full contributor credits](docs/community/CREDITS.md) · [Attribution](NOTICE).

<p align="center">
  <img src="docs/community/identity/about-credits-en.png" width="620" alt="ScribWave’s native About view showing credited contributions and their PR links">
</p>

The native About view in English, captured from a private development build. [Full contributor credits](docs/community/CREDITS.md).

The maintained native source is **GPL-3.0-only** from this source cutover. Earlier Apache-2.0 grants, third-party terms and contributor copyrights are preserved. The binary distribution audit remains open. [Source license and scope](COPYRIGHT.md) · [Historical Apache license](LICENSES/Apache-2.0.txt) · [Binary distribution audit](docs/community/LICENSE-AUDIT.md).

To prevent accidental changes, the main branch is protected: updates go through a pull request, and deletion or force-push is blocked. This does not change the license, access to the project, or anyone’s ability to propose contributions.
