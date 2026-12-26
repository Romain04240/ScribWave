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

<p align="center">
  <a href="https://github.com/Romain04240/ScribWave/releases/download/scribwave-v0.1.0/ScribWave-0.1.0-build4-arm64.zip"><strong>Télécharger ScribWave 0.1.0 (.zip)</strong></a> · <a href="https://github.com/Romain04240/ScribWave/releases/tag/scribwave-v0.1.0">Nouveautés, ZIP et sources correspondantes</a>
</p>

> **ScribWave 0.1.0 est stable.** Mac Apple silicon, macOS 14 ou ultérieur. Signature Developer ID, notarisation Apple et empreintes SHA-256. Les installations bêta reçoivent la mise à jour stable dans ScribWave.

## Mettre en pause, retoucher et reprendre dans la capsule

Mettez en pause pour retoucher le brouillon, reprenez la dictée dans la même capsule, puis relisez le texte avant de l’insérer. La bulle de relecture s’agrandit pour les textes longs. Après une retouche finale, choisissez **Insérer** ou **Copier**.

| Mettre en pause et retoucher | Reprendre la dictée |
| --- | --- |
| <img src="docs/community/identity/gallery/stable-0.1.0/pause-fr.png" alt="Mettre en pause et retoucher" width="100%"> | <img src="docs/community/identity/gallery/stable-0.1.0/resume-fr.png" alt="Reprendre la dictée" width="100%"> |

<p align="center">
  <img src="docs/community/identity/gallery/stable-0.1.0/review-fr.png" width="760" alt="Relire et choisir quand insérer">
</p>

## Aperçu de l’application

Les écrans d’accueil, de migration et d’aide ci-dessous viennent de la première bêta publique. La capsule ci-dessus montre la version stable. Toutes les captures utilisent des exemples fictifs.

<p align="center">
  <img src="docs/community/identity/gallery/onboarding.png" width="760" alt="Écran d’accueil de ScribWave présentant la dictée locale">
</p>

| Import réversible de l’espace de travail | Raccourcis et apparence |
| --- | --- |
| <img src="docs/community/identity/gallery/migration.png" alt="Aperçu de l’import avec un espace BetterWispr détecté" width="100%"> | <img src="docs/community/identity/gallery/settings.png" alt="Réglages d’apparence et raccourcis de dictée" width="100%"> |

| Centre d’aide intégré | Capsule de récupération de la dictée |
| --- | --- |
| <img src="docs/community/identity/gallery/help-center.png" alt="Guides intégrés et assistance au collage" width="100%"> | <img src="docs/community/identity/gallery/capsule.png" alt="Capsule native de récupération avec aide et copie du texte" width="100%"> |

## Ce que vous pouvez faire

| Fonction | Fonctionnalités |
| --- | --- |
| **Dictée** | Modèles locaux, raccourcis clavier, capsule redessinée et insertion du texte dans l’app active avec l’autorisation de macOS. Les services distants sont facultatifs et doivent être choisis explicitement. |
| **Vocabulaire et historique** | Vocabulaire personnel, corrections apprises, historique local et traduction à la demande. |
| **Migration** | Import local, sélectif et réversible de l’historique, du vocabulaire et des réglages compatibles de BetterWispr, sans remplacer l’espace original. |
| **Aide et accessibilité** | Récupération du collage et centre d’aide intégré : 13 guides, raccourcis vers les rubriques et explications des autorisations. |

Décompressez le ZIP et déplacez ScribWave dans Applications. Si les droits macOS doivent être renouvelés, consultez **Aide → Aide au collage** dans ScribWave. Pour signaler un problème reproductible, utilisez du texte fictif.

La distribution officielle est gratuite. La dictée locale ne requiert pas d’abonnement payant. [Confidentialité et services facultatifs](PRIVACY.md#confidentialité).

## Participer à ScribWave

Les signalements reproductibles, retours d’accessibilité, traductions et PR ciblées sont les bienvenus. Utilisez des exemples fictifs pour les signalements et les tests. La discussion d’accueil permet de présenter une proposition. [Guide de contribution](CONTRIBUTING.md#contribuer-en-français) · [Tickets](https://github.com/Romain04240/ScribWave/issues) · [Feuille de route et vérifications](docs/community/NEXT-STEPS.md).

## Origine et licence

ScribWave poursuit indépendamment le code public de BetterWispr au commit [`9e7ce8ef`](https://github.com/opennookorg/betterwispr/commit/9e7ce8ef71428796128b757c610fd10c89f89540), qui inclut la [PR #113](https://github.com/opennookorg/betterwispr/pull/113) de Romain. Merci à Kartik Labhshetwar, auteur initial, et aux contributeurs historiques. Les crédits, les conditions de licence et l’historique Git sont préservés. [Provenance](docs/community/PROVENANCE.fr.md) · [Crédits complets](docs/community/CREDITS.md) · [Attribution](NOTICE).

<p align="center">
  <img src="docs/community/identity/gallery/contributors.png" width="620" alt="Vue À propos native de ScribWave avec les contributions et les liens vers les PR">
</p>

Vue À propos native en anglais, capturée depuis l’interface de la version 0.1.0 bêta. [Crédits complets](docs/community/CREDITS.md).

Le code source natif maintenu est sous **GPL-3.0-only** à compter de cette transition. Les droits acquis sous Apache-2.0, les licences tierces et les droits d’auteur des contributeurs sont préservés. La première bêta inclut ses sources correspondantes et ses avis ; les notes d’audit historiques précisent le périmètre et les limites. [Périmètre de la licence source](COPYRIGHT.md#périmètre-en-français) · [Licence Apache historique](LICENSES/Apache-2.0.txt) · [Audit de distribution](docs/community/LICENSE-AUDIT.md).

La branche principale est protégée pour éviter les modifications accidentelles. Les changements passent par une pull request, et la suppression de la branche ainsi que les push forcés sont bloqués. La licence, l’accès au projet et la possibilité pour chacun de proposer des contributions restent inchangés.
