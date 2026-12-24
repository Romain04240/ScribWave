# ScribWave

<img src="docs/community/identity/icon-concept.png" width="96" alt="ScribWave icon concept">

**Free, open-source, local-first dictation for macOS.**

> **Source preview / work in progress.** The independent app identity is in the code and static checks have passed. A usable ScribWave installer, migration and runtime checks are still in preparation. Do not replace your existing BetterWispr installation yet.

## Why this project exists

BetterWispr began as an open-source dictation application. In December 2026, its maintainer announced a paid version and stopped publishing the new source code. We understand the need for sustainable developer income, but regret the way this transition took place after community contributions. We are continuing from a verified open-source snapshot selected for this project, so that people who rely on local dictation can continue to use, study and improve it together.

Our commitment is to keep the community application free to use, without a required paid license, and to publish its source code and improvements under Apache-2.0. Every contributor deserves recognition for their work. Participation is voluntary, and changes are discussed openly. We want ambitious free software to keep evolving in the hands of its community. Optional third-party cloud providers may have their own charges; they are not required for local dictation.

This is an independent continuation, not an official release of BetterWispr. It does not include proprietary source code from the commercial releases. We thank the original creator Kartik Labhshetwar and every contributor to the historical project.

## What we will preserve and improve

- Local speech-to-text, with offline-capable models and explicit opt-in for external services.
- Translation on demand, reversible microphone shortcut and the existing accessibility-first workflow.
- A future expanded review capsule for correcting spelling and punctuation before pasting, plus transparent local learning from confirmed corrections.
- Reliable audio capture, clear failure states and preservation of dictated text.

The independent identity and native Contributors and What’s New windows are in development. Packaging, permissions and runtime behavior still require validation before a build can be distributed. See [privacy](PRIVACY.md) and the [verification checklist](docs/community/identity/README.md).

## Join the community

Read our [community commitments](docs/community/COMMUNITY.md), [contribution guide](CONTRIBUTING.md) and [next steps](docs/community/NEXT-STEPS.md). Early contributions, code reviews and ideas are welcome. Core safety work includes a non-destructive migration path, reliable dictation and permissions, and independently signed updates. The inherited website source is historical only; it is not deployed by ScribWave.

## Provenance and license

The starting tree is BetterWispr commit [`9e7ce8ef`](https://github.com/opennookorg/betterwispr/commit/9e7ce8ef71428796128b757c610fd10c89f89540) of 21 December 2026, which includes Romain's merged [PR #113](https://github.com/opennookorg/betterwispr/pull/113). The original license and copyright notices are retained, as is Git history. See [origin and publication checklist](docs/community/PROVENANCE.md) and [LICENSE](LICENSE). Third-party dependencies and their licenses remain subject to their own terms.

## Français

ScribWave poursuit indépendamment la version libre de BetterWispr. L'application communautaire a vocation à rester gratuite, open source et locale par défaut. Aucun achat ni compte ne sera nécessaire pour la dictée locale. La reconnaissance des contributeurs et une gouvernance transparente sont au cœur du projet. Les éventuels services externes restent facultatifs et peuvent avoir leur propre coût. Le projet est en préparation : aucune nouvelle version distribuable n'est encore qualifiée.

L’identité et les fenêtres **Contributeurs** et **Historique des mises à jour** sont en cours de validation. Voir la [provenance en français](docs/community/PROVENANCE.fr.md).
