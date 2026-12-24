# Prochaines étapes pour une première version fiable

## 1. Ouverture du code et premier build

Faire relire l’identité et les crédits par Romain et Nils. Auditer la branche
et l’historique à publier, les licences d’assets et de modèles, les secrets
et les scripts historiques. Ouvrir le code source avec le statut « en
développement » après cette revue. Nils coordonne les annonces et invitations.
La distribution d’une application attend les vérifications de la fiche
[d’identité](identity/README.md).

## 2. Migration optionnelle et réversible

Cartographier les schémas documentés dans le code libre historique avant
toute implémentation. Dans ScribWave, prévoir une sélection explicite d’une
source accessible en lecture seule, un aperçu par catégorie et une sauvegarde
vérifiée et restaurable de la destination ScribWave. Importer sélectivement
le vocabulaire, les corrections, les transcriptions, l’historique et les
réglages compatibles. Vérifier les références de modèles et signaler ceux
qui doivent être téléchargés. Exclure clés, jetons et licences. Écrire d’abord
dans une zone de préparation, puis valider l’import et conserver un journal de
comptages et d’erreurs dépourvu de contenu utilisateur.

Tester sur des dossiers fictifs la sélection, l’annulation, le double import,
les doublons, les schémas inconnus et les imports partiels. Simuler une panne
d’écriture, vérifier la restauration de la destination et comparer les
empreintes des fichiers source avant et après. La validation réelle revient
à Romain, avec BetterWispr conservé pendant la transition.

## 3. Autorisations macOS

Identifier avec un compte de test l’effet de l’ancienne identité
`org.betterwispr.app.test-pr-113`, du remplacement d’un build ad hoc et du
nouvel identifiant ScribWave. Vérifier séparément microphone, Accessibilité et
Enregistrement de l’écran et de l’audio système, ainsi que le comportement
après redémarrage et remplacement d’un build d’identité stable. Expliquer les
autorisations nécessaires au moment d’utiliser la fonction concernée. Un
nouveau bundle peut entraîner une première demande. Ne pas réinitialiser
les autorisations existantes.

## 4. Parité fonctionnelle et amélioration

Comparer les notes publiques de BetterWispr 0.2.0, 0.2.1 et 0.2.2 et les PR
publiques antérieures à la fermeture à la base `9e7ce8ef`. Classer chaque
fonction selon sa présence dans la base et sa valeur pour la dictée locale.
Prioriser les pertes de données, les interruptions audio et le collage avant
les améliorations de confort. Tester indépendamment chaque ajout avec du texte
fictif sur les parcours Mac concernés. Utiliser uniquement la documentation
publique et le code historique libre. Le prototype Relire et la série
`696c73f` restent des chantiers séparés.
