# Politique de sécurité

## Signaler une vulnérabilité

Merci de **ne pas ouvrir d'issue publique** pour une faille de sécurité.

- De préférence : utiliser **« Report a vulnerability »** (private vulnerability reporting)
  dans l'onglet **Security** du dépôt, si activé.
- Sinon : écrire à **nathan-mittelette@users.noreply.github.com** avec le préfixe
  `[security] adguard-home-native`.

Vous recevrez un accusé de réception sous 72 h. Merci de nous laisser un délai raisonnable
(90 jours par défaut) pour publier un correctif avant toute divulgation publique.

## Périmètre

Ce dépôt couvre le **packaging** (scripts `apkg/CONTROL/`, pipeline CI, `build.sh`,
chemins d'installation ADM). Les vulnérabilités **d'AdGuard Home lui-même** (binaire
upstream) sont à signaler upstream : <https://github.com/AdguardTeam/AdGuardHome/security>.

## Bonnes pratiques de ce dépôt

- Le binaire upstream n'est **jamais committé** : il est téléchargé à chaque build depuis
  les releases GitHub officielles d'AdGuardTeam et son **sha256 est vérifié** contre le
  `checksums.txt` publié upstream (le build échoue en cas d'écart).
- Aucun secret n'est requis par la pipeline (utilise uniquement le `GITHUB_TOKEN` standard).
- Les scripts de cycle de vie ne tuent que l'instance du package (vérification via
  `/proc/<pid>/exe`) : jamais une autre instance d'AdGuard Home (ex: conteneur Docker).

## Versions supportées

| Version | Supportée |
|---|---|
| dernière release (`v*.r1`) | ✅ |
| releases antérieures | ❌ (mettez à jour via le nouveau `.apk`) |

La version embarquée d'AdGuard Home est indiquée dans le tag de release (`v<version>.r1`)
et dans `apkg/CONTROL/changelog.txt` du package.
