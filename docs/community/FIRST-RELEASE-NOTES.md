# ScribWave v0.1.0-beta.1

Draft for review. This is a proposed tag for the first qualified arm64
preview. Publish these notes only after the final binary and its
Corresponding Source pass the release checklist.
[Release checklist](FIRST-RELEASE.fr.md).

## English

ScribWave is a free, community-maintained dictation app for Mac. This
preview introduces a new onboarding flow, a dictation capsule that
distinguishes a successful copy from unavailable automatic paste, and
contributor credits in About alongside the What’s New window.
Compatible local speech engines receive a spelling hint for ScribWave.
Dictation corrects the standalone spellings “ScreamWave” and “scriptwave”
by default. You can turn this off in Vocabulary. Your own entries take priority.
The maintained app source uses GPLv3-only. The original Apache grant and third-party notices accompany
the project. [Licensing](LICENSING.md).

An optional BetterWispr import lets you preview dictation history,
vocabulary and compatible settings before selecting what to bring over.
ScribWave creates a separate workspace and keeps the source file intact.
ScribWave can restore a verified backup after you continue setup if the
workspace has only changed through onboarding. New dictations or edits can
make that backup unavailable.

In private testing, a previous candidate transcribed and automatically
pasted one message into ChatGPT. macOS displayed a one-day authorization
prompt for ChatGPT. A new candidate includes the name-recognition change.
The AirPods interruption and clipboard restoration paths still await
physical verification.

This preview is planned for Apple silicon. Public release requires a
verified, independently signed update channel. The final package and
exact Corresponding Source will be offered together after qualification.

## Français

ScribWave est une application de dictée gratuite pour Mac, maintenue par
sa communauté. Cette préversion apporte un nouvel accueil, une capsule
qui indique quand le texte a été copié et quand le collage automatique
est indisponible, les crédits dans À propos et la fenêtre Nouveautés.
Les moteurs locaux compatibles reçoivent une indication d’orthographe
pour ScribWave. La dictée corrige par défaut les mots « ScreamWave » et
« scriptwave ». Cette correction est désactivable dans Vocabulaire. Vos
entrées personnelles sont prioritaires.
Le code maintenu est sous GPLv3 uniquement. La licence Apache d’origine
et les avis des dépendances accompagnent le projet. [Licences](LICENSING.md).

L’import facultatif depuis BetterWispr permet de prévisualiser l’historique
des dictées, le vocabulaire et les réglages compatibles avant de choisir
quoi importer. ScribWave crée son propre espace de travail et laisse le
fichier source intact. La sauvegarde vérifiée reste restaurable après la
poursuite de l’accueil tant que seule cette progression a changé. Une
nouvelle dictée ou une modification des données peut fermer cette possibilité.

Lors d’un essai privé sur le candidat précédent, un message a été
transcrit puis collé automatiquement dans ChatGPT. macOS a affiché
une demande d’autorisation d’une journée pour ChatGPT. Le nouveau
candidat inclut le changement de reconnaissance du nom. L’interruption
AirPods et la restauration du presse-papiers restent à vérifier en pratique.

Cette préversion est prévue pour les Mac Apple silicon. La publication
est conditionnée à un canal de mise à jour indépendant, signé et vérifié.
Le paquet final et ses sources correspondantes exactes seront proposés
ensemble après qualification.
