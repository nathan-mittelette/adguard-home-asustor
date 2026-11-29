## Résumé

<!-- Décris en 2-5 lignes ce que change cette PR et pourquoi. -->

## Type de changement

- [ ] 🐛 Correction de bug (packaging, scripts, CI)
- [ ] ✨ Nouvelle fonctionnalité
- [ ] 📖 Documentation
- [ ] 🔧 Refactor / maintenance

## Vérifications effectuées

- [ ] `./build.sh <version>` passe de bout en bout (sha256 OK, `.apk` validé par `scripts/verify_apk.py`)
- [ ] `sh -n apkg/CONTROL/*.sh` et `python3 -m py_compile scripts/*.py` passent
- [ ] Le cycle de vie `start-stop.sh` reste idempotent (start/status/stop, aucun processus orphelin)
- [ ] Aucun binaire committé (`apkg/bin/` ignoré, `dist/` ignoré)
- [ ] Les versions restent injectées par la pipeline (`config.json` du dépôt garde un placeholder)
- [ ] README / documentation à jour si comportement change

## Lié à

<!-- Issues fermées par cette PR, ex: Closes #12 -->
