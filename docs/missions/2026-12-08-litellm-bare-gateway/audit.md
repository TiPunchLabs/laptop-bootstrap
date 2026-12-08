# Audit documentaire — installation et configuration de LiteLLM

Périmètre : fichiers versionnés du dépôt au commit `e5ddb31`. Lecture seule, aucun runtime interrogé (ni Docker, ni base, ni API), aucun playbook ni script exécuté, aucun secret lu ou déchiffré. Les fichiers susceptibles de contenir des valeurs réelles (`group_vars/all/vars.yml`) n'ont été examinés que par extraction filtrée (noms de variables, types, catégories réseau). Le coffre `group_vars/all/vault/main.yml` n'a pas été ouvert.

Légende utilisée dans tout le rapport :

- FAIT : déclaré dans le dépôt, avec sa source.
- DÉDUCTION : conclusion tirée du code, non vérifiée sur le poste.
- À CONFIRMER : nécessite une vérification sur le poste ou une source externe non consultée.

## 1. Résumé

- LiteLLM est déployé par le rôle Ansible `litellm` sous forme de deux conteneurs Docker gérés par `community.docker` (pas de fichier compose) : le proxy `litellm` et sa base `litellm-db` (Postgres).
- Version déclarée : image publique `ghcr.io/berriai/litellm`, tag `v1.109.1`, épinglée par digest ; mise à jour uniquement par modification manuelle du couple tag + digest.
- La configuration (`config.yaml`) est générée par Ansible à chaque exécution ; les clés fournisseurs et la clé de gestion passent par des variables d'environnement alimentées depuis Ansible Vault. La base Postgres repose sur un volume Docker nommé, adopté et jamais recréé.
- Réseau : la configuration du poste déclare une publication sur toutes les interfaces, restreinte par un filtre `DOCKER-USER` à une liste de sources de catégorie « interface privée ». Le filtrage LAN / Internet final dépend d'un reverse proxy situé hors de ce dépôt.
- Clés virtuelles : aucune automatisation de création des clés virtuelles n'est identifiable dans les sources examinées. Leur création manuelle reste à confirmer.
- Pour Terraform : version, endpoint local et mécanisme d'authentification de gestion sont identifiables dans le dépôt ; la compatibilité d'un provider Terraform avec `v1.109.1`, l'accès à la master key depuis Terraform et la gestion de l'état Terraform (qui contiendrait des secrets) restent à établir.

## 2. Chaîne de déploiement

```
make play-litellm                         Makefile:50, Makefile:63  (TAGS=litellm)
  └─ ansible-playbook playbook.yml --tags litellm
       └─ playbook.yml : hosts local, become: true, rôle bootstrap
            └─ roles/bootstrap/tasks/main.yml:159-167
                 include_role litellm, tags [litellm, never] (+ apply: tags: litellm)
                 ├─ dépendance meta : rôle docker          roles/litellm/meta/main.yml:18-19
                 └─ roles/litellm/tasks/main.yml
                      1. asserts paramètres               :2-27
                      2. asserts secrets (no_log)         :32-49
                      3. apt python3-requests             :52-55
                      4. pull images par digest           :58-64
                      5. réseau bridge "litellm"          :66-69
                      6. préflight volume partagé         :74-89
                      7. préflight version majeure PG     :106-143
                      8. volume Postgres (present)        :147-150
                      9. /etc/litellm + config.yaml.j2    :152-167
                     10. conteneur litellm-db (healthy)   :172-200
                     11. filtre LAN si non-loopback       :203-219 (rôle docker_port_filter, present)
                     12. conteneur litellm                :226-258
                     13. attente /health/readiness        :262-274
                     14. vérif image en cours = digest    :277-303
                     15. retrait du filtre si loopback    :306-313 (docker_port_filter, absent)
```

