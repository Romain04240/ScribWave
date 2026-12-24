# ScribWave

<img src="docs/community/identity/icon-concept.png" width="96" alt="ScribWave icon concept">

**Free, open-source, local-first dictation for macOS.**

> **Source preview / work in progress.** The independent app identity is in the code and static checks have passed. A local workspace importer is implemented. The installer and runtime checks are still in preparation. Do not replace your existing BetterWispr installation yet.

## Why this project exists

BetterWispr began as an open-source dictation application. In December 2026, its maintainer announced a paid version and stopped publishing the new source code. We understand the need for sustainable developer income, but regret the way this transition took place after community contributions. We are continuing from a verified open-source snapshot selected for this project, so that people who rely on local dictation can continue to use, study and improve it together.

Our commitment is to keep the community application free to use, without a required paid license, and to share its source code and improvements. The official distribution will be free of charge. Every contributor deserves recognition for their work. Participation is voluntary, and changes are discussed openly. We want ambitious free software to keep evolving in the hands of its community. Local dictation needs no cloud service. Optional third-party providers may have their own charges.

This is an independent continuation, not an official release of BetterWispr. It does not include proprietary source code from the commercial releases. We thank the original creator Kartik Labhshetwar and every contributor to the historical project.

## What we will preserve and improve

- Local speech-to-text, with offline-capable models and explicit opt-in for external services.
- Translation on demand, reversible microphone shortcut and the existing accessibility-first workflow.
- A future expanded review capsule for correcting spelling and punctuation before pasting, plus transparent local learning from confirmed corrections.
- Reliable audio capture, clear failure states and preservation of dictated text.

The independent identity and native Contributors and What’s New windows are in development. Packaging, permissions and runtime behavior still require validation before a build can be distributed. See [privacy](PRIVACY.md) and the [verification checklist](docs/community/identity/README.md).

## Join the community

Read our [community commitments](docs/community/COMMUNITY.md), [contribution guide](CONTRIBUTING.md) and [next steps](docs/community/NEXT-STEPS.md). Early contributions, code reviews and ideas are welcome. Core safety work includes a non-destructive migration path, reliable dictation and permissions, and independently signed updates. ScribWave preserves the inherited website source as historical material.

## Provenance and license

The starting tree is BetterWispr commit [`9e7ce8ef`](https://github.com/opennookorg/betterwispr/commit/9e7ce8ef71428796128b757c610fd10c89f89540) of 21 December 2026, which includes Romain's merged [PR #113](https://github.com/opennookorg/betterwispr/pull/113). The original license and copyright notices are retained, as is Git history. See [origin and publication checklist](docs/community/PROVENANCE.md) and [LICENSE](LICENSE). Third-party dependencies and their licenses remain subject to their own terms.

Romain approved GPL-3.0-only for the maintained derivative and future
contributions. The public source preview remains under Apache-2.0 while the
license audit is open. The historical authors’ attribution and grants are
preserved, and contributors retain their copyright. See the
[licensing transition](docs/community/LICENSING.md) and
[component audit](docs/community/LICENSE-AUDIT.md).

## Français

ScribWave poursuit indépendamment la version libre de BetterWispr. L'application communautaire a vocation à rester gratuite, open source et locale par défaut. Aucun achat ni compte ne sera nécessaire pour la dictée locale. La reconnaissance des contributeurs et une gouvernance transparente sont au cœur du projet. Les éventuels services externes restent facultatifs et peuvent avoir leur propre coût. Le projet est en préparation et aucune nouvelle version distribuable n’est encore qualifiée.

L’identité et les fenêtres **Contributeurs** et **Historique des mises à jour** sont en cours de validation. Voir la [provenance en français](docs/community/PROVENANCE.fr.md).

Romain a validé GPL-3.0-only pour le dérivé maintenu et ses évolutions futures. L’aperçu public reste sous Apache-2.0 pendant l’audit. La distribution officielle restera gratuite et chaque contributeur conservera ses droits d’auteur. Voir la [transition de licence](docs/community/LICENSING.md).
