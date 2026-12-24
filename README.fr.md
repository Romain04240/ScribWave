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

> **Aperçu du code source.** L’identité indépendante de ScribWave est dans le code. La branche de développement contient un import local qui doit être validé sur macOS avant d’intégrer l’aperçu public. L’application macOS et son installeur restent à valider. Conservez votre application de dictée actuelle pendant les essais.

## Explorer le projet

| Fonction | Dans le code source |
| --- | --- |
| **Dictée** | Modèles locaux, capsule d’enregistrement compacte et insertion du texte dans l’application active avec l’autorisation de macOS. Les services distants sont facultatifs et doivent être choisis explicitement. |
| **Vocabulaire et historique** | Vocabulaire personnel, corrections apprises, dictées enregistrées et traduction à la demande. |
| **Migration en préparation** | L’import local et sélectif depuis BetterWispr est en cours de qualification sur la branche de développement. Le parcours d’import et de restauration doit être validé avant son intégration à l’aperçu public. |

Le projet vise à garder la dictée locale accessible sans clé payante ni abonnement. La distribution officielle restera gratuite. [Confidentialité et services facultatifs](PRIVACY.md#confidentialité).

## Participer à ScribWave

Les signalements reproductibles, retours d’accessibilité, traductions et PR ciblées sont les bienvenus. Utilisez des exemples fictifs pour les signalements et les tests. La discussion d’accueil permet de présenter une proposition. [Guide de contribution](CONTRIBUTING.md#contribuer-en-français) · [Tickets](https://github.com/Romain04240/ScribWave/issues) · [Feuille de route et vérifications](docs/community/NEXT-STEPS.md).

## Origine et licence

ScribWave poursuit indépendamment le code public de BetterWispr au commit [`9e7ce8ef`](https://github.com/opennookorg/betterwispr/commit/9e7ce8ef71428796128b757c610fd10c89f89540), qui inclut la [PR #113](https://github.com/opennookorg/betterwispr/pull/113) de Romain. Merci à Kartik Labhshetwar, auteur initial, et aux contributeurs historiques. Les crédits, les conditions de licence et l’historique Git sont préservés. [Provenance](docs/community/PROVENANCE.fr.md) · [Crédits complets](docs/community/CREDITS.md) · [Attribution](NOTICE).

<p align="center">
  <img src="docs/community/identity/about-credits-en.png" width="620" alt="Vue À propos native de ScribWave avec les contributions et les liens vers les PR">
</p>

Vue À propos native en anglais, capturée depuis une préversion privée. [Crédits complets](docs/community/CREDITS.md).

Le code source natif maintenu est sous **GPL-3.0-only** à compter de cette transition. Les droits acquis sous Apache-2.0, les licences tierces et les droits d’auteur des contributeurs sont préservés. L’audit de la distribution binaire reste ouvert. [Périmètre de la licence source](COPYRIGHT.md#périmètre-en-français) · [Licence Apache historique](LICENSES/Apache-2.0.txt) · [Audit de distribution](docs/community/LICENSE-AUDIT.md).

La branche principale est protégée pour éviter les modifications accidentelles. Les changements passent par une pull request, et la suppression de la branche ainsi que les push forcés sont bloqués. La licence, l’accès au projet et la possibilité pour chacun de proposer des contributions restent inchangés.