FAIT : le tag `never` (`roles/bootstrap/tasks/main.yml:167`) exclut LiteLLM d'une exécution non taguée ; seul `--tags litellm` (cible `make play-litellm`) le déploie. Le commentaire `roles/bootstrap/tasks/main.yml:155-158` prévoit de retirer `never` après la bascule depuis l'ancienne pile compose.

FAIT : scripts annexes exécutés par le propriétaire, hors Ansible : `bin/litellm-cutover-backup.sh` (sauvegarde avant bascule) et `bin/litellm-rollback.sh` (retour à l'ancienne pile compose). Tests de flux de contrôle avec doublures dans `test/litellm/`.

## 3. Question 1 — Installation

Point d'entrée Ansible :

- FAIT : `playbook.yml` applique le rôle `bootstrap`, qui inclut `litellm` (`roles/bootstrap/tasks/main.yml:159-167`). Cible Make : `play-litellm` (`Makefile:50`, `Makefile:63`).
- FAIT : le rôle dépend du rôle `docker` (`roles/litellm/meta/main.yml:18-19`).

Rôles, tâches et templates :

- FAIT : un seul fichier de tâches, `roles/litellm/tasks/main.yml` (313 lignes), un seul template, `roles/litellm/templates/config.yaml.j2`.
- FAIT : le rôle interne `docker_port_filter` est importé deux fois (`tasks/main.yml:203-219` en mode `present`, `:306-313` en mode `absent`).
- FAIT : conteneurs créés par `community.docker.docker_container` : `litellm-db` (`tasks/main.yml:172-200`) puis `litellm` (`:226-258`).

Image et stratégie de version :

- FAIT : image `ghcr.io/berriai/litellm`, `litellm_version: v1.109.1`, `litellm_image_digest` au format `sha256:<64 hex>` (`roles/litellm/defaults/main.yml:5-7`).
- FAIT : base `postgres`, tag `16.16-alpine3.24`, digest épinglé (`defaults/main.yml:9-12`).
- FAIT : le conteneur est créé par référence `image@digest` uniquement (`roles/litellm/vars/main.yml:9-10`) ; le tag sert aux assertions (`tasks/main.yml:5-8`) et à la documentation.
- FAIT : en fin d'exécution, le rôle vérifie que le conteneur exécute bien l'image épinglée, car `/health/readiness` ne renvoie pas de version en `v1.109.1` (`tasks/main.yml:276-303`).
- FAIT : `group_vars/all/vars.yml` ne surcharge ni `litellm_version` ni `litellm_image_digest` (extraction filtrée : 0 occurrence). La version effective déclarée est donc celle du rôle.

Mise à jour :

- FAIT : procédure manuelle décrite dans `roles/litellm/README.md:360-376` : sauvegarde, lecture des notes de version, modification conjointe du tag et du digest (défaut du rôle via PR ou `group_vars`), `make play-litellm` deux fois (le second doit donner `changed=0`). Pour Postgres, même version majeure ou dump/restore.
- FAIT : `pull: missing` / `not_present` et aucun Watchtower : rien ne change tant que les épinglages ne changent pas (`README.md:376`, `tasks/main.yml:58-64`).
- À CONFIRMER : la version réellement en cours d'exécution sur le poste (non vérifiable sans inspecter le runtime).

## 4. Question 2 — Configuration et persistance

Acheminement des paramètres, modèles et fournisseurs :

- FAIT : `config.yaml` est rendu depuis `config.yaml.j2` vers `/etc/litellm/config.yaml` (`tasks/main.yml:160-167`, `vars/main.yml:12`), puis monté en lecture seule dans le conteneur sur `/app/config.yaml` (`tasks/main.yml:240-244`) ; le conteneur démarre avec `--config /app/config.yaml --port 4000` (`:235`).
- FAIT : le template ne contient que trois sections : `model_list` (variable `litellm_model_list`), `litellm_settings` (variable `litellm_settings`) et `general_settings` avec `master_key: os.environ/LITELLM_MASTER_KEY`, plus `disable_env_credential_login` si activé (`templates/config.yaml.j2:3-8`).
- FAIT : sur ce poste, `litellm_model_list` déclare 11 entrées (`group_vars/all/vars.yml:55-80`) : 3 modèles Anthropic, 2 DeepSeek, 3 Groq, et 3 modèles `ollama_chat/` joints via la passerelle hôte Docker (`host.docker.internal`, résolu par `etc_hosts: host-gateway`, `tasks/main.yml:245-246`).
- FAIT : les clés des 8 modèles cloud sont déclarées sous forme de référence `os.environ/<NOM>` (`ANTHROPIC_API_KEY`, `DEEPSEEK_API_KEY`, `GROQ_API_KEY`), pas de valeur littérale (extraction filtrée, `group_vars/all/vars.yml:57-73`).
- FAIT : `litellm_settings` déclare `drop_params: true`, `num_retries: 2`, `request_timeout: 600` (`group_vars/all/vars.yml:81-84`) ; trois modèles Groq ont un `additional_drop_params` (`:68`, `:71`, `:74`).
- FAIT : variables d'environnement passées au conteneur (`tasks/main.yml:247-257`) : `LITELLM_MASTER_KEY`, `LITELLM_SALT_KEY`, `DATABASE_URL` (construit à partir de l'utilisateur, du mot de passe, du nom du conteneur DB et du nom de base), `UI_USERNAME`/`UI_PASSWORD` sauf si `litellm_disable_env_credential_login`, `PROXY_BASE_URL` si non vide, `NO_DOCS`/`NO_REDOC`/`NO_OPENAPI` si `litellm_disable_api_docs`, puis le contenu de `litellm_provider_env`.
- FAIT : sur ce poste, `litellm_disable_env_credential_login: true` (`group_vars/all/vars.yml:90`) : la connexion UI par identifiants d'environnement est désactivée, l'UI repose sur un administrateur en base (`README.md:302-338`).
- FAIT : le conteneur applicatif est redémarré si `config.yaml` ou le conteneur DB a changé (`tasks/main.yml:232`).

