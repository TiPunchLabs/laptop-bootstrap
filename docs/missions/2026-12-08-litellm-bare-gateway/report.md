# Rapport S1 — passerelle LiteLLM vierge (laptop-bootstrap/2026-12-08-litellm-bare-gateway)

Verdict: PARTIAL — tout ce qui est vérifiable hors du poste est VERIFIED (VM de smoke, dépôt) ; la colonne « poste » d'AC1-AC6 attend l'exécution de `make play-litellm` par le propriétaire.
Version: 21f3107 (tête de la PR #77 pour le contenu ; le commit suivant ne fait que renseigner cette ligne)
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
| AC1 | VERIFIED | NOT_VERIFIED (exécution propriétaire) | depuis l'état ancien, une seule exécution sur volume vierge : `exit=0 failed=0`, `readiness_http=200`, `readiness_db_connected=true` (`smoke-6-final-run1.log`, `check-vm-final-run1.txt` ; volume réellement neuf : `smoke-9-final-emptyvol.log`) |
| AC2 | VERIFIED | NOT_VERIFIED | `/model/info` : `model_info_noauth_http=401`, `model_info_auth_http=200` |
| AC3 | VERIFIED | NOT_VERIFIED | `model_info_count=0`, `v1_models_count=0`, `key_list_count=0`, `provider_key_env_count=0` ; diff du rôle : plus aucune variable fournisseur |
| AC4 | VERIFIED | NOT_VERIFIED | `store_model_in_db=true` lu dans `/app/config.yaml` du conteneur ; source v1.109.1 : `proxy_server.py:7195` lit `general_settings.store_model_in_db`, `model_management_endpoints.py:2907,2966` conditionnent `/model/new` (`ac4-source-v1.109.1.txt`). Même mécanisme en v1.112.3 : `proxy_server.py:7299`, `model_management_endpoints.py:3120,3179` (`ac4-source-v1.112.3.txt`). Test d'écriture laissé à Terraform |
| AC5 | VERIFIED | NOT_VERIFIED | 2e exécution `changed=0` ; `docker restart litellm` → prêt en 20 s, `db_volume=litellm_pgdata_v2`, contrôle authentifié 200, `RESULT=PASS` (`check-vm-after-restart.txt`) |
| AC6 | VERIFIED | NOT_VERIFIED | `db_published_ports=0`, `firewall_unit=active`, `firewall_chain_rules=3` (même nombre qu'avant le changement). Restriction LAN/VPN du reverse proxy homelab : hors dépôt, non vérifiable ici |
| AC7 | VERIFIED | — | yamllint 0, ansible-lint 0 (0 échec, 107 fichiers), syntax-check 0, `test/litellm/run-rehearsals.sh` 30 PASS, `bin/check_make_venv_tools.sh` OK, pre-commit sur les fichiers indexés : tous Passed (gitleaks inclus). README : provisionnement, état, reconstruction vs redéploiement, retour arrière, relais Terraform |
| AC-SAFE | VERIFIED (voir §7, incident) | — | snapshot du checkout principal (hors `.worktrees/`) identique avant/après : `eb5c4f2d…` ; aucun secret affiché ; hooks non contournés ; ancien volume intact sur la VM |

## 4. Ancien volume et retour arrière

- Sur la VM : après détachement, `litellm_pgdata users=0`, empreinte de fichiers identique après la 2e exécution et après le redémarrage (`ac0738dd…`).
- Sur le poste : `litellm_pgdata` sera détaché par la première exécution, jamais supprimé (aucune tâche de purge). Suppression : décision manuelle (BACKLOG).
- Procédure (README → « Rollback to the previous volume ») : `git revert -m 1 <merge>` sur une branche, PR, merge, `make play-litellm`, `make litellm-check` (`db_volume=litellm_pgdata` ; `RESULT=FAIL` attendu pour l'ancienne configuration). Répétée sur la VM : clé virtuelle ancienne et 11 modèles revenus (`check-vm-rollback.txt`).

## 5. Pour la mission Terraform

- Version vérifiée : `v1.112.3`, digest d'index `sha256:316c6ca0…c25799` (contrôlé par le rôle à chaque exécution) ; `v1.109.1` (`sha256:11175975…bcb2e9`) si D-LITELLM-VERSION = rester. Les deux prouvées sur la VM avec le même contrôle.
- Accès local : `http://127.0.0.1:4000` sur le poste (joignable en boucle locale malgré l'écoute LAN, vérifié sur la VM).
- Authentification : `Authorization: Bearer <clé maître>` ; clé maître = `vault_litellm_master_key` (copie primaire dans `pass`). La clé n'est jamais affichée par le rôle ni par `make litellm-check`.
- Stockage des modèles en base : `general_settings.store_model_in_db: true`, actif (AC4) ; identifiants chiffrés par `LITELLM_SALT_KEY`, jamais tournée.
- Point de départ : 0 modèle, 0 clé virtuelle, 0 utilisateur (`/user/list`, mesuré sur la VM en v1.112.3) ; préalable = `make play-litellm` réussi puis `make litellm-check` → `RESULT=PASS`.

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
- rien n'a été exécuté sur le poste (règle du projet) ; la VM ne reproduit pas l'historique du poste (données réelles, reverse proxy) ;
- un volume anonyme orphelin existe sur la VM (sonde de module de l'exécuteur), sans effet ; VM laissée allumée (`smoke-down` non autorisé).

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
make litellm-check                  # attendu : RESULT=PASS, db_volume=litellm_pgdata_v2, compteurs 0
# 5. idempotence
make play-litellm                   # attendu : changed=0
# 6. redémarrage + contrôle
docker restart litellm && make litellm-check
# 7. état réseau, sortie filtrée
docker ps --filter name=litellm --format '{{.Names}} {{.Ports}}' | sed -E 's/([0-9]{1,3}\.){3}[0-9]{1,3}/<IP>/g'
sudo iptables -S LITELLM-INGRESS | wc -l; systemctl is-active litellm-firewall.service
docker volume ls --format '{{.Name}}' | grep litellm   # litellm_pgdata et litellm_pgdata_v2
```

Après ces étapes, l'exécuteur complète la colonne « poste » et passe le verdict à PASS si tout est conforme.
