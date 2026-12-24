# Fiabilité de la dictée et comparaison avec BetterWispr 0.2

[English](DICTATION-PARITY.md)

Comparaison des fonctionnalités annoncées dans les notes publiques avec la
base libre `9e7ce8ef` et la branche locale `dev/scribwave`. Les versions
commerciales sont décrites d’après leurs notes de version. Les corrections
de ScribWave suivent le code libre et les pistes de la série locale
`696c73f`.

| Notes publiques | Présent avant ce lot | Écart et priorité |
| --- | --- | --- |
| **0.2.0** · modèles et traduction | Cohere Transcribe 2 et Nano sont au catalogue. La traduction peut être demandée pour la dictée en cours. [PR #141](https://github.com/opennookorg/betterwispr/pull/141) · [PR #113](https://github.com/opennookorg/betterwispr/pull/113) | La langue cible persistante annoncée en 0.2.1 reste un choix de produit à évaluer. ScribWave garde son parcours de sélection de modèle. |
| **0.2.0** · raccourcis, capsule, son | Modes maintien, maintien strict et bascule, remappage réversible, capsule latérale masquable, atténuation ou coupure du son des autres apps. [PR #104](https://github.com/opennookorg/betterwispr/pull/104) · [PR #145](https://github.com/opennookorg/betterwispr/pull/145) · [PR #142](https://github.com/opennookorg/betterwispr/pull/142) | Raccourcis simultanés maintien et mains libres, double pression sur Fn et déplacement de la capsule par glisser restent des améliorations de confort. |
| **0.2.0–0.2.1** · destination et presse-papiers | Collage quand l’application et le champ suivis correspondent encore, copie manuelle de secours, restauration conditionnelle du presse-papiers et règles d’envoi par application. [PR #86](https://github.com/opennookorg/betterwispr/pull/86) | **Corrigé dans ce lot** · marquage des collages locaux temporaires via `org.nspasteboard.TransientType`. Les gestionnaires qui reconnaissent cette convention peuvent les ignorer. Le collage en arrière-plan et les déclencheurs vocaux d’envoi restent hors de ce lot. [Signalement #121](https://github.com/opennookorg/betterwispr/issues/121) |
| **0.2.0–0.2.1** · historique et performances | Nettoyage global, recherche, rétention, plafond de durée, historique affiché en liste et aperçu pendant la dictée. [PR #114](https://github.com/opennookorg/betterwispr/pull/114) · [PR #87](https://github.com/opennookorg/betterwispr/pull/87) · [PR #94](https://github.com/opennookorg/betterwispr/pull/94) | L’historique reste en liste continue. Les statistiques d’accueil sont encore calculées lors de l’affichage. Donner la priorité à une mesure sur un historique fictif avant de porter le correctif différé. [Signalement #130](https://github.com/opennookorg/betterwispr/issues/130) |
| **0.2.1–0.2.2** · AirPods et périphériques | Capture audio avec remplacement de l’entrée et nouvelle tentative si le micro démarre silencieux. Après le premier signal, la surveillance des zéros s’arrêtait pour cette entrée. [PR #88](https://github.com/opennookorg/betterwispr/pull/88) | **Corrigé dans ce lot** · deux secondes consécutives de zéros numériques sur une entrée Bluetooth en cours de dictée déclenchent une interruption. La finalisation conserve les échantillons déjà écrits et le parcours existant propose de retenter si ces échantillons contiennent de la parole selon le seuil de capture. Les pertes véritables d’échantillons et la qualité de lecture Bluetooth demandent une validation matérielle. [Signalement #122](https://github.com/opennookorg/betterwispr/issues/122) |
| **0.2.2** · accueil, entrée, correction | L’accueil montre le choix ou l’entrée automatique et mène aux Réglages. Le nettoyage de texte sélectionné possède son raccourci configurable. L’édition et l’apprentissage de vocabulaire existent. [PR #52](https://github.com/opennookorg/betterwispr/pull/52) | Le choix direct sur l’accueil, l’affichage du périphérique qui fournit réellement les échantillons après un basculement et le parcours « corriger la dernière dictée » restent à qualifier selon leur intérêt. Priorité à la validation matérielle du basculement. |

Les exportations Markdown des réunions existent déjà. Les automatisations
Apple Raccourcis, la parité d’export et de mise en forme des notes et les
changements annoncés autour des CLI sortent du périmètre dictée prioritaire.
ScribWave garde sa politique de confidentialité et ses connecteurs existants.

Sources de comparaison [0.2.0](https://github.com/opennookorg/betterwispr-releases/releases/tag/v0.2.0),
[0.2.1](https://github.com/opennookorg/betterwispr-releases/releases/tag/v0.2.1) et
[0.2.2](https://github.com/opennookorg/betterwispr-releases/releases/tag/v0.2.2).
Convention de marquage du presse-papiers [NSPasteboard.org](https://nspasteboard.org/).

## Qualification sur un compte de test

Le banc isolé a exécuté huit cas sous macOS avec le code de capture et de
presse-papiers utilisé par l’application. Le fichier CAF synthétique a gardé
les échantillons écrits avant l’interruption. Un presse-papiers AppKit
nommé pour les tests a permis de vérifier le marquage, ses exceptions et
la préservation d’une copie plus récente. Le build complet et les essais
ci-dessous restent à effectuer.

- Dans TextEdit, dicter une phrase fictive avec la conservation du
  presse-papiers activée puis désactivée. Vérifier un seul collage, la
  restauration du contenu fictif précédent, la préservation d’une copie
  plus récente et la copie manuelle si le champ ou l’application change.
  Tester aussi un gestionnaire du presse-papiers compatible et Screen Sharing.
- Sur une entrée Bluetooth, commencer une dictée fictive, interrompre puis
  rétablir l’entrée. Vérifier l’état de la capsule et la reprise depuis
  l’audio disponible. Refaire le test en terminant la dictée pendant la
  perte de signal, en coupant volontairement le micro Bluetooth et en
  marquant une pause normale avec une entrée intégrée.
- Avant les essais en interface, lancer les deux suites ciblées dans un
  espace de compilation distinct si la charge, le disque et le quota le
  permettent.

```sh
scribwave_scratch="$(mktemp -d "${TMPDIR:-/tmp}/scribwave-dictation.XXXXXX")"
swift test -j 2 --scratch-path "$scribwave_scratch" --arch arm64 \
  --filter 'dictation(RetriesSilentStartup|RequiresConsecutiveZeros|FinalizationSees|MarksOnlyTemporary|ManualPasteClears)'
```