Base de données et volumes :

- FAIT : Postgres dans un conteneur dédié, jamais publié, sur un réseau bridge défini par l'utilisateur `litellm` (`defaults/main.yml:16-18`, `tasks/main.yml:172-200`, `README.md:20-23`).
- FAIT : données dans un volume Docker nommé monté sur `/var/lib/postgresql/data` (`tasks/main.yml:184-187`). Défaut du rôle `litellm-db` ; sur ce poste surchargé en `litellm_pgdata` (`group_vars/all/vars.yml:52`), volume hérité de l'ancienne pile compose et adopté tel quel (`README.md:14-16`).
- FAIT : préflights avant tout démarrage : refus si un autre conteneur utilise le volume (`tasks/main.yml:74-89`) ; refus si la version majeure de Postgres du répertoire de données diffère de celle de l'image (`:106-143`).
- FAIT : `POSTGRES_PASSWORD` n'initialise qu'un répertoire vide ; sur un volume adopté, il doit égaler le mot de passe existant, ce que la sonde de readiness prouve (`tasks/main.yml:169-171`, `README.md:104-106`).

Recréé au déploiement / destiné à persister :

| Élément | Comportement | Source |
|---|---|---|
| `/etc/litellm/config.yaml` | réécrit depuis le template à chaque exécution | `tasks/main.yml:160-167` |
| Conteneurs `litellm`, `litellm-db` | recréés si image, env ou paramètres changent | `tasks/main.yml:172-258` |
| Variables d'environnement (secrets, clés fournisseurs) | réinjectées depuis le coffre à chaque exécution | `tasks/main.yml:247-257` |
| Réseau `litellm` | créé si absent | `tasks/main.yml:66-69` |
| Filtre LAN (chaîne, unité systemd, script) | installé ou retiré selon l'adresse d'écoute | `tasks/main.yml:203-219`, `:306-313` |
| Volume Postgres | créé si absent, jamais recréé ni supprimé | `tasks/main.yml:145-150` |
| Contenu de la base (clés virtuelles, utilisateurs, dépenses, éventuels modèles/identifiants ajoutés via l'API ou l'UI) | persiste dans le volume | DÉDUCTION, cohérente avec `README.md:257` et la note de conception sur le stockage des clés virtuelles |

