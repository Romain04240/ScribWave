# Qualification de la préversion arm64

[English](PREVIEW-QUALIFICATION.md)

Le debug `72c475f` est identifiable par son manifeste et ses empreintes.
Son archive source ScribWave provient du même commit. Les 18 tests Swift
ciblés ont passé sur `217a017`, dont la migration via le modèle utilisé
par l’interface. La suite complète et l’essai sur Mac requièrent une session
de test, car certains cas enregistrent des raccourcis globaux.

## Un seul parcours sur Mac

Utiliser une session de test existante, un modèle local déjà disponible et
un document TextEdit vide. Vérifier les SHA-256 du zip debug et de
`fixture/workspace.json`. Relever macOS et l’identifiant de l’app
`fr.blancconseil.scribwave`, version `0.0.0` (build `1`).

1. Ouvrir l’import depuis Réglages → ScribWave. Sélectionner
   `fixture/workspace.json`, vérifier l’aperçu puis annuler. Revenir,
   importer l’historique et le vocabulaire, et vérifier « Le carnet de test
   est prêt. » et « scrive ouève » → « ScribWave ». Vérifier qu’un nouvel
   aperçu indique zéro ajout, restaurer avant toute autre modification de
   l’espace de travail, puis comparer l’empreinte de la source.
2. Dans Réglages → Autorisations, relever les états. Avec les AirPods comme
   entrée, déclencher une dictée. Si le micro est refusé, vérifier l’arrêt
   et le bouton qui ouvre Réglages système au clic suivant. Accorder le
   micro dans la session de test. Si l’accessibilité manque, vérifier que
   l’app propose de l’accorder. L’accorder pour le collage automatique.
3. Copier `TÉMOIN-01` dans le presse-papiers. Activer le collage et
   désactiver la copie permanente. Dicter « Le carnet bleu est sur la
   table » dans TextEdit. Attendre un collage unique et le retour du texte
   témoin dans le presse-papiers. Pour l’interruption, refaire quelques
   mots, puis retirer l’entrée AirPods. Si la capture signale la perte,
   vérifier la reprise proposée lorsque de la parole a été conservée.
   Si macOS bascule vers un autre micro actif, relever le basculement et
   laisser le cas d’interruption à confirmer.

## Preuves de distribution

| Composant | Preuve obtenue | Travail restant |
| --- | --- | --- |
| ScribWave | Archive Git du commit de l’app, manifeste du paquet et SHA-256. Cinq arbres SwiftPM exportés aux révisions de `Package.resolved`. | Préparer le manifeste et le lot de sources du **binaire distribué** après choix de ses entrées et vérification du paquet final. |
| NeMo | Le job officiel du tag `v0.3.4` confirme Rust 1.100.0 et le SHA-256 de l’archive. Les 18 fichiers FST compressés de `2e08564` figurent à l’identique dans la bibliothèque et dans le debug arm64. Les sources FluidInference et NVIDIA, `rust-src`, les 68 archives du `Cargo.lock` NeMo et les notices des 37 crates candidates ont été vérifiées. | Figer l’export des huit langues et les options par langue, établir le graphe du lien final et reconstruire avec `--locked`. |
| llama.cpp | L’archive b10549 est attestée pour `b2e5e9b`. La source de construction est archivée et vérifiée contre l’arbre Git, avec ggml, Metal, MTMD et les scripts. | Vérifier une reconstruction du framework et les entrées effectivement liées. |
| Sparkle | Archive vérifiée. Le patch de version 2064, la recette Xcode et le verrou des outils de distribution ont été recoupés. | Les logs détaillés ont expiré. Vérifier une reconstruction des composants embarqués et les exclusions XPC. |

[Job NeMo](https://github.com/FluidInference/text-processing-rs/actions/runs/43474049361) ·
[Recette llama.cpp](https://github.com/ggml-org/llama.cpp/blob/b2e5e9b28b2484fbf94b543432ece638996a8b97/.github/workflows/release.yml) ·
[Job Sparkle](https://github.com/sparkle-project/Sparkle/actions/runs/34788161502)

### Ordre de clôture

1. **NeMo.** Verrouiller Python, Pynini, OpenFST, les règles, les listes
   lexicales, l’encodage et l’ordre des entrées. L’export NVIDIA produit des
   archives FAR. Le niveau 6 de zlib reproduit les 18 flux DEFLATE à
   partir des FST existants. Garder les métadonnées gzip d’origine pour
   comparer les fichiers compressés. Documenter et tester la génération
   des FST bruts, comparer leurs empreintes de référence et
   rejouer les tests de normalisation. Construire la cible
   `aarch64-apple-darwin` avec Rust 1.100.0, `--locked` et
   `--features ffi,fst-engine`. Garder les dépendances de construction et la
   carte de lien.
2. **Frameworks.** Utiliser les sources llama.cpp archivées et la recette
   Sparkle vérifiée pour reconstruire les frameworks, Autoupdate et Updater
   au format retenu. Si une bibliothèque doit être reconstruite ou remplacée,
   actualiser ses empreintes et recommencer les contrôles du paquet.
3. **Version distribuée.** Associer au binaire final une archive de
   Corresponding Source vérifiée, dont les scripts nécessaires pour
   construire et installer ce build, les notices, les versions et les
   correctifs appliqués. Vérifier le paquet et la procédure sur un
   environnement propre. Qualifier séparément l’installateur signé et
   conserver les empreintes du binaire et de ses sources. La reproductibilité
   bit à bit est une mesure d’audit distincte de la fourniture des sources.

Le dépôt et l’archive du code ScribWave peuvent être proposés en aperçu
source après revue des changements, avec GPL-3.0-only, la licence Apache
historique et les notices conservées. Le zip debug et le dossier partiel
d’entrées restent des éléments de qualification privée. [Licence et provenance](BINARY-PACKAGING.fr.md).
Les entrées et les recettes sont détaillées dans la [fiche des sources](CORRESPONDING-SOURCE.fr.md).

## Retour sur le candidat privé 6b1663c

Romain a confirmé une dictée collée automatiquement une fois dans ChatGPT.
Il a vu dans macOS une autorisation d’une journée pour ChatGPT. Ce retour
confirme le collage externe sur ce candidat. Il reste à constater la
restauration du presse-papiers et le comportement après une interruption
AirPods. Le nouveau candidat change le vocabulaire de dictée. Un essai
court avec « ScribWave » dans un champ de test confirme à la fois
l’orthographe avec le moteur utilisé et le collage unique.

ScribWave utilise déjà l’autorisation Accessibilité générale pour
contrôler le focus et envoyer ⌘V. AppKit expose aussi une préférence
d’accès au presse-papiers que macOS peut afficher et gérer par application.
Le libellé exact de l’alerte observée reste à relever. L’autorisation
Accessibilité existante ne garantit pas l’absence d’une demande distincte
de macOS. Une option système par application peut être disponible selon la
version. Le chemin de collage et les permissions restent tels quels pour
cette préversion. [Accès au presse-papiers dans AppKit](https://developer.apple.com/documentation/appkit/nspasteboard/accessbehavior).

Le biais de vocabulaire intégré dépend du moteur. Apple Speech et WhisperKit
consomment ces indices. Le booster Parakeet utilise son mécanisme existant
pour l’anglais ou la détection automatique quand ce mécanisme est disponible.
La correction de « ScreamWave » et « scriptwave » s’applique après la
reconnaissance, en français comme en anglais. Elle est activée par défaut
et désactivable dans Vocabulaire. Un choix enregistré est conservé.
