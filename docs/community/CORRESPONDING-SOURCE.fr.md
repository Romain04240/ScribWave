# Sources du paquet arm64

[English](CORRESPONDING-SOURCE.md)

Le dossier local de qualification de `72c475f` contient les sources ScribWave
du commit du debug, les révisions SwiftPM, l’inventaire des archives natives et les
empreintes des fichiers distribués dans ce debug. Les entrées sources et
leurs preuves se trouvent dans `source/` et `evidence/`. Le manifeste du
paquet lie ces entrées au zip debug. La fourniture des sources correspondantes
et la reproduction bit à bit sont deux vérifications distinctes.

## llama.cpp b10549

L’archive de construction locale conserve les modes et octets de 3 443 blobs
du commit attesté `b2e5e9b28b2484fbf94b543432ece638996a8b97`, vérifiés contre
l’arbre Git officiel. Elle inclut ggml, le noyau Metal, MTMD, CMake, le
workflow, le script de construction et les licences. Le seul fichier omis,
`tools/mtmd/test-2.mp3`, est référencé par `tools/mtmd/tests.sh`.
Le workflow de l’archive active MTMD et désactive les tests et les outils.

Le job `ios-xcode` utilise Xcode 26.4 et
`./build-xcframework.sh macos ios-device`. Conserver les paramètres de
compilation, les sources ggml/Metal, les notices et la preuve d’attestation.
Comparer les architectures, dépendances et symboles du framework créé aux
entrées du paquet. La compilation depuis cet arbre reste à effectuer.
[Workflow attesté](https://github.com/ggml-org/llama.cpp/blob/b2e5e9b28b2484fbf94b543432ece638996a8b97/.github/workflows/release.yml).

## Sparkle 2.10.0 (2064)

Le job amont part de `19041aaa4f78829c0f8765a2566cea57279a55ea` et utilise
Xcode 26.6, build 17F113. Le binaire annonce le SDK macOS 26.5, build 25F70.
Le correctif archivé applique la valeur 2064 au fichier xcconfig du commit
du job et donne le même fichier que dans `eef1a53`. Le verrou Xcode ajoute
Swift Argument Parser 0.4.4 pour les outils de la cible Distribution.
Son arbre `83b23d9` est archivé séparément des dépendances SwiftPM ScribWave.

Le projet appelle `xcodebuild archive -scheme Sparkle` avec
`BUILD_LIBRARY_FOR_DISTRIBUTION=YES` et `SKIP_INSTALL=NO`, puis crée
l’XCFramework. Dans un espace isolé, reproduire le framework `arm64 x86_64`
en configuration Release avec les réglages de la recette et le SDK relevé.
Comparer Sparkle, Autoupdate et Updater. L’assemblage ScribWave retire les
XPC après avoir copié le framework, conformément à `scripts/build-app.sh`.
La cible Distribution ajoute des outils de publication. Le script `make
release` déplace un tag et ouvre le dossier de sortie. Utiliser les étapes
de construction documentées dans un espace réservé à cet essai.
[Job amont](https://github.com/sparkle-project/Sparkle/actions/runs/34788161502) ·
[Script XCFramework épinglé](https://github.com/sparkle-project/Sparkle/blob/eef1a539a373c1f1a320624b1130fc5de7b2e100/Configurations/make-xcframework.sh).

## Grammaires NeMo

Le port FluidInference `2e08564` embarque 18 FST issus de NVIDIA
`1f12635`. Le vérificateur confirme leur présence dans l’exécutable debug,
leur SHA-256, leur CRC32 et leur format OpenFst `vector/standard` version 2.
Avec zlib 1.2.12, le niveau 6 reproduit exactement les 18 fichiers gzip
à partir des FST bruts existants et des en-têtes d’origine.

La source NVIDIA verrouille Pynini à `2.1.6.post1`. La distribution de
Pynini désigne OpenFst `1.8.3` avec `--enable-grm`. Les deux archives
sources sont archivées et vérifiées. La version exacte de Python, les
versions des dépendances Python, le mode de casse selon la langue,
les éventuelles listes personnalisées et l’environnement de l’export
historique restent inconnus.

Pour le prochain essai, figer Python et ses dépendances sur un hôte de
qualification. Conserver les fichiers lexicaux UTF-8 et leur ordre
d’origine. Consigner la locale, le mode de casse et le mode déterministe.
Essayer d’abord l’export direct du `Normalizer` NVIDIA. Le script écrit
le tagger et le verbaliseur final, plus le post-traitement pour l’anglais
et le hindi. Comparer le SHA-256 et les états de chaque FST à la référence.

```sh
LC_ALL=C.UTF-8 PYTHONHASHSEED=0 python3 scripts/qualification/nemo-fst.py \
  export-candidate "$nemo_nvidia_source" "$nemo_candidate_dir" --language en --input-case cased
python3 scripts/qualification/nemo-fst.py verify "$nemo_port_archive" \
  --language en --candidate "$nemo_candidate_dir"
```

En cas d’écart, comparer l’export NVIDIA `pynini_export.py --grammars
tn_grammars` avec l’export direct. Ce chemin sérialise des FAR, dont les
clés sont `TOKENIZE_AND_CLASSIFY`, `ALL` et `POSTPROCESSOR`. Extraire
chaque FST avant comparaison. Le verbaliseur du script FAR et le
verbaliseur final du `Normalizer` doivent être distingués. Consigner
l’ordre des entrées et des arcs, et rejouer les cas de normalisation avant
de remplacer une grammaire. La génération via Pynini reste à exécuter.
[Sources NVIDIA](https://github.com/NVIDIA/NeMo-text-processing/tree/1f1263579fe57ba7ed783cad3dddee710fcc5064) ·
[Notes FluidInference](https://github.com/FluidInference/text-processing-rs/blob/2e0856474b82fd0a8b6f8d1820639b999331c7fe/docs/NEMO_PARITY.md).

## Avant une distribution

Figer les recettes de génération et de construction validées, leurs
patchs et les sources correspondant au binaire final. Enregistrer les
sources et scripts d’installation, les notices, les cartes de lien et les
empreintes du paquet préparé. Les outils Apple de notarisation et
d’agrafage sont disponibles sur le Mac. Après approbation de l’identité
ScribWave, signer les auxiliaires puis les frameworks et l’application,
avec les droits nécessaires, et vérifier chaque signature. Notariser le
conteneur final, agrafer le ticket si le format le permet et vérifier sur
une session macOS isolée. Associer l’archive de sources complète et son
SHA-256 au paquet final. La vérification de ce dossier s’est arrêtée au
debug et à l’inspection des entrées sources.
[Recette d’essai physique](PREVIEW-QUALIFICATION.fr.md) ·
[Notarisation Apple](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution).
