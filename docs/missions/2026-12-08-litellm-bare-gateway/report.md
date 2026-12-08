# Rapport S1 — passerelle LiteLLM vierge (laptop-bootstrap/2026-12-08-litellm-bare-gateway)

Verdict: PASS — AC1-AC7 et AC-SAFE sont VERIFIED, sur la VM comme sur le poste (§3, §11). L'idempotence sur le poste repose sur la capture d'écran du propriétaire, transcrite au §11. Reste hors dépôt : la restriction LAN/VPN du reverse proxy homelab.
Version: __HEAD__ (branche `docs/litellm-bare-gateway-laptop`, sur `main` @ `f76087e`, merge de la PR #77 ; seul le commit suivant, qui renseigne cette ligne, la suit)
Cycles de revue : 3 sur 3 (review-1 et review-2 CHANGES_REQUESTED, review-3 PASS_WITH_RESERVATIONS sur `2063dc6` : F1, F2, F3 fermés ; voir §9 et §10).
Incident d'hygiène (sans fuite) : un appel au script du coffre via `pass` a été déclenché une fois par erreur ; gpg a échoué, rien n'a été déchiffré ni affiché. Détail en §7.

## 1. Responsabilités finales

Rôle Ansible `litellm` (ce dépôt) :
- conteneurs `litellm` et `litellm-db`, images épinglées par digest, réseau `litellm`, volume Postgres `litellm_pgdata_v2` ;
- secrets de démarrage seulement, via les alias du coffre existants : connexion base (`DATABASE_URL`), clé maître, clé de sel (`LITELLM_SALT_KEY`) ;
- `config.yaml` minimal : référence de la clé maître, `store_model_in_db: true`, `disable_env_credential_login: true` ;
- disponibilité locale, sonde `/health/readiness`, contrôle du digest en cours, préflights volume/version majeure Postgres, filtre `LITELLM-INGRESS` + `litellm-firewall.service` (portée homelab inchangée) ;
- contrôle filtré `make litellm-check`.

Mission Terraform suivante : modèles, alias, paramètres par modèle, identifiants fournisseurs, clés virtuelles, utilisateurs (dont un `proxy_admin` pour l'UI), droits des applications. Rien de cela n'est créé ni réconcilié par Ansible.

## 2. Changements et impact sur les anciens clients

Commits sur `feat/litellm-bare-gateway` :
- `0482493` feat(litellm): provision a blank gateway with DB model storage
- `3c12c20` feat(litellm): bump LiteLLM to v1.112.3 (séparé, peut être retiré : voir D-LITELLM-VERSION)

Fichiers : `roles/litellm/{defaults,tasks,templates,meta}`, `roles/litellm/README.md`, `group_vars/all/vars.yml`, `bin/litellm-check.sh` (nouveau), `Makefile` (`litellm-check`), `test/smoke/Vagrantfile` (3 stubs fournisseurs retirés), `CLAUDE.md`, `README.md`, `BACKLOG.md`, fichiers de mission. Coffre non lu, non modifié.

- Retirés du rôle et de `group_vars` : `litellm_model_list` (11 modèles), `litellm_settings` (`drop_params`, `num_retries`, `request_timeout`), `litellm_provider_env` (3 clés fournisseurs). Les 3 entrées `vault_litellm_*_api_key` restent dans le coffre, inutilisées.
- Réglages globaux conservés : `disable_env_credential_login` (sécurité), docs d'API désactivées (sécurité), `PROXY_BASE_URL` (exploitation, vide). Raisons par réglage : README du rôle, tableau « Global settings ».
- Nouveau volume `litellm_pgdata_v2` ; l'ancien `litellm_pgdata` est seulement détaché.
- Défaut trouvé sur la VM et corrigé : un conteneur simplement redémarré gardait les variables retirées (comparaison `env` par défaut du module = ajout seulement). `comparisons: env: strict` sur `litellm` : la première exécution recrée le conteneur sans les clés fournisseurs.
- Mécanismes hérités de la bascule Compose (`bin/litellm-cutover-backup.sh`, `bin/litellm-rollback.sh`, tag `never`) : aucun ne bloque un déploiement sur base neuve, tous conservés tels quels ; la section Cutover du README est marquée historique. Retrait de `never` : décision ultérieure (BACKLOG).

Impact :
- tous les clients échouent après la reconstruction jusqu'à ce que Terraform recrée modèles et clés ;
- les anciennes clés virtuelles ne fonctionnent plus (elles restent dans `litellm_pgdata`) ; la clé maître est inchangée ;
- plus d'injection de clé fournisseur : chaque modèle créé par l'API porte son identifiant (chiffré en base par la clé de sel) ;
- UI d'administration : aucune connexion possible tant qu'aucun utilisateur `proxy_admin` n'existe dans la nouvelle base, car la connexion par identifiants d'environnement est désactivée. L'API avec la clé maître n'est pas affectée. Voie de secours vérifiée en v1.112.3 : `litellm_disable_env_credential_login: false`, puis `make play-litellm` ; la connexion par environnement fonctionne (303), puis on revient à `true` (README → Admin UI login).

## 3. Critères d'acceptation

Preuves dans `~/.local/share/laptop-bootstrap-agent/2026-12-08-litellm-bare-gateway/` (sorties filtrées, adresses masquées). VM : domaine `smoke-litellm-bare-gateway_default`, pilotée depuis le venv de l'hôte par SSH (méthode `docs/guide-smoke-test-vagrant.md` ; le `community.docker` 3.7.0 de la VM ne connaît pas `state: healthy`). État initial reproduit sur la VM avec le code de `e5ddb31` (conteneurs sur `litellm_pgdata`, 11 modèles, une clé virtuelle factice ajoutée pour la répétition du retour arrière).

| AC | VM | Poste | Preuve expurgée (VM) |
|---|---|---|---|
| AC1 | VERIFIED | VERIFIED (§11) | depuis l'état ancien, une seule exécution sur volume vierge : `exit=0 failed=0`, `readiness_http=200`, `readiness_db_connected=true` (`smoke-6-final-run1.log`, `check-vm-final-run1.txt` ; volume réellement neuf : `smoke-9-final-emptyvol.log`) |
| AC2 | VERIFIED | VERIFIED (§11) | `/model/info` : `model_info_noauth_http=401`, `model_info_auth_http=200` ; script de contrôle durci au cycle 1 (F1, F2), revérifié sur la VM (`check-c1-sequence.txt`) |
| AC3 | VERIFIED | VERIFIED (§11) | `model_info_count=0`, `v1_models_count=0`, `key_list_count=0`, `user_list_count=0`, `provider_key_env_count=0` (état final de la VM après le cycle 1, `check-c1-sequence.txt` : le compte utilisateur est revenu à 0 sur `litellm_pgdata_v2`, la sonde UI ayant porté sur un autre volume) ; diff du rôle : plus aucune variable fournisseur |
| AC4 | VERIFIED | VERIFIED (§11) | `store_model_in_db=true` lu dans `/app/config.yaml` du conteneur ; source v1.109.1 : `proxy_server.py:7195` lit `general_settings.store_model_in_db`, `model_management_endpoints.py:2907,2966` conditionnent `/model/new` (`ac4-source-v1.109.1.txt`). Même mécanisme en v1.112.3 : `proxy_server.py:7299`, `model_management_endpoints.py:3120,3179` (`ac4-source-v1.112.3.txt`). Test d'écriture laissé à Terraform |
| AC5 | VERIFIED | VERIFIED : 2e exécution du propriétaire `changed=0 failed=0` (capture d'écran du propriétaire, transcrite) ; redémarrage + contrôle PASS (§11) | 2e exécution `changed=0` ; `docker restart litellm` → prêt, `db_volume=litellm_pgdata_v2`, contrôle authentifié 200, `RESULT=PASS` (`check-vm-after-restart.txt` ; au cycle 1 sur la tête de PR avec le script durci : `smoke-21-c1-idem.log`, `check-c1-sequence.txt`) |
| AC6 | VERIFIED | VERIFIED (§11) | `db_published_ports=0`, `firewall_unit=active`, `firewall_chain_rules=3` (même nombre qu'avant le changement). Restriction LAN/VPN du reverse proxy homelab : hors dépôt, non vérifiable ici |
| AC7 | VERIFIED | — | cycle 1, journaux dans `checks-cycle1/` : yamllint 0, ansible-lint 0, syntax-check 0, `test/litellm/run-rehearsals.sh` 30 PASS, `test/litellm/run-check-tests.sh` 26/26, `bin/check_make_venv_tools.sh` 0, pre-commit 0 (gitleaks, shellcheck, shfmt inclus) ; CI de la PR verte. README : provisionnement, état, reconstruction vs redéploiement, retour arrière (répété littéralement), relais Terraform |
| AC-SAFE | VERIFIED (voir §7, incident) | — | snapshot du checkout principal (hors `.worktrees/`) identique avant/après : `eb5c4f2d…` ; aucun secret affiché ; hooks non contournés ; ancien volume intact sur la VM |

## 4. Ancien volume et retour arrière

- Sur la VM : après détachement, `litellm_pgdata users=0`, empreinte de fichiers identique après la 2e exécution et après le redémarrage (`ac0738dd…`).
- Sur le poste : `litellm_pgdata` sera détaché par la première exécution, jamais supprimé (aucune tâche de purge). Suppression : décision manuelle (BACKLOG).
- Procédure publiée (README → « Rollback to the previous volume », version du cycle 2), en deux étapes.
  - Étape 1, revert dans un worktree séparé tiré de `origin/main`, sans jamais toucher au checkout principal : `git fetch origin`, `git worktree add -b revert/litellm-bare-gateway ../laptop-bootstrap-rollback origin/main`, `uv sync --frozen --python 3.12`, `git revert --no-commit -m 1 <merge>`, `git restore --source=HEAD --staged --worktree -- bin/litellm-check.sh Makefile`, `git commit`, `git push -u origin revert/litellm-bare-gateway`, puis PR et merge.
  - Étape 2, mise à jour du checkout principal : `git switch main`, `git pull --ff-only --autostash`, `make play-litellm`, `sudo bin/litellm-check.sh --rollback`, `git worktree remove ../laptop-bootstrap-rollback`.
- Répétition littérale des commandes publiées (cycle 2, `rollback-rehearsal-c2-git.txt`, `rollback-rehearsal-c2-vm.txt`).
  - Côté git : clone de travail portant les deux modifications locales du propriétaire et les hooks pre-commit du dépôt installés. Seuls le répertoire personnel des deux `cd` et l'identifiant du merge diffèrent ; les merges de PR sont simulés. Toutes les commandes donnent rc=0, et les hooks (gitleaks, ansible-lint, yamllint…) passent sur le commit de revert. Après le pull, les deux modifications locales sont intactes et l'arbre vaut `e5ddb31` plus `bin/litellm-check.sh` et `Makefile`.
  - Côté VM, sur l'arbre de ce checkout mis à jour (pilote venv hôte à la place de `make play-litellm`, contrôle lancé en root) : `failed=0`, puis `--rollback` donne `RESULT=PASS` avec `db_volume=litellm_pgdata`, 11 modèles, l'ancienne clé, `store_model_in_db=false` et `provider_key_env_count=3`. Le worktree est ensuite retiré. Au retour en avant : `changed=0` à la 2e exécution, et `RESULT=PASS` après redémarrage.
## 5. Pour la mission Terraform

- Version vérifiée : `v1.112.3`, digest d'index `sha256:316c6ca0…c25799` (contrôlé par le rôle à chaque exécution) ; `v1.109.1` (`sha256:11175975…bcb2e9`) si D-LITELLM-VERSION = rester. Les deux prouvées sur la VM avec le même contrôle.
- Accès local : `http://127.0.0.1:4000` sur le poste (joignable en boucle locale malgré l'écoute LAN, vérifié sur la VM).
- Authentification : `Authorization: Bearer <clé maître>` ; clé maître = `vault_litellm_master_key` (copie primaire dans `pass`). La clé n'est jamais affichée par le rôle ni par `make litellm-check`.
- Stockage des modèles en base : `general_settings.store_model_in_db: true`, actif (AC4) ; identifiants chiffrés par `LITELLM_SALT_KEY`, jamais tournée.
- Point de départ : 0 modèle, 0 clé virtuelle, 0 utilisateur (`/user/list`, mesuré sur la VM en v1.112.3) ; préalable = `make play-litellm` réussi puis `sudo bin/litellm-check.sh` → `RESULT=PASS`.

## 6. Version LiteLLM

- Épinglage actuel : `v1.109.1` (publiée le 2026-11-12), digest d'index `sha256:11175975…bcb2e9`. Elle a déjà 4 correctifs sur sa propre ligne (`v1.109.2` à `v1.109.5`).
- Dernière stable : `v1.112.3`, publiée le 2026-12-07 à 21:03 UTC. Sources : `gh api repos/BerriAI/litellm/releases/latest` et https://github.com/BerriAI/litellm/releases/tag/v1.112.3. Depuis la v1.84, une version stable est un tag `vX.Y.Z` non marqué prerelease, sans suffixe `-stable` ; les tags `-rc`/`-dev` sont ignorés. Les tags d'image `main-stable` et `latest` pointent sur le même digest.
- Digest : index `sha256:316c6ca078b508527a05db43293262aef49b13b1e018259c7628bfc9f5c25799`, contrôlé sur la VM (le tag se résout vers ce digest, l'image annonce `version=1.112.3`).
- Points des notes de version utiles au rôle, de v1.109.2 à v1.112.3 :
  - aucune exigence de version majeure de Postgres ; Postgres reste en 16 ;
  - aucun renommage de variable d'environnement, aucun nouveau réglage obligatoire ;
  - `/health/readiness` est inchangé (toujours `db`,`status`, sans version) ;
  - v1.112.0 corrige les identifiants de modèles stockés en base renvoyés chiffrés après une rotation de la clé maître avec `LITELLM_SALT_KEY`, ce qui sert directement `store_model_in_db` ;
  - v1.112.0 supprime l'ancienne page de connexion UI par identifiant et mot de passe. Mesuré sur la VM en v1.112.3 : avec la connexion par environnement désactivée, `POST /login` renvoie 401 ; une fois réactivée (voie de secours documentée), il renvoie 303, connexion réussie ; cette première connexion crée un utilisateur `proxy_admin` en base (`ui-probe-env-on.txt`, `ui-probe-env-off.txt`) ;
  - v1.112.0 durcit certains contrôles d'accès (403/401) ;
  - les régressions de v1.112.0 (PgBouncer, `sslmode=verify-ca`) sont corrigées en v1.112.2 et v1.112.3 ; elles ne concernent pas cette installation.
- Preuve VM avec `v1.112.3` : depuis l'état ancien, une exécution sur volume vierge donne `failed=0` ; la 2e exécution donne `changed=0` ; après `docker restart litellm`, le contrôle filtré donne `RESULT=PASS` (0 modèle, 0 clé, `store_model_in_db=true`, `image_pinned=true`) (`check-vm-bump.txt`).
- Non vérifié : la montée de version d'une base v1.109.1 déjà peuplée. Elle n'a pas lieu ici, puisque la reconstruction part d'un volume vierge.

### Décision D-LITELLM-VERSION

- Options :
  - A, passer à `v1.112.3` : garder le commit `3c12c20` ;
  - B, rester en `v1.109.1` : `git revert 3c12c20` avant le merge, ou demander à l'exécuteur de retirer le commit de la PR.
- Recommandation : A.
  - La reconstruction part d'une base vide, c'est donc le seul moment sans migration de données.
  - Terraform va écrire contre l'API de cette version.
  - v1.112.0 corrige le chiffrement des identifiants stockés en base.
  - v1.109.1 a déjà 4 correctifs de retard.
- Conséquences et réserve :
  - La version a moins d'un jour à la date du rapport, et la ligne 1.112 a eu deux correctifs de régression en une semaine.
  - Si une régression apparaît, le retour en `v1.109.1` sur une base créée en v1.112.3 n'est pas garanti, car le schéma Prisma n'est jamais rétrogradé. Le repli sûr est alors un nouveau volume vierge, ce qui reste acceptable tant que Terraform n'a rien créé.
  - Ce choix n'est pas bloquant pour le merge.

## 7. Hygiène, délégations, limites

Incident : `bin/check_make_venv_tools.sh` (qui exécute `make lint-ansible`) a été lancé une fois sans le fichier de mot de passe factice. ansible-lint a appelé `bin/ansible-vault-pass.sh` → `pass` ; gpg a échoué (`Cannot allocate memory`). Rien n'a été déchiffré ni affiché ; aucune rotation nécessaire. Toutes les commandes suivantes passent par un wrapper qui pose le fichier factice. Note annexe : l'agent gpg du poste est peut-être dans l'état « Cannot allocate memory » connu (correctif propriétaire : `gpgconf --kill all`).

Délégations :
- recherche de version LiteLLM (releases GitHub, digests ghcr.io, notes de version) : sous-agent Sonnet ; digests recontrôlés par l'exécuteur sur la VM ;
- vérifications du dépôt (yamllint, ansible-lint, syntax-check, rehearsals, venv-tools, pre-commit) : sous-agent Haiku, via le wrapper ; journaux recontrôlés par l'exécuteur.
- Exécuteur : Claude Opus 5.5 (`claude-opus-5-5`).

Références restantes à `litellm_pgdata` hors rôle : `bin/litellm-cutover-backup.sh`, `bin/litellm-rollback.sh` et leurs doubles de test (époque Compose, conservés volontairement).

Limites :
- avant le merge, rien n'a été exécuté sur le poste (règle du projet). Après le merge : uniquement des lectures, le contrôle filtré et un `docker restart litellm` à la demande du pilote (§11) ; aucun `make play*` ; la VM ne reproduit pas l'historique du poste (données réelles, reverse proxy) ;
- un volume anonyme orphelin existe sur la VM (sonde de module de l'exécuteur), sans effet ; VM laissée allumée (`smoke-down` non autorisé) ;
- cycle 1 : la résolution DNS de la VM via la passerelle libvirt a cessé de fonctionner (l'hôte résout normalement). Contournement limité à la VM et non persistant : `resolvectl dns <interface> 1.1.1.1`. Aucun changement sur le poste ;
- le cas `RESULT=INCOMPLETE` (sans root) est prouvé par les tests à doublures, pas sur la VM, où le contrôle tourne en root.

## 8. Séquence pour le propriétaire

Répétée dans un clone de travail reproduisant l'état local (changement du coffre + ligne vide dans `roles/litellm/tasks/main.yml`) : `git pull` simple est refusé, `--autostash` passe et conserve les deux changements.

```bash
# 1. merger la PR #77 sur GitHub (propriétaire)
# 2. checkout principal (branche docs/audit-litellm, changements locaux conservés)
cd ~/Workspace/02-infrastructure/local/laptop-bootstrap
git switch main
git pull --ff-only --autostash      # réapplique le changement du coffre et la ligne vide
git status --short                  # attendu : M group_vars/all/vault/main.yml, M roles/litellm/tasks/main.yml
# 3. reconstruction (une fois) : nouveau volume, ancien détaché
make play-litellm                   # attendu : failed=0, changed>0
# 4. contrôle filtré (exécutable par l'exécuteur ensuite)
make litellm-check                  # sans root : RESULT=INCOMPLETE (exit 2), chaîne du filtre non lue ; db_volume=litellm_pgdata_v2, compteurs 0
sudo bin/litellm-check.sh           # attendu : RESULT=PASS (observation complète)
# 5. idempotence
make play-litellm                   # attendu : changed=0
# 6. redémarrage + contrôle
docker restart litellm && sudo bin/litellm-check.sh   # attendu : RESULT=PASS
# 7. état réseau, sortie filtrée
docker ps --filter name=litellm --format '{{.Names}} {{.Ports}}' | sed -E 's/([0-9]{1,3}\.){3}[0-9]{1,3}/<IP>/g'
sudo iptables -S LITELLM-INGRESS | wc -l; systemctl is-active litellm-firewall.service
docker volume ls --format '{{.Name}}' | grep litellm   # litellm_pgdata et litellm_pgdata_v2
```

Après ces étapes, l'exécuteur complète la colonne « poste » et passe le verdict à PASS si tout est conforme.

## 9. Corrections cycle 1

Revue Codex `review-1.md` : CHANGES_REQUESTED sur `487f9af`. Commits `b6a9df6` puis `f68c8ed`, poussés sans force ; le bump v1.112.3 reste le commit séparé `3c12c20`.

| Constat | Correction | Preuve |
|---|---|---|
| F1 traçage hérité (`bash -x`, `SHELLOPTS`) pouvant afficher la clé | `bin/litellm-check.sh` désactive d'abord le traçage (`set +xv`, `unset BASH_XTRACEFD`), avant toute manipulation de secret | `test/litellm/run-check-tests.sh` avec une clé synthétique construite à l'exécution, jamais la vraie. Trois cas sans fuite sur stdout et stderr : `bash -x`, `SHELLOPTS` exporté avec xtrace, `BASH_XTRACEFD` vers un fichier. Un cas témoin prouve qu'une lecture tracée non protégée afficherait la clé |
| F2 échecs d'inspection comptés comme succès | Chaque commande conserve son code de sortie (`cmd` → `error`) ; le montage DB est exigé (`missing`/`error` = échec) ; les comptes doivent être des entiers ; liste des ports via `docker inspect` avec contrôle du code. Filtre attendu seulement si le port quitte la boucle locale. Chaîne illisible sans root : `RESULT=INCOMPLETE` (exit 2), jamais PASS | 19 cas d'échec à doublures, un par chemin : conteneur arrêté, JSON invalide, champ absent, accès sans auth ouvert, exec en échec, montage absent, inspect en échec, port publié, liste des ports en échec, liaisons illisibles, unité inactive, image non épinglée. S'y ajoutent les cas PASS, INCOMPLETE et `--rollback`, soit 26/26 (`checks-cycle1/check-tests.log`). Sur la VM, ce contrôle a trouvé un défaut réel (`store_model_in_db=error` sur l'ancienne configuration : pas de binaire `test` dans l'image), corrigé dans `f68c8ed` |
| F3 retour arrière dont la commande de validation disparaît | Procédure en worktree séparé : revert du merge, conservation de `bin/litellm-check.sh` et du `Makefile`, validation par `bin/litellm-check.sh --rollback` (attentes de l'ancienne configuration) | Répétition littérale (git + VM), §4 |

Autres réserves traitées : compte utilisateur final mesuré (0) ; journaux des vérifications du dépôt et de la répétition désormais dans le dossier de preuves ; toutes les commandes du dépôt passent par le wrapper au fichier de mot de passe factice (aucune occurrence de gpg, `pass` ou du script du coffre dans les journaux du cycle 1).

## 10. Corrections cycle 2

Revue Codex `review-2.md` : CHANGES_REQUESTED sur `42b7489` (F1 fermé ; F2 et F3 partiellement ouverts). Commit `28f4efb`, poussé sans force ; le bump v1.112.3 reste le commit séparé `3c12c20`.

| Constat | Correction | Preuve |
|---|---|---|
| F2 statut de sortie de curl ignoré ; champs de catalogue non listes comptés comme 0 | `get` conserve le code de sortie de curl : un échec de transfert donne `CODE=000` et un corps vide, quoi qu'ait été capturé. Le corps doit être un objet JSON, et `data`, `keys`, `users` doivent être des listes ; une chaîne, un objet, `null` ou un nombre donne `parse_error`, donc `RESULT=FAIL` | 23 nouveaux cas, 49/49 (`checks-cycle2/check-tests.log`) : échec de transfert (exit 28 avec corps et statut valides) sur chaque route (readiness, model/info, v1/models, key/list, user/list) ; types `str`/`obj`/`null`/`num` sur chaque route de liste ; readiness en liste et `db` null. La même suite lancée contre le script précédent (`42b7489`) échoue sur 13 cas, ce qui prouve qu'elle détecte les défauts signalés (`check-tests-vs-previous-script.txt`) |
| F3 README encore « en place » dans le checkout principal, différent de la répétition | README : exactement la procédure en worktree séparé (étape 1), puis la mise à jour du checkout principal avec le même schéma `--autostash` que le §8 (étape 2) ; report §4 aligné mot pour mot | Répétition littérale des commandes publiées, git avec hooks puis VM (§4) |

Vérifications du dépôt du cycle 2 (`checks-cycle2/`, via le wrapper au mot de passe factice) : yamllint, ansible-lint, syntax-check, rehearsals 30/30, check-tests 49/49, venv-tools, pre-commit : exit 0 ; aucune occurrence de gpg, `pass` ou du script du coffre.

## 11. Colonne « poste » (après le merge, 2026-12-08)

Contexte : PR #77 mergée par le propriétaire (`f76087e`). Checkout principal sur `main` @ `f76087e` ; la modification locale du coffre et l'entrée de stash (ligne vide) du propriétaire n'ont pas été touchées. Le propriétaire a lancé `make play-litellm` deux fois. L'exécuteur n'a lancé aucun play. Preuves dans `~/.local/share/laptop-bootstrap-agent/2026-12-08-litellm-bare-gateway/laptop/` (sorties filtrées, adresses masquées).

Application de `f76087e` (lectures ciblées par `docker inspect -f` ; aucun inspect complet) :
- `litellm` recréé le 2026-12-08 à 16:21:42Z et `litellm-db` à 16:21:22Z, donc pendant la 1re exécution du propriétaire. Avant cette exécution, les deux conteneurs dataient du 6 et du 30 novembre.
- Image `ghcr.io/berriai/litellm@sha256:316c6ca0…` (digest épinglé de v1.112.3). Version lue dans le conteneur : `1.112.3`. Postgres : `postgres@sha256:81e77a48…`.
- `litellm-db` monte `litellm_pgdata_v2`. L'ancien `litellm_pgdata` existe toujours (créé le 2026-11-16), et aucun conteneur ne l'utilise (`old_volume_users=0`).
- `/app/config.yaml` : `store_model_in_db: true` présent, aucune clé `model_list:`.

Contrôles (`sudo -n bin/litellm-check.sh` depuis le checkout principal ; `sudo` sans invite disponible) :

| Contrôle | Résultat | Preuve |
|---|---|---|
| après les deux exécutions du propriétaire | `RESULT=PASS` (exit 0) : readiness 200, DB connectée, `/model/info` 401 sans clé et 200 avec, modèles 0, `v1/models` 0, clés 0, utilisateurs 0, `store_model_in_db=true`, `provider_key_env_count=0`, `image_pinned=true`, `db_volume=litellm_pgdata_v2`, `db_published_ports=0`, `firewall_unit=active`, `firewall_chain_rules=3` | `check-1-after-owner-runs.txt` |
| `docker restart litellm`, puis contrôle | prêt en 30 s environ ; `RESULT=PASS` avec les mêmes valeurs | `check-2-after-restart.txt` |
| état réseau filtré (sous-agent Haiku, lecture seule) | 4000 en écoute sur une seule adresse (exposition LAN voulue pour le reverse proxy homelab) ; `litellm-db` ne publie aucun port et rien n'écoute sur 5432 ; `litellm-firewall` actif et activé ; chaîne `LITELLM-INGRESS` de 3 lignes (cibles DROP et RETURN), référencée une fois depuis `DOCKER-USER` ; réseau `litellm` = `litellm` + `litellm-db` ; liveliness 200 | `network-status.txt` |

Idempotence (AC5) : preuve fournie par le propriétaire, non capturée par l'exécuteur. `ansible.cfg` n'a pas de `log_path`. Le propriétaire a transmis via le pilote une capture d'écran de sa 2e exécution de `make play-litellm`, sur `main`. Elle est copiée hors git : `laptop/owner-run2-recap.png`, sha256 commençant par `99f87a73`. L'exécuteur l'a lue et la transcrit :
- `PLAY RECAP` → `local : ok=46 changed=0 unreachable=0 failed=0 skipped=12 rescued=0 ignored=0` ;
- dernière tâche le mardi 08 décembre 2026 à 13:15:01 -0400 (17:15:01Z), entre la 1re exécution (conteneurs recréés à 16:21Z) et le premier contrôle de l'exécuteur (17:16:39Z) ;
- `Playbook run took 0 days, 0 hours, 0 minutes, 19 seconds`.

Les dates de création des conteneurs (16:21Z) concordent : la 2e exécution ne les a pas recréés. `ok=46` sur le poste contre `ok=47` sur la VM : hôtes différents, sans effet sur le critère.

Hors dépôt et non vérifiable ici : la restriction LAN/VPN appliquée par le reverse proxy homelab.

Délégation de cette étape : état réseau filtré (sous-agent Haiku, lecture seule, sortie masquée puis recontrôlée par l'exécuteur). Exécuteur : Claude Opus 5.5.