- DÉDUCTION : les modèles définis dans `config.yaml` sont gérés par Ansible ; ceux éventuellement ajoutés via l'UI ou l'API seraient stockés en base et ne sont pas réconciliés par Ansible.
- FAIT : `LITELLM_SALT_KEY` ne doit jamais changer une fois des identifiants ou modèles stockés en base (`README.md:101-103`).

## 5. Question 3 — Réseau

Écoute dans le conteneur :

- FAIT : port conteneur 4000 (`vars/main.yml:6`, `tasks/main.yml:235`). L'adresse d'écoute interne au conteneur n'est pas fixée explicitement par le dépôt. DÉDUCTION : comportement par défaut de l'image ; À CONFIRMER.
- FAIT : Postgres n'a aucun port publié ; il n'est joignable que sur le réseau bridge `litellm` (`README.md:23`, `:296`).

Publication Docker côté hôte :

- FAIT : publication `litellm_bind_address:litellm_host_port` vers le port conteneur 4000 (`tasks/main.yml:238-239`), port hôte 4000 par défaut (`defaults/main.yml:34`).
- FAIT : défaut du rôle : boucle locale (`defaults/main.yml:30-33`).
- FAIT : surcharge sur ce poste (`group_vars/all/vars.yml:87-88`, extraction filtrée) : adresse d'écoute de catégorie « toutes interfaces », sources autorisées de catégorie « interface privée ».
- FAIT : dès que l'adresse n'est pas en `127.*`, le rôle exige une liste de sources non vide (`tasks/main.yml:14`) et installe avant le conteneur un filtre `DOCKER-USER` (chaîne `LITELLM-INGRESS`, unité `litellm-firewall.service`) qui n'admet que ces sources (`tasks/main.yml:202-219`, `vars/main.yml:2-5`, `README.md:276-283`).

Reverse proxy :

- FAIT : aucun reverse proxy n'est déployé par ce dépôt. Le README indique que l'exposition LAN sert un reverse proxy de l'infrastructure homelab, et que la distinction LAN / Internet est faite par ce proxy, dans un dépôt séparé (`README.md:5-7`, `:293-296`).

Portée effective :

- DÉDUCTION : portée déclarée = toutes interfaces, filtrée par source au niveau `DOCKER-USER`. L'accès direct est donc limité aux sources autorisées (catégorie privée).
- À CONFIRMER : la limitation au seul LAN ne peut pas être confirmée par ce dépôt. Le filtre voit l'adresse du reverse proxy pour toute requête relayée et ne peut pas distinguer un client LAN d'un client Internet (`README.md:293-296`) ; la restriction effective dépend de la configuration du reverse proxy, hors périmètre. L'état réel du filtre (chaîne chargée, unité activée) n'a pas été inspecté.
- À CONFIRMER : comportement du filtre vis-à-vis du trafic local au poste. DÉDUCTION : le rôle sonde lui-même `/health/readiness` via la boucle locale lorsque l'écoute est « toutes interfaces » (`vars/main.yml:14-15`, `tasks/main.yml:262-274`), ce qui suppose que ce chemin fonctionne.

Points de surface déclarés :

- FAIT : documentation d'API désactivée par défaut (`NO_DOCS`, `NO_REDOC`, `NO_OPENAPI`, `defaults/main.yml:54-55`). Certaines routes restent publiques par conception (santé, login, paramètres UI, `/routes`) ; inventaire dans `docs/missions/2026-11-28-litellm-local/design.md` §8.2 (`README.md:340-345`).

## 6. Question 4 — Gestion des clés

