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

> **Source preview.** ScribWave’s independent identity and local workspace importer are in the source. The macOS app and installer still need validation. Keep your existing dictation app while ScribWave is being tested.

## Explore the source

| Area | What’s in the code |
| --- | --- |
| **Dictation** | On-device speech models, a compact recording capsule, and text insertion into the active app with macOS permission. Optional remote providers require explicit selection. |
| **Vocabulary and history** | Personal vocabulary, learned corrections, saved dictations and on-demand translation. |
| **Local migration** | Preview a BetterWispr `workspace.json` and select what to import. The importer preserves existing entries and verifies a ScribWave backup before writing. |

The project aims to keep local dictation usable without a paid key or subscription. The official distribution will be free of charge. [Privacy and optional services](PRIVACY.md).

## Help shape ScribWave

Reproducible bugs, accessibility feedback, translations and focused pull requests are welcome. Use fictitious dictation examples in reports and tests. The community discussion is a good place to introduce a proposal. [Contribution guide](CONTRIBUTING.md) · [Open issues](https://github.com/Romain04240/ScribWave/issues) · [Roadmap and verification](docs/community/NEXT-STEPS.md).

## Origin and licensing

ScribWave is an independent continuation of the public BetterWispr source at [`9e7ce8ef`](https://github.com/opennookorg/betterwispr/commit/9e7ce8ef71428796128b757c610fd10c89f89540), including Romain’s [PR #113](https://github.com/opennookorg/betterwispr/pull/113). We thank original author Kartik Labhshetwar and the historical contributors. Their attribution, license terms and Git history are preserved. [Provenance](docs/community/PROVENANCE.md) · [Attribution](NOTICE).

The public preview’s license is **Apache-2.0**. **GPL-3.0-only** is the approved direction for the maintained derivative and future contributions after the component audit is closed. Contributors retain their copyright. [Current license](LICENSE) · [Licensing transition](docs/community/LICENSING.md) · [Component audit](docs/community/LICENSE-AUDIT.md).
