# ScribWave source license and binary distribution

## English

The native source cutover prepared on **24 December 2026** applies
**GPL-3.0-only** to the maintained ScribWave derivative. The plain-language
scope is in [COPYRIGHT.md](../../COPYRIGHT.md). The branch prepared for
publication contains the [official GPLv3 text](../../LICENSE) and separately
preserves the [original Apache-2.0 text](../../LICENSES/Apache-2.0.txt),
[NOTICE](../../NOTICE), attribution and Git history. Publication of the
source cutover fixes the boundary. The terms already granted for earlier
copies remain available. The Apache Software Foundation explains the
one-way compatibility of Apache-2.0 with GPLv3. [ASF compatibility guidance](https://www.apache.org/licenses/GPL-compatibility.html).

New contributions to the maintained source are submitted under GPL-3.0-only
from that cutover. Contributors keep their copyright and confirm that they
have the right to submit their work. Maintain existing notices and record the
terms of third-party material. Confirm the applicable terms with contributors
whose submissions predate publication before merging their work.
[Contribution guide](../../CONTRIBUTING.md).

The official ScribWave distribution will be free of charge and local
dictation will remain available without a required paid key or subscription.
GPLv3 permits redistributors to charge for copies. A future ScribWave binary
must ship with the required notices and its Corresponding Source or compliant
access to it. These obligations and the precise contents of the shipped
binary are tracked in a [separate, open audit](LICENSE-AUDIT.md).
[GNU GPL v3, especially sections 2, 4, 5 and 6](https://www.gnu.org/licenses/gpl-3.0.html).

The ScribWave name and logo identify official distributions. Forks and
independent builds may cite ScribWave as their origin. Clearly identify
modified or independently published distributions and avoid implying project
endorsement. The project makes no claim of trademark registration. This
policy leaves the software license rights intact.

## Français

La transition du code source préparée le **24 décembre 2026** place le dérivé
natif maintenu sous **GPL-3.0-only**, la GNU GPL version 3 seule. La
[notice de droit d’auteur](../../COPYRIGHT.md#périmètre-en-français) précise
le périmètre. La branche de publication contient le
[texte GPL officiel](../../LICENSE) et conserve séparément la
[licence Apache historique](../../LICENSES/Apache-2.0.txt), le
[NOTICE](../../NOTICE), les crédits et l’historique Git. La publication de
cette transition fixe la date d’effet. Les droits déjà accordés sur les
versions antérieures restent acquis. [Compatibilité Apache-2.0 et GPLv3](https://www.apache.org/licenses/GPL-compatibility.html).

Les nouvelles contributions à l’application maintenue sont soumises sous
GPL-3.0-only à partir de cette transition. Chaque personne conserve ses
droits d’auteur et confirme avoir le droit de proposer son travail.
Préservez les mentions existantes et documentez les licences tierces.
Les conditions sont à confirmer avec les auteurs de PR soumises avant la
publication de la transition, avant leur fusion. [Guide de contribution](../../CONTRIBUTING.md#contribuer-en-français).

La distribution officielle restera gratuite et la dictée locale ne
nécessitera ni abonnement ni clé payante. La GPLv3 autorise les
redistributeurs à faire payer des copies. Un futur binaire ScribWave
devra fournir les notices applicables et le code source correspondant
ou un accès conforme. La vérification du contenu exact du binaire et de
ces obligations relève d’un [audit distinct encore ouvert](LICENSE-AUDIT.md).
[GNU GPL v3, sections 2, 4, 5 et 6](https://www.gnu.org/licenses/gpl-3.0.html).

Le nom et le logo ScribWave identifient les distributions officielles.
Les projets dérivés peuvent citer ScribWave pour indiquer leur origine.
Identifiez clairement les versions modifiées ou indépendantes et évitez
de laisser croire à une publication officielle ou à un soutien des
responsables du projet. Aucun enregistrement de marque n’est revendiqué.
Cette règle de présentation laisse intacts les droits accordés par la
licence du logiciel.

## Maintained source archive

Reviewers can produce a source-only archive with `git archive --format=tar HEAD`
at the cutover commit. The checked-in export attributes exclude the historic
frontend, copied skills and legacy visual references. The Git clone keeps
those references and the historical revisions. This source archive has not
been tested as a complete Corresponding Source package for a binary release.
