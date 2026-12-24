# Qualification du paquet binaire et sources correspondantes

[English](BINARY-PACKAGING.md) · [Qualification de la première version](FIRST-RELEASE.fr.md)

La première cible est une application macOS locale avec un exécutable
principal arm64. Les frameworks Sparkle et llama et les auxiliaires
Sparkle conservent les tranches arm64 et x86_64 des archives d’origine.
La préparation du ZIP signé requiert un candidat qualifié. L’essai des
mises à jour reste désactivé.

Le [manifeste](../../Resources/Packaging.json) fixe les cinq dépendances
SwiftPM, les empreintes des trois archives, de la bibliothèque statique
NeMo, des exécutables des frameworks et des notices. Les trois empreintes
concordent avec les manifestes verrouillés, les métadonnées GitHub et le
cache. L’inspection native de Sparkle et llama a confirmé leurs chemins
et leurs liens vers les bibliothèques système macOS.

Le script prépare une application neuve et copie les notices ScribWave,
Argmax et Sparkle intégrales, FluidAudio, FastCluster, VBx, llama, NeMo et
Rust. Il refuse les bundles SwiftPM imprévus, les poids de modèles au
format connu, le code natif supplémentaire, les services XPC Sparkle,
les liens symboliques externes et les notices manquantes. FluidAudio
conserve les options `Diarizer` et `NemoTextProcessing`. L’analyse des
appels ScribWave et des sources de capture a confirmé l’absence d’usage de
la synthèse vocale. SwiftPM a produit uniquement les deux bundles ScribWave
attendus. L’objet compilé FluidAudio contient les symboles de diarisation
et les imports C de NeMo. Les symboles des gestionnaires LuxTTS, Kokoro,
PocketTTS et Chatterbox sont absents. Le paquet debug arm64 du commit
`72c475f` a passé le contrôle du contenu, des notices et des ressources FR/EN.
[Manifeste FluidAudio verrouillé](https://github.com/FluidInference/FluidAudio/blob/a4a2679591e9c9c2fa73c417f60c5cdc1930bdfb/Package%40swift-6.2.swift).

## Sources à joindre à la version distribuée

| Élément | Source à associer au binaire exact |
| --- | --- |
| ScribWave et code adapté | Commit livré, notices, ressources, manifestes SwiftPM, script de packaging et instructions de construction et d’installation. Appliquer les exclusions d’archive Git au site et aux ressources historiques. Enregistrer les versions de Xcode, Swift et SDK, la cible, l’architecture, les options de compilation et les modifications appliquées. |
| Dépendances Swift | Arbres aux cinq révisions verrouillées, avec les notices et générateurs utilisés. Inclure Argmax, FluidAudio avec FastCluster et VBx, le wrapper llama et Sparkle. Swift Argument Parser est verrouillé pour le chemin CLI d’une dépendance. |
| NeMo et Rust | Le port Rust à `2e08564`, les entrées et le générateur des grammaires NVIDIA épinglées à `1f12635`, les entêtes et modules, les sources des crates et le compilateur Rust 1.100.0 à `0ef1bc3`. L’[inventaire Rust](../../LICENSES/NeMo/Rust-SOURCES.json) recense 37 crates candidates avec provenance, empreintes et notices intégrales. Certaines versions restent à départager lors du lien final. |
| llama.cpp et Sparkle | Les sources et recettes exactes de llama.cpp b10549 `b2e5e9b` et Sparkle 2.10.0 `eef1a53`, les dépendances effectivement liées, les notices et les paramètres utilisés pour construire les exécutables et auxiliaires distribués. |

L’inventaire prépare le dossier de sources correspondantes. La distribution
devra associer au binaire l’archive complète ou un accès conforme à ses
sources et à une procédure de reconstruction validée. Restent à qualifier
la reproduction des binaires tiers, la recette Cargo verrouillée et le
générateur des grammaires NeMo, puis le paquet complet et l’installateur
signé. [GNU GPLv3, sections 1 et 6](https://www.gnu.org/licenses/gpl-3.0.html).

Le dossier privé de qualification associe le debug et l’archive du code
ScribWave au commit `72c475f`. Il contient aussi cinq instantanés SwiftPM,
les archives sources NeMo et NVIDIA, `rust-src` et les 68 archives du
`Cargo.lock` NeMo vérifiées. Les 18 grammaires du port figurent à l’identique dans l’exécutable
arm64. L’identification des binaires tiers, leurs limites et l’ordre de
clôture figurent dans la [fiche de préversion](PREVIEW-QUALIFICATION.fr.md)
et le [détail des sources](CORRESPONDING-SOURCE.fr.md).

Huit cas de packaging et un paquet synthétique arm64 ont également passé
les contrôles. Le paquet synthétique contenait les vrais frameworks et
notices verrouillés et un exécutable minimal de test. Le paquet debug
`72c475f` porte l’identifiant `fr.blancconseil.scribwave`, version `0.0.0`
(build `1`). Les 18 tests Swift ciblés ont réussi. Neuf couvrent la migration,
quatre les autorisations, trois l’audio et deux le presse-papiers, dont un
avec quatre combinaisons. La suite complète
comprend des cas qui enregistrent des raccourcis globaux. Elle reste à
lancer dans une session de test, avec la [recette sur Mac](INTEGRATION-CHECK.fr.md).
Les commandes figurent dans la [fiche de qualification](BINARY-PACKAGING.md#remaining-evidence).
