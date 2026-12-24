# Qualification de la première version

Point de départ `ba5cb66` sur `dev/scribwave`. Le bon candidat sera le commit
qui portera la version et passera la qualification. Le ZIP privé de
`2373b81` a servi à un essai physique. Romain a vérifié l’import avec bilan
et obtenu une transcription. L’app a signalé que le texte était copié et que
le collage automatique était indisponible. L’insertion dans TextEdit,
l’interruption AirPods et les changements postérieurs à ce ZIP restent à
qualifier sur le nouveau paquet.

## Version et canal

Proposer une première préversion manuelle **v0.1.0-beta.1**, une fois les
conditions binaires remplies. Garder `VERSION` et `CFBundleShortVersionString`
à `0.1.0` pour ce candidat. Mettre le suffixe beta dans le tag, le titre et le
nom des fichiers. Choisir un `CFBundleVersion` entier strictement supérieur
aux builds déjà distribués (le debug local est au build 1). L’augmentation
doit continuer en passant à **v0.1.0**. Le checkout affiche encore `0.0.0`
et le build 1. La version n’est pas réservée et le numéro de build sera arrêté
avec le candidat.

Préparer un ZIP avec un exécutable ScribWave arm64 pour le premier
téléchargement. Les frameworks épinglés contiennent aussi une tranche
x86_64, à prendre en compte dans les sources correspondantes. Le bundle déclare
macOS 14.0. Vérifier les minimums Mach-O de l’app et de ses dépendances,
puis le lancement sur la version de macOS annoncée. Utiliser
le tag exact de la préversion pour les téléchargements manuels. GitHub
`releases/latest` ne sélectionne pas les préversions.
[Notes FR/EN à valider](FIRST-RELEASE-NOTES.md) ·
[API GitHub des releases](https://docs.github.com/en/rest/releases/releases#get-the-latest-release).

## Sources correspondantes

Le dossier privé `build/prerelease/72c475f-arm64` contient les 134 chemins
déclarés dans `SHA256SUMS`, dont le ZIP debug, son rapport d’empaquetage, les
sources et les preuves. Les 134 chemins existent. Les preuves de
`6631634` portent sur ce debug et ses intrants. Le présent contrôle a relu
les inventaires et les recettes archivées. Il n’a pas recalculé les 134
empreintes. Les pins, le manifeste de paquets et les licences n’ont pas
changé entre `6631634` et `ba5cb66`. Le commit de livraison exigera sa
propre archive de sources et son propre manifeste.

| Intrant | Disponible | Condition avant de distribuer le binaire |
| --- | --- | --- |
| NeMo `2e08564` | Code du port Rust et grammaires NVIDIA `1f12635`. Sources Pynini 2.1.6.post1 et OpenFst 1.8.3. Inventaire des 18 FST bruts, CRC32, empreintes et états. Le gzip a déjà été reproduit depuis les FST existants. | Établir le parcours depuis la source éditable qui produit les FST utilisés. Capturer le verrou Python et les données lexicales. Construire le port Rust 1.100.0 avec `--locked` et `ffi,fst-engine`, conserver la carte de liens et vérifier les notices réellement requises. |
| llama.cpp `b2e5e9b` | Arbre attesté avec ggml, Metal, MTMD et le script XCFramework. | Vérifier la reconstruction et les composants liés. L’archive exclut un échantillon MP3 utilisé par les tests MTMD upstream, que le job de livraison désactive. |
| Sparkle `eef1a53` | Version 2.10.0 (2064), patch de version et lock de l’outil Distribution. Les empreintes des trois exécutables retenus sont documentées. | Archiver en environnement isolé avec les paramètres Xcode enregistrés. Vérifier la recette de Sparkle, Autoupdate et Updater, ainsi que l’exclusion des services XPC. Si le résultat choisi diffère du binaire épinglé, passer par la revue et la mise à jour du verrou de paquet. |
| Licences et archive finale | Le manifeste installe GPLv3, l’Apache historique, les adaptations et les notices Argmax, FluidAudio, FastCluster, VBx, Swift Argument Parser, Sparkle, llama, NeMo et Rust. | Vérifier contre la carte de liens et le paquet final. Conserver tous les avis applicables, les sources exactes, les patchs et scripts de construction/installation. Exclure poids et caches de modèles, synthèse TTS et éléments web historiques. Joindre l’archive de sources correspondantes et ses empreintes au même endroit que le ZIP. |

La correspondance des sources et la reproduction bit à bit sont deux
vérifications distinctes. Si le binaire tiers ne peut pas être relié
précisément à sa source, qualifier une reconstruction et empaqueter celle-ci
en enregistrant la configuration et les empreintes. Une archive partielle
ou le ZIP privé ne suffit pas pour la distribution.
[Preuves précédentes](CORRESPONDING-SOURCE.fr.md) ·
[Manifeste de paquet](../../Resources/Packaging.json) ·
[Audit des licences](LICENSE-AUDIT.md).

### Première comparaison des FST bruts

L’exporteur NVIDIA lu dans l’archive emploie `TNClassifyFst` en mode
déterministe et `TNVerbalizeFst`. Le script direct de ScribWave utilise
le verbaliseur du `Normalizer`. Préserver les deux résultats. Les noms et
clés de l’export NVIDIA sont les suivants.

| FAR sous `en_tn_grammars_cased/` | Clé à exporter | Fichier brut attendu |
| --- | --- | --- |
| `classify/tokenize_and_classify.far` | `TOKENIZE_AND_CLASSIFY` | `en/classify.fst` |
| `verbalize/verbalize.far` | `ALL` | `en/verbalize.fst` |
| `verbalize/post_process.far` | `POSTPROCESSOR` | `en/postprocess.fst` |

La clé `REDUP` est une entrée séparée du FAR de verbalisation. Conserver
les données UTF-8 et leur ordre. Le premier essai proposé fixe `cased`,
utilise la liste de mots par défaut et désactive le cache. Ces paramètres
sont des candidats, les paramètres historiques restent inconnus.

```sh
LC_ALL=C.UTF-8 PYTHONHASHSEED=0 python3 scripts/qualification/nemo-fst.py \
  export-candidate "$nemo_nvidia_source" "$nemo_candidate_dir" --language en --input-case cased
python3 scripts/qualification/nemo-fst.py verify "$nemo_port_archive" \
  --language en --candidate "$nemo_candidate_dir"
```

Si les FST divergent, consigner l’environnement puis exécuter depuis
l’arbre NVIDIA extrait, dans le même environnement Python épinglé.

```sh
LC_ALL=C.UTF-8 PYTHONHASHSEED=0 PYTHONPATH="$nemo_nvidia_source" \
  python3 "$nemo_nvidia_source/tools/text_processing_deployment/pynini_export.py" \
  --grammars tn_grammars --language en --input_case cased --output_dir "$nemo_far_dir"
```

Extraire les entrées du tableau vers un répertoire candidat distinct.
Comparer les SHA-256 bruts et les nombres d’états avant de recompresser.
Lire `candidateMatches` et `recompressedExactly` séparément dans
la sortie JSON du vérificateur. Un résultat de compression différent
peut provenir de la version de zlib.
Étendre à de, es, fr, hi, it, ja et zh. Les graphes de post-traitement du
paquet concernent en et hi. Documenter tout écart d’ordre des arcs, de listes
lexicales et de normalisation. Une compression identique d’anciens FST ne
qualifie pas la génération des nouveaux.

## Signature Apple et distribution GitHub

- [x] `codesign`, `spctl`, `notarytool` 1.1.4 et `stapler` sont disponibles.
  L’ancien exécutable privé inspecté porte une signature ad hoc.
- [x] Le responsable release a confirmé le 24 décembre une identité
  **Developer ID Application** valide et l’accès à un profil local
  `notarytool` de l’équipe Apple autorisée. La configuration sera fournie
  hors dépôt. Cette vérification portait sur l’accès au profil, avant tout
  essai de notarisation ScribWave.
- [ ] Conserver l’inventaire pré-signature et son rapport de paquet. Vérifier
  les entitlements de l’app et de chaque helper, le runtime renforcé et la
  signature horodatée. Signer les helpers puis les frameworks puis l’app
  dans la phase autorisée. Le vérificateur de paquet actuel attend les
  empreintes Mach-O d’origine et une arborescence de staging. Après signature,
  vérifier les signatures, les entitlements, l’identité, les chemins, les
  tranches et les ressources. Enregistrer séparément les empreintes signées.
- [ ] Soumettre un ZIP de notarisation, attendre l’acceptation, agrafer et
  valider le ticket sur l’app, puis créer le ZIP final à partir de celle-ci.
  Vérifier le paquet final extrait dans la session de test, notamment
  `codesign --verify --deep --strict` et `spctl --assess --type execute`.
  Vérifier les SHA-256 du ZIP et de l’archive de sources. Si le format DMG
  est choisi ensuite, qualifier également la distribution et le ticket
  pour ce conteneur. Le script DMG du dépôt est un outil de test local.
- [ ] Réserver le tag exact, associer l’archive de sources au commit de
  compilation et vérifier les noms des pièces et leurs liens. Faire
  relire le candidat et les notes avant l’action GitHub.

### Point d’entrée privé

Le responsable prépare le reçu JSON ci-dessous hors dépôt après lecture
du rapport `ScribWave.package-contents.json`, des résultats de test, de
l’essai physique et de l’archive de sources. Renseigner le commit exact
et les deux empreintes SHA-256. Les trois validations passent à `true`
uniquement après les contrôles correspondants.

```json
{
  "sourceCommit": "<commit complet du build qualifié>",
  "packagingReportSHA256": "<SHA-256 du rapport JSON produit par le packager>",
  "correspondingSourceSHA256": "<SHA-256 de l’archive des sources correspondantes>",
  "targetedTestsPassed": false,
  "desktopQualificationPassed": false,
  "correspondingSourceReviewed": false
}
```

Fournir `SCRIBWAVE_SIGN_IDENTITY` et `SCRIBWAVE_NOTARY_PROFILE` dans
l’environnement local. Le premier contient le nom complet de l’identité
`Developer ID Application: … (TEAMID)`. Le second contient uniquement le
nom du profil déjà autorisé. Si ce profil devient indisponible, Apple
permet de configurer une entrée du trousseau depuis un terminal interactif.
Saisir les informations dans les invites Apple, hors du chat et du dépôt.

```sh
xcrun notarytool store-credentials "ScribWave-Notary"
```

Le préflight lit les pièces, compare l’inventaire arm64 au rapport et lie
la qualification au commit propre et à l’archive exacte. Un build
`release` exige un checkout propre. Le packager contrôle le commit au
début et à la fin. Avant d’émettre `BuildProvenance.json`, il retire les
symboles de débogage de l’exécutable avec `strip -S`, vérifie les octets
chargés par macOS, les symboles conservés et les commandes de chargement,
puis recherche les chemins privés dans le bundle entier. Le reçu relie
le commit aux empreintes avant et après cette opération, puis entre
dans l’inventaire. Le préflight refuse un reçu absent, un build debug,
un reçu d’un autre commit ou un bundle de diffusion contenant un chemin
privé. Il valide les paramètres de signature sans consulter le trousseau
ni Apple.

```sh
bash scripts/release.sh --preflight \
  --app "$scribwave_candidate_app" \
  --packaging-report "$scribwave_package_report" \
  --qualification "$scribwave_review_json" \
  --corresponding-source "$scribwave_corresponding_source"
```

Une fois le candidat qualifié et la phase Apple autorisée, réutiliser
cette commande avec `--sign-and-notarize` à la place de `--preflight` et
ajouter `--output-dir "$scribwave_private_release_dir"`, un dossier neuf
sous un parent existant. Le script travaille sur une copie, applique les
trois entitlements vérifiés à l’app et signe les frameworks et helpers
sans entitlements ajoutés. Il ne finalise le dossier qu’après acceptation
par Apple, validation du ticket dans le ZIP extrait, contrôle Gatekeeper
et comparaison des inventaires. Le résultat privé contient l’archive,
les sources correspondantes, les deux inventaires, le reçu de contrôle
et les empreintes. La publication GitHub reste une action séparée.

## Sparkle

Avec les réglages actuels, la distribution manuelle qualifiée et le flux
de mise à jour sont deux jalons. Le point d’entrée de préparation du
ZIP refuse les paquets sans qualification. Celui des mises à jour reste
inactif.
Le build source garde `ScribWaveUpdatesEnabled=false`. La préversion manuelle
peut conserver cet état si ses notes l’indiquent.

Le projet a déjà réservé l’URL de l’asset stable
`https://github.com/Romain04240/ScribWave/releases/latest/download/appcast.xml`.
L’appcast est une pièce de la release stable dans le dépôt ScribWave.
Utiliser des URL par tag pour les archives signées et les éventuelles notes
hébergées. Le générateur Sparkle 2.10.0 lit `SURequireSignedFeed` dans les
archives et produit un flux signé avec la clé de la configuration approuvée.
Il peut aussi produire un XML non signé quand la signature ne s’applique
pas. Vérifier le flux final dans le client, au lieu de traiter la réussite
du générateur comme preuve suffisante.

Avant activation, qualifier un essai isolé avec deux builds croissants, le
même bundle ID et l’identité de signature approuvée. Vérifier une mise à
jour normale et le refus du flux, de l’archive et des notes altérés ou non
signés. Garder la vérification avant extraction, le refus des mises à jour
paquet et la valeur zéro qui interdit la reprise sur erreur de signature.
Vérifier que le lien stable répond avec l’asset attendu avant de distribuer
un client avec la fonction activée. L’EdDSA ScribWave et l’identité Apple
ont des rôles distincts. Le choix de la clé publique, le flux hébergé et
la qualification restent ouverts.
[Configuration native](identity/README.md#enabling-updates-later) ·
[Documentation Sparkle](https://sparkle-project.org/documentation/).

## Ordre de reprise

1. Sur un Mac stable sous 10 de charge, avec au moins 160 Gio libres et
   plus de 5 % de quota, réutiliser le cache existant. Lancer d’abord la
   qualification ciblée du rollback, de la navigation et du contour.

   ```sh
   swift test --force-resolved-versions --scratch-path "$scribwave_scratch" \
     --arch arm64 -j 2 --no-parallel \
     --filter 'OnboardingImportRollbackTests|previewAndCancellationLeaveBothFilesUntouched|appEntryPointUpdatesAndRestoresItsLiveState|workspaceImportSheetFitsTwoWindowSizesWithSyntheticSources|ScribWaveVisualTests'
   ```

2. Rendre les captures EN depuis les fixtures du test
   `renderNativeScreensWithFixtures` avec ce même code. Le test ciblé
   `renderNativeCreditsWithFixtures` rend la vraie page À propos des
   configurations claire et sombre. Le README renvoie aux
   [crédits complets](CREDITS.md). Exécuter le parcours
   isolé FR/EN et le scénario AirPods et TextEdit. Vérifier une insertion
   unique, la restauration du presse-papiers et les chemins en cas de refus
   d’autorisation. Tester la restauration après Suivant sur la fixture.
   [Scénario de dictée](PREVIEW-QUALIFICATION.fr.md) ·
   [Parcours d’intégration](INTEGRATION-CHECK.md).
3. Fermer les points Corresponding Source et produire le paquet `release`
   arm64 du commit versionné dans le cadre approuvé. Qualifier ensuite le ZIP
   notarisation/distribution et réaliser la vérification finale de l’archive
   avec ses sources. Faire valider séparément la configuration Sparkle
   avant toute activation.

Le Mac avait 123 Gio libres et une charge de 100 pour dix cœurs au début du
contrôle. Les tests du garde-fou release, la validation FR/EN et le contrôle
du plist ont réussi. La compilation, la notarisation et le test de
distribution restent à effectuer.
