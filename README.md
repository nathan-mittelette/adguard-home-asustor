# AdGuard Home (natif) pour NAS ASUSTOR — package APKG 2.0

[![Licence GPL-3.0](https://img.shields.io/badge/license-GPL--3.0-green.svg)](LICENSE)
[![Release](https://github.com/nathan-mittelette/adguard-home-asustor/actions/workflows/release.yml/badge.svg)](https://github.com/nathan-mittelette/adguard-home-asustor/actions/workflows/release.yml)
[![Dernière release](https://img.shields.io/github/v/release/nathan-mittelette/adguard-home-asustor)](../../releases)

Package **natif** (sans Docker) d'[AdGuard Home](https://github.com/AdguardTeam/AdGuardHome),
bloqueur de publicités et de traqueurs DNS pour tout le réseau, pour les NAS ASUSTOR **x86-64**
sous **ADM 5.0+**.

- Identifiant App Central : **`adguardhome-native`** — distinct du package Docker officiel, les
  deux peuvent cohabiter (voir [Limitations](#limitations)).
- Format : **APKG 2.0** (conforme au *App Central Developer Guide 5.1.0* d'ASUSTOR).
- Version logicielle et version de package découplées : AdGuard Home `0.107.79` → package `0.107.79.r1`.
- Le binaire upstream **n'est jamais committé** : il est téléchargé depuis les releases GitHub
  officielles d'AdGuardTeam à chaque build, et son **sha256 est vérifié** contre le fichier
  `checksums.txt` publié upstream.

## Contenu du dépôt

```
apkg/
  CONTROL/
    config.json          # métadonnées APKG 2.0 (version injectée par la pipeline)
    description.txt
    changelog.txt
    icon.png             # 256x256 PNG
    license/en-US.txt    # licence GPL-3.0 (résumé + renvoi)
    start-stop.sh        # cycle de vie appelé par ADM : start | stop | restart | status
    pre-uninstall.sh     # arrêt propre avant désinstallation / mise à niveau
  bin/                   # le binaire AdGuardHome y est déposé au build (jamais committé)
scripts/
  inject_version.py      # injection version upstream / package dans config.json + changelog.txt
  apkg_pack.py           # packager APKG 2.0 (.apk) en Python standard, sans Docker
  verify_apk.py          # validation du .apk sans NAS (structure, modes, binaire ELF x86-64)
  make_icon.py           # régénère apkg/CONTROL/icon.png
build.sh                 # build local complet (voir ci-dessous)
.github/workflows/
  release.yml            # workflow_dispatch(version, revision) -> .apk + tag v<version>.r<revision> + Release
  check-upstream.yml     # cron hebdomadaire -> déclenche release.yml si une release stable upstream n'est pas packagée
```

## Prérequis NAS

- NAS ASUSTOR **x86-64** (AS52/53/54/63/64/65/66/67/68, AS71/72, FS67/68, AS11TL, AS33v2, AS12…) sous **ADM 5.0 ou ultérieur**.
- **Seul le port 3000 (web) est enregistré auprès d'ADM** (`register.port` ne sert qu'à la
  détection de conflits entre apps et à l'ouverture du pare-feu ADM Defender — il ne pilote
  pas les ports réellement écoutés). Le **53 ne peut pas être enregistré** (réservé par ADM),
  mais AdGuard Home **l'écoute au runtime** (service en root) — voir [Quel port DNS ?](#quel-port-dns-).
- Le **port 3000** est utilisé par l'interface web (et par l'assistant d'installation au premier démarrage).

## Installation

1. Télécharger le fichier `.apk` depuis la [page Releases](../../releases) de ce dépôt
   (nom : `adguardhome-native_<version>_x86-64.apk`).
2. Sur le NAS, ouvrir **App Central**, puis **Gérer** (icône engrenage), puis
   **Installation manuelle**, puis sélectionner le fichier `.apk` téléchargé.
3. Au premier démarrage, ouvrir l'assistant d'installation :
   `http://<IP_DU_NAS>:3000` et suivre la configuration initiale (l'interface web écrit
   alors la configuration dans `/usr/local/AppData/adguardhome-native/AdGuardHome.yaml`).

## Emplacements sur le NAS (chemins exacts)

| Élément | Chemin |
|---|---|
| Package installé | `/usr/local/AppCentral/adguardhome-native/` |
| Binaire | `/usr/local/AppCentral/adguardhome-native/bin/AdGuardHome` |
| Script de cycle de vie | `/usr/local/AppCentral/adguardhome-native/CONTROL/start-stop.sh` |
| Répertoire de travail / données persistantes (volume géré par ADM, conservé aux mises à jour) | `/usr/local/AppData/adguardhome-native/` |
| Fichier de configuration | `/usr/local/AppData/adguardhome-native/AdGuardHome.yaml` |
| Fichier PID | `/usr/local/AppData/adguardhome-native/adguardhome.pid` |
| Journal de démarrage | `/usr/local/AppData/adguardhome-native/adguardhome.log` |

## Modifier la configuration

- **Via l'interface web** (recommandé) : `http://<IP_DU_NAS>:3000` → *Paramètres*.
- **En SSH** : éditer `/usr/local/AppData/adguardhome-native/AdGuardHome.yaml`, puis relancer
  le service (ci-dessous).

### Quel port DNS ?

**Le champ « DNS » du DHCP d'une box ne prend qu'une IP** (option DHCP 6) : les clients
interrogent toujours le **port 53**. Il n'y a pas de champ « port ».

Deux fonctionnements possibles avec ce package :

1. **Recommandé (aucune redirection nécessaire)** : laisser AdGuard Home écouter sur le
   **port 53** (c'est le défaut après l'assistant d'installation). Le service tourne en
   root, donc le bind fonctionne même si ADM refuse d'*enregistrer* le 53 à l'installation.
   Mettez alors simplement **l'IP du NAS comme DNS du DHCP** de ta box. Vérifiez depuis un
   client LAN : `dig @IP_DU_NAS example.com`. Si le pare-feu *ADM Defender* bloque le 53
   (port non enregistré), autorisez-le dans ADM Defender, ou passez à l'option 2.
2. **Port DNS personnalisé (ex: 5300).** Le **5353 est à éviter** : c'est le mDNS/Avahi
   d'ADM lui-même. Mettez `dns.port: 5300` (UI → *Paramètres → Paramètres DNS → Port*, ou le
   YAML), **ouvrez ce port dans ADM Defender** (il n'est pas dans `register.port`), puis
   redirigez le 53 vers 5300 : redirection de port sur la box (53 → `IP_DU_NAS:5300`) ou,
   côté NAS en LAN, `iptables -t nat -A PREROUTING -p udp --dport 53 -j REDIRECT --to-ports 5300`
   (+ la même règle en `-p tcp`).

Pour savoir sur quel port AGH écoute réellement (en SSH sur le NAS) :
```sh
grep -n "port" /usr/local/AppData/adguardhome-native/AdGuardHome.yaml   # ligne sous dns:
netstat -tulnp | grep AdGuardHome                                        # sockets ouverts
grep "listener loop" /usr/local/AppData/adguardhome-native/adguardhome.log
```

Pour vérifier quels ports le NAS occupe déjà : `netstat -tulnp | grep -v AdGuardHome`.

## Relancer le service

- **Depuis ADM** : *App Central* → sélectionner l'application → **désactiver**, puis **réactiver**.
- **En SSH** (en **root** — `sudo` si votre session est admin, sinon le script ne peut ni
  détecter ni arrêter le process, qui appartient à root) :
  ```sh
  sudo /usr/local/AppCentral/adguardhome-native/CONTROL/start-stop.sh start
  sudo /usr/local/AppCentral/adguardhome-native/CONTROL/start-stop.sh stop
  sudo /usr/local/AppCentral/adguardhome-native/CONTROL/start-stop.sh status   # code 0 = tournant, 3 = arrêté
  ```
  Le script gère un fichier PID, détecte un processus déjà lancé (via `/proc/<pid>/cmdline`,
  sans jamais toucher une autre instance d'AdGuard Home, ex: celle du conteneur Docker), et
  s'arrête proprement : `SIGTERM`, puis `SIGKILL` en repli, sans laisser de processus orphelin.
  Il est idempotent.
  Pour savoir qui a lancé le process (busybox `ps` n'a pas de PPID) :
  `grep PPid /proc/$(cat /usr/local/AppData/adguardhome-native/adguardhome.pid)/status`
  → `PPid: 1` signifie qu'il a été lancé au boot par ADM (App Central) puis reparenté à init.

## Mise à jour

Télécharger le nouveau `.apk` (même procédure qu'à l'installation) et l'installer **manuellement
par-dessus** le package existant dans *App Central → Gérer → Installation manuelle*.
Les données de `/usr/local/AppData/adguardhome-native/` (dont `AdGuardHome.yaml`) sont
**conservées**. Il n'y a pas de mise à jour automatique côté utilisateur : chaque nouvelle
version upstream est packagée via la pipeline (voir ci-dessous), puis installée manuellement.

## Build local (sans CI)

Prérequis : `bash`, `curl`, `tar`, `python3` (standard), `install`, `sha256sum`.

```sh
./build.sh 0.107.79
```

Le script valide le format semver, vérifie que le tag `v0.107.79` existe chez
`AdguardTeam/AdGuardHome`, télécharge `AdGuardHome_linux_amd64.tar.gz` + `checksums.txt`,
vérifie le **sha256**, contrôle que le binaire est un ELF x86-64 exécutable et qu'il rapporte
la bonne version, injecte les versions dans `config.json`/`changelog.txt` (dans une copie de
travail, le dépôt reste propre), package le `.apk` dans `dist/`, puis valide le `.apk`.

Résultat : `dist/adguardhome-native_0.107.79.r1_x86-64.apk`.

## Build via GitHub Actions (CI)

- Ouvrir l'onglet **Actions → « Release - AdGuard Home (natif) » → Run workflow**, saisir la
  version upstream (ex: `1.0.0`) et éventuellement la révision du package (défaut `1` →
  `v1.0.0.r1` ; mettre `2` pour publier un correctif de packaging en `v1.0.0.r2` sans toucher
  à la release `.r1` existante). Réexécuter avec une paire version+révision déjà publiée est
  sans danger : le tag existant est réutilisé et seul l'asset `.apk` est remplacé (`--clobber`).
- La pipeline : valide le semver → vérifie que le tag existe → télécharge l'archive officielle
  → vérifie le sha256 → extrait et teste le binaire → injecte la version → package via
  [asustor-contrib/ga-package-asustor-app@v2](https://github.com/asustor-contrib/ga-package-asustor-app)
  → valide le `.apk` (structure, permissions, binaire, port enregistré 3000) → crée le
  **tag `v<version>.r<révision>`** et une **GitHub Release** avec le `.apk` attaché et les notes
  reprenant le changelog upstream et les liens vers les [sources correspondantes](SOURCES.md).
- **Aucun secret requis** (utilise uniquement le `GITHUB_TOKEN` standard).
- Un second workflow, **« Check upstream — nouvelle release AdGuard Home »**, tourne chaque
  semaine (cron) : s'il détecte une release **stable** upstream (semver strict, pré-releases
  ignorées) sans package correspondant (pas de tag `v<version>.r*`), il **déclenche
  automatiquement** le workflow de release ci-dessus (`workflow_dispatch`) → la release est
  packagée et publiée sans intervention. La publication reste sûre : le workflow de release ne
  crée le tag/la release que si toutes les vérifications passent (sha256, binaire, `.apk`).
  Si le dispatch automatique est refusé (permissions), une **issue** est ouverte en repli.
  Prérequis : *Settings → Actions → General → Workflow permissions* = « Read and write ».

## Limitations

- Pas de mise à jour automatique côté utilisateur (installation manuelle du nouveau `.apk`).
- Le DNS écoute par défaut sur le **port 53** (bind OK en root ; non enregistré auprès d'ADM,
  donc à autoriser dans ADM Defender si le pare-feu est strict). Tout autre port DNS choisi
  doit être ouvert manuellement dans ADM Defender + redirigé depuis la box.
  Voir [Quel port DNS ?](#quel-port-dns-).
- L'icône du bureau ADM pointe vers le **port 3000** (défini dans `config.json`) : si vous
  changez le port de l'interface web dans AdGuard Home, l'icône ADM ne suivra pas — accédez
  alors directement à `http://<IP_DU_NAS>:<port>`.
- La cohabitation avec le **package Docker officiel** d'AdGuard Home est possible, uniquement
  si les ports (3000, 53, voire 80/443/853 selon votre configuration) sont ajustés de part et d'autre.
- `AdGuard Home` est lancé avec `--no-check-update` : les mises à jour passent exclusivement
  par ce package APKG (pas de `AdGuardHome -s install`, pas de systemd ; le cycle de vie passe
  uniquement par `CONTROL/start-stop.sh` appelé par ADM).

## Sécurité et licence

- **Intégrité** : à chaque build, le sha256 du binaire téléchargé est comparé au fichier
  `checksums.txt` publié par AdGuardTeam sur la release GitHub officielle ; le build échoue
  en cas d'écart. Le binaire n'est jamais committé dans ce dépôt.
- **Licence** : AdGuard Home est un logiciel libre sous **GPL-3.0** — sources upstream :
  <https://github.com/AdguardTeam/AdGuardHome> (texte : <https://www.gnu.org/licenses/gpl-3.0.html>).
  Les nouvelles versions du paquet contiennent le texte GPL intégral récupéré de l’archive
  amont (`LICENSE.AdGuardHome`) et un résumé (`CONTROL/license/en-US.txt`). Les liens par
  version sont indiqués dans [Sources correspondantes](SOURCES.md) et dans les nouvelles releases.
- Ce dépôt ne fait que redistribuer le binaire officiel upstream ; il n'est pas affilié à
  AdGuardTeam ni à ASUSTOR.
- Le service tourne en **root**, comme tout package App Central (écriture dans
  `/usr/local/AppData/adguardhome-native/`, binding des ports réservés). L'interface web
  (`port 3000`) est réservée au groupe **administrators** par défaut
  (`privilege.accessible` dans `config.json`, modifiable dans *Contrôle d'accès → Privilèges d'application*),
  et AdGuard Home exige lui-même un compte administrateur après la configuration initiale.

## Communauté et contribution

- [Contribuer (CONTRIBUTING.md)](CONTRIBUTING.md) : bugs, PR, builds locaux, processus de release
- [Code de conduite (CODE_OF_CONDUCT.md)](CODE_OF_CONDUCT.md) — Contributor Covenant 2.1
- [Signaler une vulnérabilité (SECURITY.md)](SECURITY.md)
- [Licence GPL-3.0](LICENSE)
- [CODEOWNERS](.github/CODEOWNERS) : toute modification du packaging et des workflows de release
  requiert la revue du propriétaire
- Templates d'issues et de PR dans [.github/ISSUE_TEMPLATE](.github/ISSUE_TEMPLATE) et
  [.github/PULL_REQUEST_TEMPLATE.md](.github/PULL_REQUEST_TEMPLATE.md)