Clés fournisseurs (Anthropic, DeepSeek, Groq) :

- Fourniture — FAIT : stockées chiffrées dans Ansible Vault sous `vault_litellm_anthropic_api_key`, `vault_litellm_deepseek_api_key`, `vault_litellm_groq_api_key`, exposées via le dictionnaire `litellm_provider_env` (`group_vars/all/vars.yml:47-50`, `README.md:82-91`).
- Injection — FAIT : variables d'environnement `ANTHROPIC_API_KEY`, `DEEPSEEK_API_KEY`, `GROQ_API_KEY` du conteneur (`tasks/main.yml:257`), référencées par `os.environ/<NOM>` dans `model_list`. Aucune valeur dans `config.yaml` (`templates/config.yaml.j2:1-2`).
- FAIT : les modèles Ollama n'ont pas de clé fournisseur déclarée.
- FAIT : la source primaire des secrets est un gestionnaire de mots de passe local, le coffre en étant une copie ; l'insertion et la rotation sont des procédures manuelles du propriétaire (`README.md:112-126`).

Clé de gestion de la passerelle (master key) :

- Fourniture — FAIT : `vault_litellm_master_key` → alias `litellm_master_key` (`group_vars/all/vars.yml:42`).
- Injection — FAIT : variable `LITELLM_MASTER_KEY` (`tasks/main.yml:248`), référencée par `general_settings.master_key: os.environ/LITELLM_MASTER_KEY` (`templates/config.yaml.j2:5`).
- Contrôle — FAIT : le rôle exige un préfixe `sk-` et échoue fermé si la clé est absente, car sans master key LiteLLM fonctionnerait sans authentification (`tasks/main.yml:29-49`).
- FAIT : la master key a été conservée identique lors de la bascule depuis la pile compose, car des clients l'utilisent (`README.md:101-103`).
- Secrets voisins, même mécanisme : `LITELLM_SALT_KEY` (chiffrement des identifiants stockés en base, jamais tourné), mot de passe Postgres (dans `DATABASE_URL`), identifiants UI (`UI_USERNAME`/`UI_PASSWORD`, non transmis sur ce poste car `litellm_disable_env_credential_login: true`).
- FAIT : LiteLLM n'ayant pas de variante `_FILE`, ces secrets sont visibles par `docker inspect` (root et groupe docker) ; risque accepté et documenté (`README.md:108-110`). Toutes les tâches qui les manipulent sont en `no_log`.

Clés virtuelles des applications :

- Aucune automatisation de création des clés virtuelles n'est identifiable dans les sources examinées. Leur création manuelle reste à confirmer.
- FAIT : la documentation présuppose leur existence : la procédure de bascule vérifie qu'un appel par famille de fournisseurs réussit avec une clé virtuelle et que la liste des clés en compte 8 (`README.md:184-186`, `:204-205`).
- FAIT : elles sont stockées en base sous forme hachée et ne dépendent ni de la master key ni de la salt key (`docs/missions/2026-11-28-litellm-local/design.md:302-303`).
- DÉDUCTION : elles persistent dans le volume Postgres et ne sont ni créées, ni modifiées, ni supprimées par Ansible.
- FAIT : la seule interaction outillée avec l'API de gestion dans le dépôt est un exemple de commande manuelle documentée (modification du rôle d'un utilisateur avec la master key saisie sans affichage, `README.md:316-323`).

## 7. Question 5 — Préparation de Terraform

Établi dans le dépôt :

