# Contribuer

Merci de ton intérêt pour ce projet ! Ce dépôt package **AdGuard Home** nativement
(APKG 2.0, sans Docker) pour les NAS ASUSTOR x86-64 sous ADM 5.0+.

- [Code de conduite](CODE_OF_CONDUCT.md)
- [Signaler une faille de sécurité](SECURITY.md)
- [Licence](LICENSE) (GPL-3.0, comme AdGuard Home upstream)

## Signaler un bug ou proposer une amélioration

- Cherche d'abord dans les [issues ouvertes](../../issues) pour éviter les doublons.
- Bug **dans AdGuard Home lui-même** (résolution DNS, interface web, filtres…) → à remonter
  upstream : <https://github.com/AdguardTeam/AdGuardHome/issues>.
- Bug **dans le packaging** (installation `.apk`, script `start-stop.sh`, ports, chemins ADM,
  pipeline CI…) → ouvre une issue ici avec le template « Bug report ».

## Proposer une modification (PR)

Les PR sont réservées aux collaborateurs invités. Sans accès, ouvre une
[issue](../../issues) pour proposer un changement ; tu peux y décrire ta solution
ou joindre un lien vers ton travail. Le code reste utilisable et forkable selon sa licence.

1. Crée une branche `fix/...` ou `feat/...` depuis `main`.
2. Modifie, puis vérifie localement (voir ci-dessous).
3. Ouvre une PR avec le template fourni : décris le problème, la solution, et coche la
   checklist de vérification.

### Vérifications locales obligatoires avant toute PR

```sh
# 1. Build complet d'une version réelle (télécharge le binaire upstream, vérifie le sha256,
#    package et valide le .apk) :
./build.sh 1.0.0
#    → produit dist/adguardhome-native_1.0.0.r1_x86-64.apk et imprime le résultat de
#      scripts/verify_apk.py (structure APKG 2.0, permissions, binaire ELF x86-64)

# 2. Syntaxe des scripts shell et Python :
sh -n apkg/CONTROL/start-stop.sh apkg/CONTROL/pre-uninstall.sh
python3 -m py_compile scripts/*.py

# 3. Le cycle de vie doit rester idempotent : start / status / stop / status ne laissent
#    aucun processus orphelin (le script ne tue que SON instance, vérifiée via /proc/<pid>/exe).
```

Règles de style : scripts shell en POSIX `sh` (BusyBox ADM), Python 3 standard uniquement
(pas de dépendance externe), YAML des workflows validé, pas de binaire committé
(`apkg/bin/` est ignoré), versions injectées par la pipeline (`0.107.79` → package `0.107.79.r1`).

## Processus de release (mainteneur)

1. Lancer le workflow **Actions → « Release - AdGuard Home (natif) » → Run workflow**
   avec la version upstream (ex: `1.0.0`) et la révision du package (défaut `1` → `v1.0.0.r1` ;
   `2` → `v1.0.0.r2` pour un correctif de packaging sans écraser la release `.r1`).
2. La pipeline valide le semver, télécharge l'archive officielle + `checksums.txt`,
   vérifie le sha256, injecte les versions, package via l’action ASUSTOR épinglée sur `v2`,
   valide le `.apk` (y compris la licence amont intégrale), crée le tag
   `v<version>.r<révision>` et publie le paquet avec les liens vers ses sources correspondantes.
3. Le workflow **« Check upstream »** tourne chaque semaine : s'il détecte une release stable
   upstream sans package correspondant, il déclenche **automatiquement** le workflow de release
   (issue en repli si le dispatch est refusé). Les releases ne sont publiées que si toutes les
   vérifications d'intégrité passent.

## Structure du dépôt

```
apkg/CONTROL/    métadonnées APKG 2.0 + scripts de cycle de vie (appelés par ADM)
apkg/bin/        binaire déposé au build (jamais committé)
scripts/         outillage build (pack APKG 2.0, validation .apk, injection de version)
build.sh         build local complet
.github/workflows/  release.yml (manuel) + check-upstream.yml (hebdo)
```
