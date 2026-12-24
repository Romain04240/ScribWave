# Prochaines étapes pour une première version fiable

## 1. Ouverture du code et premier build

Faire relire l’identité et les crédits par Romain et Nils. Auditer la branche
et l’historique à publier, les licences d’assets et de modèles, les secrets
et les scripts historiques. Ouvrir le code source avec le statut « en
développement » après cette revue. Nils coordonne les annonces et invitations.
La distribution d’une application attend les vérifications de la fiche
[d’identité](identity/README.md).

## 2. Migration optionnelle et réversible

Le code de migration est porté sur `dev/scribwave` pour qualification locale.
La branche publique le présente encore comme en préparation. Un build macOS
et un essai du parcours sur des données fictives restent nécessaires avant
sa publication.

Le premier import est accessible depuis l’écran d’accueil et les Réglages
de ScribWave. L’emplacement historique
`~/Library/Application Support/BetterWispr/workspace.json` peut être proposé
après une vérification du type de fichier. Le clic sur « Prévisualiser » ou
la sélection manuelle autorise la lecture. L’aperçu affiche le nombre
d’éléments nouveaux, déjà présents ou en conflit. Après import, l’écran
parent affiche le résultat et permet de rouvrir le bilan et la restauration.
Chaque catégorie est
facultative. Les dictées existantes gardent leur UUID et leur contenu.
Les préférences compatibles ne sont remplacées que lorsqu’elles sont
encore à leur valeur par défaut. Les raccourcis, modèles, réglages cloud,
autorisations et identifiants d’intégration restent dans leurs espaces
respectifs. Le module n’utilise pas le réseau.

L’import lit une copie en mémoire du fichier sélectionné au moment de
l’aperçu, dans la limite de 64 Mio. ScribWave vérifie ensuite que son propre
espace est toujours dans l’état affiché. Une sauvegarde privée dans
l’espace de ScribWave contient les octets exacts du fichier précédent ou
l’indication qu’il était absent. La restauration vérifie l’intégrité de
cette sauvegarde et l’empreinte du fichier courant. Suivant, Retour et
Terminer n’écrivent que la progression de l’accueil. Si une sauvegarde
correspond exactement au fichier courant et si l’état en mémoire concorde,
ScribWave la relie au nouveau fichier en conservant cette progression
dans l’état à restaurer. Une modification indépendante ne réactive pas
la sauvegarde. Après un changement d’étape, si le fichier était absent
avant l’import, la restauration conserve un espace vide avec les réglages
par défaut et la progression enregistrée. La rétention configurée est préservée et bloque la catégorie
Historique si elle supprimerait immédiatement des dictées de l’import.

Le build et les tests d’intégration macOS restent à vérifier sur un
compte isolé avec cette suite ciblée et des données fictives.

```sh
scribwave_scratch="$(mktemp -d "${TMPDIR:-/tmp}/scribwave-migration.XXXXXX")"
swift test -j 2 --scratch-path "$scribwave_scratch" --arch arm64 --filter WorkspaceMigrationTests
```

### Étendre l’import aux autres catégories

Cartographier les schémas documentés dans le code libre historique avant
toute implémentation. Dans ScribWave, prévoir une sélection explicite d’une
source accessible en lecture seule, un aperçu par catégorie et une sauvegarde
vérifiée et restaurable de la destination ScribWave. Importer sélectivement
le vocabulaire, les corrections, les transcriptions, l’historique et les
réglages compatibles. Vérifier les références de modèles et signaler ceux
qui doivent être téléchargés. Exclure clés, jetons et licences. Écrire d’abord
dans une zone de préparation, puis valider l’import et conserver un journal de
comptages et d’erreurs dépourvu de contenu utilisateur.

### Formats identifiés dans la base publique

