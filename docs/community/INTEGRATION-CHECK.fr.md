# Essai ScribWave sur Mac

[English](INTEGRATION-CHECK.md)

Utiliser une session macOS de test déjà disponible, un document TextEdit
jetable et un modèle local déjà présent dans cette session. Ouvrir le
paquet debug depuis son dossier de test. Relever le commit, la version,
l’identifiant, le SHA-256 de l’archive et la version de macOS. Garder les
fichiers et réglages du compte habituel hors de l’essai.

1. **Autorisations.** Dans Réglages → Autorisations, vérifier les états du
   microphone et de l’accessibilité. Initier une dictée. En cas de refus du
   microphone, vérifier l’arrêt de la capture et l’ouverture des réglages
   seulement au prochain clic explicite. Autoriser le microphone dans la
   session de test. Activer « Copier dans le presse-papiers » et vérifier que
   le texte y arrive en l’absence d’accès à l’accessibilité.
   Pour essayer le collage automatique, accorder l’accès dans cette session
   et vérifier que les actions suivantes utilisent le bon état. Laisser le
   Calendrier et la capture audio système désactivés.
2. **Migration.** Régler la conservation de l’historique sur « Toujours ».
   Depuis l’accueil initial ou les Réglages, choisir le
   [workspace.json fictif](../../Tests/Fixtures/WorkspaceMigration/BetterWispr/workspace.json).
   Utiliser « Choisir un fichier workspace.json… » pour cette fixture située
   hors du dossier BetterWispr. Vérifier l’aperçu, annuler et confirmer que
   le contenu de ScribWave reste identique. Rouvrir, importer le vocabulaire
   et l’historique seulement. La feuille doit se fermer et l’écran parent
   doit afficher le bilan. Le lien « Bilan de l’import et restauration… »
   doit permettre de revoir les comptes par catégorie.
   Vérifier la correction « scrive ouève » → « ScribWave » et l’entrée
   française « Le carnet de test est prêt. ». Refaire l’aperçu et vérifier
   l’absence d’ajouts. Depuis l’accueil, cliquer sur « Suivant » et vérifier
   que « Bilan de l’import et restauration… » reste accessible à la
   nouvelle étape et que la restauration conserve cette étape. L’essayer
   avant toute autre
   modification de l’espace de travail. Comparer le SHA-256 du fichier
   source avant et après.
3. **Collage.** Avec TextEdit au premier plan, copier le texte témoin
   `TÉMOIN-01`. Activer le collage automatique et désactiver la copie
   permanente. Dicter « Le carnet bleu est sur la table ». Vérifier un
   collage unique dans le document et le retour du texte témoin dans le
   presse-papiers après le collage. Réessayer avec la copie permanente
   activée et vérifier que le texte dicté reste disponible.
4. **AirPods.** Les sélectionner comme entrée et refaire une courte dictée.
   Simuler une perte d’entrée après quelques mots en éteignant les écouteurs
   ou en changeant d’entrée. Si la capture signale une interruption avec de
   la parole déjà enregistrée, vérifier que la reprise depuis l’enregistrement
   conservé est proposée. Si le Mac bascule vers une autre entrée et continue
   à recevoir un signal, relever ce résultat et refaire l’essai de perte.
5. **Langues.** Ouvrir les Réglages et l’aperçu d’import en français puis en
   anglais. Vérifier les libellés et la navigation au clavier.

Le paquet debug sert à ces essais. Le dossier de sources correspondantes
du binaire final, les recettes des binaires tiers dont les grammaires NeMo,
la signature et la validation de l’installateur relèvent de la qualification
de distribution. [État du paquet](BINARY-PACKAGING.fr.md).
