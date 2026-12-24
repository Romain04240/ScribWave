# Provenance and publication gates

- Historical source: `9e7ce8ef71428796128b757c610fd10c89f89540` (21 December 2026), obtained from the original public GitHub repository by pinned commit. At that commit LICENSE identifies Apache License 2.0. PR #113 was merged at `9146ac79d4ac45f3d88de999282adf779285909e`, an ancestor of the base. The original source and Git history are retained. The selected base is not asserted to be the very last open-source commit ever published.
- The original README is preserved separately. Existing copyright, dependency attributions and license notices will be retained. No code extracted from the paid binaries and no post-closure proprietary changes.
- The historical repo and Romain's fork remain unmodified. The independent GitHub repository is public as a source preview. The [native source cutover](LICENSING.md) and the [binary audit](LICENSE-AUDIT.md) are tracked separately. GitHub Actions are disabled until the inherited workflows have been independently audited. Push is disabled for historical remotes.
- Before public release or distribution: validate name/trademark and artwork; audit tracked files and history for secrets or nonredistributable/private assets, including third-party dependency and model terms; use independent app identifier, signing, support/storage namespaces, appcast/updates, CI and website; disable upstream telemetry by default and remove inherited endpoints or identifiers that would send data to the former service; preserve history and data during migration, explicitly opt in to external services; run a clean arm64 build and realistic dictation/translation/review/clipboard tests after other Mac jobs finish.
- The four separately prepared local patches (base 9e7ce8ef, ending 696c73f) remain a candidate series, not applied to the first code baseline: audio interruption, transient clipboard and Home summary. Port only after review and tests. No claim of physical AirPods validation.
- Product scope: preserve useful working functionality first; then consider the review capsule and local learning. Do not publish, install, migrate data, or advertise ready-to-use releases solely from this preparation.

## Independent development build

The native identity and window changes are recorded in Git. The historical
site in `betterwispr-frontend/`, historical screenshots and commands in
`UPSTREAM-*` are reference material. The ScribWave app packager does not
bundle or deploy them. `NOTICE` accompanies the original LICENSE and
dependency license files. The contributor windows cite public human
contributions and separate historical credits from ScribWave participation.

The identity and release inventory is in [identity/README.md](identity/README.md).
The French provenance and follow-up criteria are in [PROVENANCE.fr.md](PROVENANCE.fr.md)
and [NEXT-STEPS.md](NEXT-STEPS.md).