| Source historique | Données et traitement prévu |
| --- | --- |
| `workspace.json`, format 1 | Contient `settings`, `history` et `vocabulary`. Premier périmètre recommandé. Lire une seule copie en mémoire après choix explicite, valider le format avant décodage et écrire uniquement via le stockage ScribWave. |
| `workspace.json` → `vocabulary` | Chaque entrée contient un UUID, une phrase, un remplacement et un indicateur `learned`, faux s’il est absent. Conserver les deux catégories. En cas de conflit avec une entrée ScribWave, garder la valeur existante et signaler le conflit dans le bilan. |
| `workspace.json` → `history` | Chaque dictée contient les textes brut et corrigé, un UUID, une date, un modèle, une langue et éventuellement le texte source et la langue d’une traduction. Utiliser l’UUID pour rendre la réimportation idempotente et protéger toute dictée ScribWave portant déjà cet UUID. Présenter l’effet de la politique de rétention avant validation. |
| `workspace.json` → `settings` | Utiliser une liste de réglages compatibles, à commencer par langue, ponctuation et affichage de la capsule. Conserver les raccourcis distincts et les réglages de sécurité de ScribWave. Demander de reconfigurer les comptes, les services externes, les automatisations de collage, le remappage micro et les autorisations. Montrer les identifiants de modèles indisponibles sans pointer vers les fichiers historiques. |
| `Transcriptions/<uuid>.json` et `Meetings/<uuid>.json` | Enveloppe version 1 et objet `Meeting` avec segments et métadonnées. Les traiter comme des catégories séparées. Avant d’étendre l’import à plusieurs fichiers, vérifier une préparation complète et une reprise après une interruption entre deux écritures. |
| Autres fichiers | Exclure du premier import les profils vocaux `Voices.json`, échanges `ask.json`, audios de dictées échouées, journaux de remappage, trousseau, files de télémétrie et caches. |

Les dossiers et fichiers liés symboliquement sont refusés. La migration
ne déduit pas la compatibilité d’une version propriétaire du seul numéro
de schéma. Les schémas de ces versions restent à qualifier sur des fichiers
fictifs ou une spécification publique.
Les formats sont définis dans le commit public `9e7ce8ef`.
[`LocalStore.swift`](https://github.com/opennookorg/betterwispr/blob/9e7ce8ef/Sources/BetterWisprCore/Persistence/LocalStore.swift),
[`Transcript.swift`](https://github.com/opennookorg/betterwispr/blob/9e7ce8ef/Sources/BetterWisprCore/Domain/Transcript.swift),
[`AppSettings.swift`](https://github.com/opennookorg/betterwispr/blob/9e7ce8ef/Sources/BetterWisprCore/Domain/AppSettings.swift)
et [`MeetingStore.swift`](https://github.com/opennookorg/betterwispr/blob/9e7ce8ef/Sources/BetterWisprCore/Persistence/MeetingStore.swift).

Tester sur des dossiers fictifs la sélection, l’annulation, le double import,
les doublons, les schémas inconnus et les imports partiels. Simuler une panne
d’écriture, vérifier la restauration de la destination et comparer les
empreintes des fichiers source avant et après. La validation réelle revient
à Romain, avec BetterWispr conservé pendant la transition.

## 3. Autorisations macOS

La [fiche des autorisations macOS](MACOS-PERMISSIONS.md) consigne le constat
sur l’ancien bundle, les règles ajoutées pour le microphone et l’Accessibilité,
et les essais à mener dans un compte séparé. L’identité de signature et la
conservation des autorisations entre deux builds restent à valider.

## 4. Parité fonctionnelle et amélioration

Le [comparatif dictée](DICTATION-PARITY.fr.md) recense les fonctions de la
base libre et les écarts avec les notes publiques BetterWispr 0.2.0–0.2.2.
La branche de développement porte la détection de la perte de signal
Bluetooth en cours de dictée et le marquage des collages temporaires.
La fiche décrit les essais Mac à effectuer avant qualification.
Les statistiques différées et le prototype Relire restent des chantiers
séparés.

## 5. Notices et qualification du binaire

Fermer les obligations de distribution de la [fiche binaire](BINARY-PACKAGING.fr.md),
puis qualifier le build arm64 sur un compte isolé avec des données fictives.

## 6. Évolutions après le premier socle distribuable

1. Proposer des mises à jour automatiques des modèles Core ML compatibles.
   Utiliser les sources officielles et des révisions immuables, un manifeste
   signé avec liste d’autorisation et empreintes vérifiées, une installation
   préparée séparément et un retour à la version précédente. Respecter
   l’espace disque, les préférences réseau et les dictées en cours. Prévoir
   une désactivation utilisateur. Les SDK natifs suivent les mises à jour
   signées de ScribWave. Le manifeste des modèles sélectionne uniquement
   des données compatibles avec le SDK présent.
2. Prototyper l’action « Relire » dans la capsule avec insertion fiable et
   apprentissage local explicite des corrections.
3. Ajouter l’espagnol, l’italien et l’allemand et un parcours accessible pour
   contribuer aux traductions. Valider les clés, les pluriels et les
   paramètres de format des nouvelles localisations.
