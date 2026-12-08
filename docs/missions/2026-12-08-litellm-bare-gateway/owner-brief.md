# Brief du propriétaire (verbatim, reçu le 2026-12-08T01:10Z)

# Mission S1 — Provisionner une passerelle LiteLLM vierge avec Ansible

Projet : laptop-bootstrap
Périmètre : rôle Ansible `litellm`, ses variables, son template, sa documentation et les tests directement concernés.

## Objectif

Depuis mon poste, je veux pouvoir exécuter `make play-litellm` et obtenir une passerelle LiteLLM fonctionnelle, reliée à PostgreSQL, accessible localement et prête à recevoir sa configuration via son API de gestion.

À la fin de cette mission, le catalogue applicatif est vide. Une mission Terraform ultérieure prendra en charge les modèles, leurs alias, les clés virtuelles et les droits des applications.

Je donne mon accord pour reconstruire l’installation LiteLLM actuelle et interrompre temporairement ses clients. La reprise des anciens modèles et des anciennes clés virtuelles est hors périmètre.

## 1. Recentrer le rôle sur le provisioning

Pars du code actuel et utilise l’audit existant s’il est disponible. Conserve le point d’entrée `make play-litellm` et réutilise les mécanismes du dépôt qui servent déjà l’objectif.

Le rôle prend en charge :
- les conteneurs LiteLLM et PostgreSQL, leurs images épinglées, le réseau Docker et le volume persistant ;
- les secrets de démarrage, notamment la connexion à la base, la clé de gestion et la clé de chiffrement LiteLLM, avec le mécanisme de secrets existant ;
- un `config.yaml` minimal et le mécanisme pris en charge par la version installée pour stocker en base les futurs modèles créés via l’API ;
- la disponibilité locale de l’API, les contrôles de santé et le filtrage réseau existant. Préserve la portée d’accès prévue pour le homelab.

Retire du provisioning le catalogue des modèles, leurs alias et leurs paramètres spécifiques. Retire l’injection des clés fournisseurs devenue inutile pour démarrer la passerelle. Préserve les entrées existantes du coffre et les modifications locales de l’utilisateur. Pour chaque réglage global déjà présent, conserve-le dans le rôle uniquement s’il sert le démarrage, la sécurité ou l’exploitation de la passerelle. Documente brièvement les choix qui changent le comportement actuel.

Vérifie si les mécanismes hérités de l’ancienne bascule Compose s’appliquent encore au nouveau déploiement. Adapte uniquement ceux qui font obstacle au fonctionnement depuis une base neuve. Conserve les protections contre la réutilisation accidentelle d’un volume ou une incompatibilité de version PostgreSQL.

## 2. Reconstruire une fois, puis préserver les données

Utilise un nouveau volume PostgreSQL dédié pour effectuer la première reconstruction. Conserve temporairement l’ancien volume détaché afin de permettre un retour arrière. Limite l’intervention aux ressources LiteLLM identifiées.

La remise à zéro est ponctuelle. En fonctionnement normal, chaque exécution de `make play-litellm` doit réutiliser le nouveau volume. Aucun mécanisme de purge, de réinitialisation de la base ou de rotation automatique des secrets au redéploiement.

N’implémente pas Terraform dans cette mission. Ne crée ni modèle, ni clé virtuelle, ni utilisateur applicatif pour les besoins de la démonstration. La validation doit pouvoir se faire sans appel à un modèle local ou cloud.

## 3. Protéger les informations sensibles pendant l’exécution

Cette contrainte s’applique au pilote, aux workers, aux reviewers, aux commandes, à leurs sorties et au rapport. Une valeur déjà affichée dans une session AMW est déjà divulguée.

Utilise les mécanismes de secrets existants et des contrôles à sortie filtrée. Pour un appel authentifié, effectue la requête localement avec le secret injecté sans affichage. Restitue uniquement le résultat attendu, par exemple un statut HTTP, un booléen ou un nombre de modèles.

Ne produis aucun dump d’environnement, `docker inspect` intégral, contenu de coffre, en-tête d’autorisation, corps brut de réponse de gestion ou trace verbeuse susceptible de contenir un secret. Ne fais apparaître aucune clé, même partielle, ni adresse ou nom d’hôte interne dans les rapports ou les échanges AMW. Ne demande jamais à l’utilisateur de coller un secret dans une session.

## 4. Critères d’acceptation

AC1 — Depuis le nouveau volume vide, `make play-litellm` démarre PostgreSQL et LiteLLM. La sonde de disponibilité réussit.

AC2 — Depuis le poste, une opération de lecture sur une route de gestion protégée réussit avec l’authentification prévue et est refusée sans authentification. Une simple sonde de santé ne suffit pas pour valider ce critère.

AC3 — Une lecture authentifiée confirme que le catalogue contient zéro modèle. Le rôle ne crée aucune ressource applicative et LiteLLM démarre sans clé fournisseur.

AC4 — La configuration effective active le mécanisme requis, pour la version déployée, afin que les futurs modèles créés via l’API soient persistés en base. Indique comment tu l’as vérifié. Le test d’écriture d’un modèle sera réalisé dans la mission Terraform.

AC5 — Une deuxième exécution de `make play-litellm` est idempotente (`changed=0` attendu). Après redémarrage du proxy, la passerelle utilise toujours le même volume et le contrôle de lecture authentifié réussit à nouveau.

AC6 — PostgreSQL reste sans port publié sur l’hôte. Vérifie que le filtrage prévu pour LiteLLM est actif, sans élargir l’exposition réseau. Distingue ce qui est vérifié sur le poste de ce qui dépend du reverse proxy géré ailleurs.

AC7 — Les vérifications pertinentes du dépôt passent. La documentation du rôle explique comment provisionner la passerelle, vérifier son état, distinguer la reconstruction initiale d’un redéploiement ordinaire et identifier le point de relais vers Terraform.

## 5. Exécution et restitution

Pilote la mission de bout en bout selon le workflow AMW du projet : implémentation, revue et vérifications sur le poste lorsqu’il est accessible. La reconstruction LiteLLM décrite ci-dessus est autorisée. Si le runtime ou l’authentification ne sont pas accessibles à la session, termine le travail vérifiable et identifie précisément les critères restant à tester.

Produis un rapport final court en français avec :
- les responsabilités finales du rôle Ansible et celles réservées à Terraform ;
- les changements apportés et leur impact sur les anciens clients ;
- un tableau des critères AC1 à AC7 avec statut et preuve expurgée ;
- l’état de l’ancien volume et la procédure de retour arrière ;
- les informations nécessaires à la mission Terraform suivante : version LiteLLM vérifiée, mode d’accès local, mécanisme d’authentification et prise en charge du stockage des modèles en base.

La mission s’arrête après validation du provisioning. N’enchaîne pas sur l’implémentation Terraform.

---
Audit fourni avec le brief : `audit.md` (même dossier, copie de `audit-litellm.md` non suivi du checkout principal, commit e5ddb31).