- Version de LiteLLM : `v1.109.1`, épinglée par digest (`defaults/main.yml:6-7`), sans surcharge locale.
- Endpoint local : port hôte 4000 ; le rôle calcule lui-même une URL de sonde côté hôte (`vars/main.yml:13-15`), qui pointe vers la boucle locale quand l'écoute est « toutes interfaces ». DÉDUCTION : un Terraform exécuté depuis le poste pourrait cibler la boucle locale sur le port 4000.
- Authentification de gestion : master key (`LITELLM_MASTER_KEY`) au format `sk-…`, détenue dans le coffre Ansible et dans le gestionnaire de mots de passe local. Les routes de gestion des clés exigent une clé (`design.md:644`, `:655`).
- Chevauchement avec Ansible : DÉDUCTION — aucun chevauchement direct sur les clés virtuelles, Ansible ne les gère pas. Ansible gère en revanche `config.yaml` (modèles, `general_settings`) : si Terraform gérait aussi des modèles via l'API, il y aurait deux sources de vérité.
- FAIT : un document de conception mentionne une proposition distincte d'hébergement LiteLLM sur l'infrastructure homelab, installée par Terraform + Ansible d'un autre dépôt, avec budgets et clés virtuelles par profil (`design.md:791-800`). C'est un risque de chevauchement de périmètre à arbitrer avant de décider où gérer les clés.

À vérifier avant d'écrire du Terraform :

- Provider Terraform LiteLLM : existence, maintenance, et compatibilité avec l'API de `v1.109.1`. Aucune source externe n'a été consultée pendant cet audit. À CONFIRMER.
- Joignabilité de l'endpoint en boucle locale depuis le poste, compte tenu du filtre `DOCKER-USER`. À CONFIRMER sur le poste.
- Moyen de fournir la master key à Terraform sans l'écrire en clair (par exemple une variable d'environnement alimentée par le gestionnaire de mots de passe, mécanisme déjà utilisé par le dépôt pour d'autres outils selon `CLAUDE.md`). À CONFIRMER.
- Backend d'état Terraform : la valeur d'une clé virtuelle générée serait vraisemblablement stockée dans l'état ; son emplacement et son chiffrement doivent être décidés. À CONFIRMER.
- Inventaire des 8 clés virtuelles existantes : propriétaires, alias, budgets ; décision d'import dans Terraform ou de coexistence avec des clés gérées manuellement. À CONFIRMER.
- Ordre de dépendance : Terraform ne peut s'exécuter qu'après un `make play-litellm` réussi (conteneur prêt, base connectée) ; aucun lien n'existe aujourd'hui entre les deux. À CONFIRMER.
- Stabilité de la master key : une rotation (prévue manuellement, `README.md:125`) invaliderait la configuration du provider. À intégrer dans la procédure.

## 8. Indices de confidentialité relevés

- Aucun secret en clair détecté dans les fichiers examinés par les heuristiques filtrées (motifs de clés de type `sk-…`, chaînes longues). Les seules chaînes longues relevées (`roles/litellm/defaults/main.yml:7` et `:12`) sont des digests d'images publiques.
- Les clés fournisseurs de `group_vars/all/vars.yml` sont des références de variables (coffre ou `os.environ/`), pas des valeurs.
- Catégorie « détail réseau interne » : des documents versionnés contiennent des adresses IP privées et des noms d'hôtes internes (`roles/litellm/README.md`, `docs/missions/2026-11-28-litellm-local/design.md`, `group_vars/all/vars.yml`). Non reproduits ici ; à prendre en compte si le dépôt devait être partagé.
- L'arbre de travail contient une modification non commitée du fichier de coffre et des fichiers de mission non suivis ; ils n'ont pas été ouverts.

## 9. Synthèse des points à confirmer sur le poste

1. Version de LiteLLM réellement en cours d'exécution.
2. État effectif du filtre `DOCKER-USER` et de l'unité `litellm-firewall.service`.
3. Restriction LAN/VPN appliquée par le reverse proxy homelab (hors dépôt).
4. Mode de création historique des 8 clés virtuelles (UI ou API, manuel).
5. Joignabilité de l'API de gestion en boucle locale depuis le poste.
6. Existence et compatibilité d'un provider Terraform avec `v1.109.1`.
7. Choix du backend d'état Terraform et du mode de fourniture de la master key.
8. Arbitrage entre une gestion des clés sur le poste et la proposition d'hébergement homelab.
