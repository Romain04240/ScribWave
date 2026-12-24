<p align="center">
  <img src="docs/community/identity/readme-banner.png" width="100%" alt="ScribWave">
</p>

<h1 align="center">La dictée sur Mac, traitée localement par défaut</h1>

<p align="center">
  <a href="README.md">Read in English</a> ·
  <a href="CONTRIBUTING.md#contribuer-en-français">Contribuer</a> ·
  <a href="https://github.com/Romain04240/ScribWave/issues">Tickets</a> ·
  <a href="https://github.com/Romain04240/ScribWave/discussions/1">Discussion d’accueil</a>
</p>

> **Aperçu du code source.** L’identité ScribWave et l’import local sont dans le code. L’application macOS et son installeur restent à valider. Conservez votre application de dictée actuelle pendant les essais.

## Explorer le projet

| Fonction | Dans le code source |
| --- | --- |
| **Dictée** | Modèles locaux, capsule d’enregistrement compacte et insertion du texte dans l’application active avec l’autorisation de macOS. Les services distants sont facultatifs et doivent être choisis explicitement. |
| **Vocabulaire et historique** | Vocabulaire personnel, corrections apprises, dictées enregistrées et traduction à la demande. |
| **Migration locale** | Aperçu d’un fichier BetterWispr `workspace.json` et choix des catégories. L’import préserve les entrées existantes et vérifie une sauvegarde de l’espace ScribWave avant d’y écrire. |

Le projet vise à garder la dictée locale accessible sans clé payante ni abonnement. La distribution officielle restera gratuite. [Confidentialité et services facultatifs](PRIVACY.md#confidentialité).

## Participer à ScribWave

Les signalements reproductibles, retours d’accessibilité, traductions et PR ciblées sont les bienvenus. Utilisez des exemples fictifs pour les signalements et les tests. La discussion d’accueil permet de présenter une proposition. [Guide de contribution](CONTRIBUTING.md#contribuer-en-français) · [Tickets](https://github.com/Romain04240/ScribWave/issues) · [Feuille de route et vérifications](docs/community/NEXT-STEPS.md).

## Origine et licence

ScribWave poursuit indépendamment le code public de BetterWispr au commit [`9e7ce8ef`](https://github.com/opennookorg/betterwispr/commit/9e7ce8ef71428796128b757c610fd10c89f89540), qui inclut la [PR #113](https://github.com/opennookorg/betterwispr/pull/113) de Romain. Merci à Kartik Labhshetwar, auteur initial, et aux contributeurs historiques. Les crédits, les conditions de licence et l’historique Git sont préservés. [Provenance](docs/community/PROVENANCE.fr.md) · [Attribution](NOTICE).

La licence de l’aperçu public est **Apache-2.0**. **GPL-3.0-only** a été retenue pour le dérivé maintenu et les futures contributions après la clôture de l’audit des composants. Chaque personne conserve ses droits d’auteur. [Licence actuelle](LICENSE) · [Transition de licence](docs/community/LICENSING.md#français) · [Audit des composants](docs/community/LICENSE-AUDIT.md).
