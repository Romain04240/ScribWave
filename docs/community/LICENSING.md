# ScribWave licensing transition

## English

Romain approved **GPL-3.0-only** for the maintained ScribWave derivative and
future community contributions. This local preparation records the decision.
The public source preview’s [Apache-2.0 license](../../LICENSE) remains in
effect while the [component audit](LICENSE-AUDIT.md) is open.

The public BetterWispr snapshot, its original authors’ permissions and the
rights already granted for published revisions remain available on their
original terms. ScribWave preserves the complete [historical Apache
license](../../LICENSES/Apache-2.0.txt), [NOTICE](../../NOTICE), source
attributions and Git history. The Apache Software Foundation explains how
Apache-2.0 code can be included in a work distributed under GPLv3.
[Apache Software Foundation compatibility guidance](https://www.apache.org/licenses/GPL-compatibility.html).

After activation, new pull requests for the maintained application are
submitted under **GPL-3.0-only**. Contributors retain their copyright and
confirm that they wrote the work or have permission to submit it under the
applicable terms. Existing contributions keep their original grants. Confirm
the terms with authors of pending submissions before merging new GPL-only
changes. The project requires no copyright assignment.
[GPL-3.0-only SPDX entry](https://spdx.org/licenses/GPL-3.0-only.html).

The official ScribWave distribution will be free of charge and local
dictation will remain available without a required paid key or subscription.
GPLv3 permits charging for distribution. Under the GPL, recipients of
distributed binaries must receive the Corresponding Source or compliant access
to it. Prepare the exact sources, build and installation scripts, license
texts and required information for the shipped revision. Private use and
private changes do not trigger a requirement to publish changes.
[GNU GPL v3, especially sections 2, 4, 5 and 6](https://www.gnu.org/licenses/gpl-3.0.html).

The ScribWave name and official logo identify distributions from this project.
Forks and independent builds may describe their origin and name ScribWave in
accurate attribution. Please label modified distributions clearly and avoid
implying that ScribWave’s maintainers published or endorsed them. The project
makes no claim of trademark registration. This policy does not limit copying,
modifying or sharing the software under its license.

## Français

Romain a validé **GPL-3.0-only**, la GNU GPL version 3 seule, pour le dérivé
ScribWave maintenu et les contributions communautaires futures. Ce dossier
prépare la transition. L’[Apache-2.0](../../LICENSE) reste la licence active de
l’aperçu public tant que l’[audit des composants](LICENSE-AUDIT.md) reste ouvert.

La base publique BetterWispr et les versions déjà publiées restent disponibles
sous leurs conditions d’origine. ScribWave conserve le texte intégral de la
[licence Apache historique](../../LICENSES/Apache-2.0.txt), le
[NOTICE](../../NOTICE), les mentions d’auteur et l’historique Git. La Fondation
Apache documente la compatibilité de l’Apache-2.0 avec la distribution d’une
œuvre dérivée sous GPLv3.
[Documentation de la Fondation Apache](https://www.apache.org/licenses/GPL-compatibility.html).

Après activation, les nouvelles PR pour l’application maintenue seront
soumises sous **GPL-3.0-only**. Chaque personne conserve ses droits d’auteur
et confirme avoir le droit de proposer son travail sous les conditions
applicables. La transition ne demande aucune cession. Les permissions
antérieures restent acquises. Les auteurs des PR déjà ouvertes devront
confirmer les conditions avant une fusion sous le nouveau régime.
[Identifiant SPDX GPL-3.0-only](https://spdx.org/licenses/GPL-3.0-only.html).

La distribution officielle restera gratuite et la dictée locale ne
nécessitera ni abonnement ni clé payante. La GPLv3 autorise la vente de
copies. Les destinataires de binaires distribués sous GPL doivent recevoir
le code source correspondant ou disposer d’un accès conforme, avec les
scripts et informations requis pour la version livrée. L’usage et les
modifications privés n’obligent pas à publier des changements.
[GNU GPL v3, sections 2, 4, 5 et 6](https://www.gnu.org/licenses/gpl-3.0.html).

Le nom ScribWave et son logo officiel identifient les distributions du
projet. Les projets dérivés peuvent citer ScribWave pour indiquer leur
origine. Identifiez clairement les versions modifiées ou indépendantes
et évitez toute présentation qui laisserait croire à une publication
officielle ou à un soutien des responsables de ScribWave. Aucun
enregistrement de marque n’est revendiqué. Cette règle de présentation
laisse intacts les droits accordés par la licence du logiciel.

## Activation checklist

1. Close or explicitly exclude the blockers in the component audit. Preserve
   the history and the provenance of archived material.
2. Activate the official GPL text as the root project license and publish an
   explicit `GPL-3.0-only` notice for the maintained derivative. Keep the
   existing Apache text and NOTICE alongside it. Update the contribution
   guide and identify the activation boundary in Git.
3. Update the native About view in English and French and package the active
   GPL text, historical Apache text and all applicable third-party notices.
   Keep distribution disabled until the exact binary and corresponding
   source can be checked together.
4. Ask reviewers to confirm the transition before publishing any license
   change or release.
