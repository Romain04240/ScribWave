# Qualification de la première version

Le candidat privé `9615f2f` embarque Sparkle 2.11.1 et conserve les
mises à jour désactivées. Les huit essais Sparkle isolés ont réussi avec
les binaires officiels. Le collage réel a été constaté sur des builds
antérieurs. Le retour WhatsApp sur le correctif `b3d7204` et le clic natif
du menu restent à confirmer. Ces résultats ne qualifient pas encore un ZIP
signé pour la distribution.

## Version et canal

Le candidat privé reste en version `0.1.0`, build 2. La première
publication, y compris une bêta, est conditionnée à la qualification du
menu et à une mise à jour Sparkle indépendante et vérifiée. La validation
doit couvrir deux versions croissantes, le flux signé et le refus des
flux et archives altérés. La version publique utilisera un numéro de
build qui augmente à chaque nouvelle publication.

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
| Sparkle `7653e0f` | Archive SwiftPM officielle 2.11.1 (2070), code source exact, licence MIT et verrou de l’outil de distribution. Le manifeste fixe le SHA-256 de l’archive et des trois binaires embarqués. | Vérifier l’ensemble arm64/x86_64, l’exclusion des services XPC et le circuit d’installation sur les composants officiels. |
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
et les empreintes SHA-256 des pièces contrôlées. Les trois validations passent à `true`
uniquement après les contrôles correspondants.

```json
{
  "sourceCommit": "<commit complet du build qualifié>",
  "packagingReportSHA256": "<SHA-256 du rapport JSON produit par le packager>",
  "correspondingSourceSHA256": "<SHA-256 de l’archive des sources correspondantes>",
  "signedChannelSHA256": "<valeur retournée par le contrôle du flux initial signé>",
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
ni Apple. Avec `--signed-channel`, il vérifie aussi la signature du flux
et son empreinte dans le bundle et le reçu. Un préflight privé reste
possible avec un paquet inactif, sans ce paramètre ni empreinte de canal
dans le JSON. La signature Apple exige un candidat avec canal vérifié.

```sh
bash scripts/release.sh --preflight \
  --app "$scribwave_candidate_app" \
  --signed-channel "$scribwave_signed_initial_feed" \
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

## Canal Sparkle de la première bêta

`Resources/ReleaseUpdates.plist` contient uniquement l’URL stable
`https://raw.githubusercontent.com/Romain04240/ScribWave/main/updates/beta/appcast.xml`
et la clé publique ScribWave. Les builds ordinaires restent inactifs et
n’embarquent ni URL ni clé. Le profil de diffusion exige Sparkle 2.11.1,
une signature pour le flux, l’identifiant signé du bundle et la
vérification de l’archive avant extraction. Les contrôles périodiques
sont activés sur ce profil. L’installation reste à l’initiative de
l’utilisateur, y compris à la fermeture de l’app. Les paquets
d’installation et la télémétrie sont désactivés.

### Reprise locale après autorisation

1. Depuis une session interactive et avec l’accord de Romain, signer une
   copie hors dépôt du flux vide préparé, avec le compte Trousseau
   `fr.blancconseil.scribwave` et le `sign_update` officiel de Sparkle
   2.11.1. Le modèle local est
   `build/prerelease/production-updater-preparation/appcast-initial-to-sign.xml`.
   Copier ce modèle vers `$scribwave_signed_initial_feed` avant signature.
   Romain pourra autoriser **cet outil pour cette entrée** dans
   l’invite macOS si elle apparaît. Le dernier essai a expiré, sans invite
   observée ni signature validée. Si le blocage persiste, revenir au
   diagnostic local avec Romain. Conserver la clé privée dans le Trousseau,
   avec une sauvegarde chiffrée dont la restauration reste à vérifier.
   Le flux initial sans offre est une preuve locale et reste hors GitHub.
2. Vérifier le flux avec OpenSSL 3 ou plus récent sur le `PATH`. Le
   vérificateur contrôle les octets signés, la clé publique, l’identifiant
   du bundle et le lien Atom `rel="self"` vers l’URL stable. Conserver son
   JSON distinct du reçu de qualification Apple. Une fois le contrôle
   obtenu, compiler depuis le commit exact avec un cache de qualification,
   en un seul job sur le Mac partagé, mémoire normale, disque ≥ 160 Gio,
   réserve de quota de 5 %.

   ```sh
   "$scribwave_sign_update" --account fr.blancconseil.scribwave "$scribwave_signed_initial_feed"
   python3 scripts/release_updates.py "$scribwave_signed_initial_feed" > "$scribwave_channel_proof"
   SCRIBWAVE_SIGNED_UPDATE_CHANNEL="$scribwave_signed_initial_feed" \
     SCRIBWAVE_BUILD_DIR="$scribwave_scratch" SCRIBWAVE_BUILD_JOBS=1 \
     nice -n 10 bash scripts/build-app.sh release arm64
   ```

3. Conserver les huit preuves Sparkle isolées avec les binaires officiels.
   Qualifier les différences du nouveau candidat, le menu natif en
   fixture, le retour WhatsApp attendu et l’essai de distribution réel
   nécessaire à `desktopQualificationPassed`. Vérifier les sources
   correspondantes du commit de compilation, puis exécuter le préflight
   et la notarisation autorisée. La capture anglaise des crédits provient
   de la vue native de `04af453`, conservée dans le code actuel.

### PR, tag, ZIP, puis flux

1. Soumettre le commit de build et les changements revus via la
   [PR #4](https://github.com/Romain04240/ScribWave/pull/4). Préserver ce
   commit dans l’historique de `main` en choisissant une fusion qui le
   conserve. Pointer `v0.1.0-beta.1` vers le **SHA complet du build
   qualifié**, puis vérifier le commit résolu par le tag. Vérifier que
   le SHA de l’archive des sources correspondantes et les SHA du paquet
   signé restent ceux du reçu.
2. Après revue de Nils et Romain, préparer la préversion GitHub de ce
   tag avec le ZIP Apple signé, notarisé et agrafé, l’archive des sources
   correspondantes, les avis requis et les sommes SHA-256. Vérifier
   l’adresse stable `releases/download/<tag>/<asset>` et la somme du ZIP
   téléchargé depuis l’asset publié. GitHub peut omettre une bêta de
   `releases/latest`.
3. Faire signer le ZIP final par la clé Sparkle et inscrire sa signature
   et sa taille dans l’unique offre du premier appcast. Renseigner le
   numéro de build, la version, le lien Atom, l’identifiant de bundle,
   les notes intégrées et l’URL exacte de l’asset du tag. Signer
   l’appcast. Avant toute PR du flux, vérifier sa signature, celle du ZIP
   et leurs métadonnées avec la commande ci-dessous. Conserver ce reçu
   avec le tag et le ZIP. Après revue et fusion de l’appcast sous
   `updates/beta/appcast.xml`, télécharger le flux depuis l’URL stable
   et comparer son SHA au reçu. Le test par deux builds croissants reste
   la preuve d’installation du mécanisme, distincte de la validation
   d’une première offre qui porte le même numéro que l’app publiée.

   ```sh
   python3 scripts/release_updates.py "$scribwave_final_feed" \
     --archive "$scribwave_notarized_zip" --tag v0.1.0-beta.1 > "$scribwave_final_channel_proof"
   ```

[Configuration native](identity/README.md#release-update-profile) ·
[Documentation Sparkle](https://sparkle-project.org/documentation/).
