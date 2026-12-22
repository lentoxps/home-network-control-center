# Home Network Control Center

[![Security](https://github.com/lentoxps/home-network-control-center/actions/workflows/security.yml/badge.svg)](https://github.com/lentoxps/home-network-control-center/actions/workflows/security.yml)
[![Docker Compose](https://img.shields.io/badge/Docker-Compose-2496ED?logo=docker&logoColor=white)](docker-compose.yml)
[![Platform](https://img.shields.io/badge/platform-macOS%20%7C%20Colima-000000?logo=apple&logoColor=white)](#prérequis-et-installation)
[![License](https://img.shields.io/badge/license-MIT-green)](LICENSE)

> **Lab d'apprentissage —** Ce dépôt est une expérimentation personnelle réalisée en 1ʳᵉ année
> pour apprendre les réseaux, Docker et les bases de la sécurité. Il n'a pas vocation à servir
> de référence de production : n'hésitez pas à jeter un œil et à partager vos retours ou
> suggestions d'amélioration.

Laboratoire personnel de services réseau, **100 % Docker**, sur macOS (Apple Silicon) avec
[Colima](https://github.com/abiosoft/colima) — sans Docker Desktop.

## Aperçu

Trois services auto-hébergés pour le réseau de la maison :

- **Pi-hole** — serveur DNS avec filtrage et blocage des publicités (liste de ~92 000 domaines)
- **Uptime Kuma** — supervision de la disponibilité des services + page de statut locale
- **Speedtest Tracker** — historique du débit Internet

Ce projet est un lab d'apprentissage : il sert de base pour comprendre le DNS, les ports,
la supervision, Docker et les bases de la sécurité opérationnelle, avant d'aller vers des
sujets plus avancés (VLAN, pfSense, Ansible).

## Captures

**Uptime Kuma — page de statut** (`/status/lab`, v2.5.13)

![Page de statut Uptime Kuma](screenshots/uptime-kuma-status.png)

**Pi-hole — DNS & blocage**

![Dashboard Pi-hole](screenshots/pihole-dashboard.png)

**Speedtest Tracker — débit**

![Dashboard Speedtest Tracker](screenshots/speedtest-dashboard.png)

## Architecture

```mermaid
flowchart LR
    Internet((Internet)) --> Routeur[Routeur / Box]
    Routeur --> Mac["Mac (Colima + Docker)"]
    subgraph Mac
        P["Pi-hole<br/>DNS 127.0.0.1:53 (LAN via DNS_BIND=0.0.0.0) · admin 127.0.0.1:8081"]
        U["Uptime Kuma<br/>127.0.0.1:3001 · /status/lab"]
        S["Speedtest Tracker<br/>127.0.0.1:8080"]
    end
    Mac -. "DNS (optionnel)" .-> Routeur
```

## Services

| Service           | Rôle                      | Ports publiés                          | URL locale                          | Image Docker (épinglée) |
| ----------------- | ------------------------- | -------------------------------------- | ----------------------------------- | ----------------------- |
| Pi-hole           | DNS + blocage des pubs    | `127.0.0.1:53/tcp + 53/udp` (défaut) ; `DNS_BIND=0.0.0.0` pour le LAN ; `127.0.0.1:8081` | `http://localhost:8081/admin` | `pihole/pihole:2026.12.0` |
| Uptime Kuma       | Supervision + page de statut locale | `127.0.0.1:3001`             | `http://localhost:3001`             | `louislam/uptime-kuma:2.5.13-rootless` |
| Speedtest Tracker | Historique du débit       | `127.0.0.1:8080`                       | `http://localhost:8080`             | `lscr.io/linuxserver/speedtest-tracker:v1.15.3-ls189` |

Les images sont épinglées par **tag + digest `sha256`** dans `docker-compose.yml`.
Les interfaces d'administration et le DNS `53/tcp+udp` sont limités à `127.0.0.1` par
défaut. Pour servir le DNS au réseau local (maison), définir `DNS_BIND=0.0.0.0` dans `.env`.

> **Note :** Les URLs `localhost` ne sont pas des démos publiques : elles fonctionnent
> uniquement sur la machine qui exécute la stack, après avoir créé `.env` et
> `secrets/pihole_password.txt`, puis lancé `make up`. Les interfaces d'administration et le
> DNS (par défaut) sont volontairement limités à `127.0.0.1`, non exposés sur Internet.

## Stack technique

- macOS (Apple Silicon) + **Colima** (Docker sans Docker Desktop)
- **Docker Compose** avec volumes persistants (`./data/`, ignoré par Git)
- Pi-hole v6.7 (2026.12.0), Uptime Kuma 2.5.13 *rootless*, Speedtest Tracker 1.15.3
- Scripts Bash + Makefile pour l'exploitation (`up`, `down`, `logs`, `check`, `fix-colima`)
- CI sécurité : **gitleaks**, validation Compose, ShellCheck, **Dependabot** (`docker-compose` + GitHub Actions)

## Ce qui a été réalisé

1. **Mise en place de l'environnement** — installation de Colima, Docker CLI et Docker Compose ;
   création de la VM (2 CPU, 4 Go de RAM, 20 Go de disque).
2. **Stack Docker Compose** — trois services isolés sur un réseau bridge dédié (`homenet`),
   redémarrage automatique (`restart: unless-stopped`) et volumes persistants.
3. **Pi-hole** — serveur DNS avec listes de blocage (~92 000 domaines), résolution et blocage
   vérifiés en ligne de commande (`dig`), mot de passe géré par Docker secret.
4. **Uptime Kuma** — 5 monitors (google HTTP, Pi-hole HTTP, routeur ping, Speedtest HTTP,
   DNS Pi-hole TCP 53), page de statut « Home Lab », migré de 1.23 vers 2.5.13 *rootless*.
5. **Speedtest Tracker** — compte admin sécurisé, premier test exécuté et historique
   visualisable (débit descendant, montant, ping, perte de paquets).
6. **Accès réseau local (optionnel)** — DNS de Pi-hole ouvrable sur l'IP LAN de la machine
   via `DNS_BIND=0.0.0.0` dans `.env` (désactivé par défaut, sûr en Wi-Fi public).
7. **Documentation** — README, guide de dépannage macOS/Colima, audit de sécurité, script de
   correctif, Makefile et captures d'écran.
8. **Sécurité & durcissement** — audit complet, secrets isolés, réduction des privilèges,
   images épinglées, limites de ressources, CI gitleaks et réglages GitHub (voir ci-dessous).
9. **Vérifications** — `make check` (Compose + script + gitleaks), workflow GitHub Actions,
   aucun secret dans l'historique Git.

## Sécurité & durcissement

Audit détaillé : [`docs/securite.md`](docs/securite.md) · Politique de signalement :
[`SECURITY.md`](SECURITY.md).

- **Exposition réseau** : interfaces d'administration liées à `127.0.0.1` uniquement
  (testé : inaccessible depuis l'IP LAN) ; le DNS `53/tcp+udp` est aussi limité à
  `127.0.0.1` par défaut. `DNS_BIND=0.0.0.0` dans `.env` l'ouvre au LAN (réseau maison
  uniquement, jamais sur un Wi-Fi public).
- **Secrets** : mot de passe Pi-hole dans un Docker secret (`secrets/pihole_password.txt`,
  lu via `WEBPASSWORD_FILE`, absent de `docker inspect`) ; `.env` en `600` ; `secrets/`,
  `.env` et `data/` ignorés par Git ; aucun secret dans l'historique Git.
- **Comptes** : identifiants par défaut de Speedtest Tracker supprimés (email modifié,
  mot de passe aléatoire de 24 caractères, hash bcrypt coût 12) ; Pi-hole protégé par un
  mot de passe aléatoire.
- **Conteneurs** :
  - Uptime Kuma : image **rootless**, utilisateur non-root, `read_only` + `tmpfs /tmp`,
    `no-new-privileges` ;
  - Pi-hole et Speedtest : `cap_drop: ALL` + liste minimale de capacités ; Pi-hole garde
    `setcap`/`capsh` (pas de `no-new-privileges`, nécessaire à FTL) et n'a pas `CAP_SYS_TIME` ;
  - Speedtest : `no-new-privileges` ;
  - `mem_limit`, `pids_limit: 256`, rotation des logs (`10m` × 3) sur les trois services.
- **Chaîne d'approvisionnement** : images épinglées par tag + digest ; Dependabot surveille
  `docker-compose.yml` (écosystème `docker-compose`) et GitHub Actions. L'image `gitleaks`
  de la CI (étape `run:` de `security.yml`) est hors périmètre Dependabot : son digest est
  mis à jour manuellement (revue trimestrielle).
- **Dépôt GitHub** : workflow `Security` (`gitleaks` sur tout l'historique, validation Compose,
  contrôle des fichiers sensibles suivis, `ShellCheck`, `timeout-minutes: 5`, permissions en
  lecture seule, actions épinglées par SHA) ; **Secret Scanning + Push Protection**, alertes
  **Dependabot** et correctifs automatiques, **reporting privé de vulnérabilités**, et
  **protection de la branche `main`** (pas de force-push ni suppression) activés.
- **Captures** : aucun chunk texte/EXIF dans les PNG ; aucune IP, email ni mot de passe visible.

### Risques résiduels (assumés)

- Si `DNS_BIND=0.0.0.0` est activé pour le réseau de la maison, le port DNS `53` est ouvert
  au LAN : à réserver au réseau domestique de confiance, à ne jamais utiliser sur un Wi-Fi
  public, et à ne jamais exposer sur Internet (redirection de port sur la box à proscrire).
- Interfaces d'administration en HTTP mais accessibles uniquement en local ; évolution
  possible : reverse proxy TLS local.
- Accès au démon Docker = accès équivalent root dans la VM (utilisateur `ayman` uniquement).
- `SPEEDTEST_APP_KEY` reste en variable d'environnement (`.env` en `600`, non versionné).
- Le digest `gitleaks` de la CI n'est pas suivi par Dependabot (étape `run:`) : mise à jour
  manuelle planifiée (revue trimestrielle) ; sans impact sur l'exécution locale.
- Pas de sauvegarde automatisée : activer FileVault et prévoir des sauvegardes chiffrées.

## Problèmes rencontrés et solutions

| Problème | Cause | Solution |
| --- | --- | --- |
| `failed to bind host port 0.0.0.0:53` | `dnsmasq` interne de Colima occupe le port 53 dans la VM | Désactivation de `dnsmasq` + DNS de la VM pointé vers l'hôte |
| DNS UDP qui ne répond pas (`dig` en timeout) | Le forwarder `ssh` par défaut de Colima ne relaie que le TCP | Redémarrage de Colima avec `--port-forwarder grpc` (gvproxy) |
| Page de statut en 404 | Slug resté sur la valeur par défaut `slug` | Slug corrigé en `lab` + redémarrage de Kuma |
| Interfaces admin accessibles depuis le LAN | Ports publiés sur `0.0.0.0` | Publication limitée à `127.0.0.1` (vérifié avec `lsof` + `curl` LAN) |
| Port DNS `53` exposé au LAN par défaut | `53:53` publié sur `0.0.0.0` avec `listeningMode: all` | Liaison par défaut à `127.0.0.1` (`${DNS_BIND:-127.0.0.1}:53:53`) ; `DNS_BIND=0.0.0.0` dans `.env` pour le réseau maison |
| Pi-hole : warnings `CAP_* is not available` | `no-new-privileges` bloque `setcap`/`capsh` de l'entrypoint | Retrait de `no-new-privileges` pour Pi-hole uniquement, `cap_drop: ALL` + caps listées ; `CAP_SYS_TIME` non accordé (NTP FTL désactivé) |
| Speedtest en `read_only` : erreurs 500 | Le mode read-only LinuxServer.io désactive `PUID`/`PGID` et le lien DB | `read_only` abandonné pour Speedtest ; `cap_drop: ALL` + caps minimales conservées |
| Kuma : `SQLITE_CORRUPT: database disk image is malformed` | Lecture `sqlite3` depuis l'hôte pendant l'écriture WAL de Kuma (virtiofs) | Restauration de la sauvegarde pré-upgrade, migration rejouée, redémarrage validé — ne plus ouvrir la DB vivante depuis l'hôte |

Le détail des commandes Colima est dans [`docs/troubleshooting.md`](docs/troubleshooting.md) et
le correctif est automatisé dans [`scripts/fix-colima-dns.sh`](scripts/fix-colima-dns.sh).

## Prérequis et installation

### macOS avec Colima

```bash
brew install colima docker docker-compose
colima start --cpu 2 --memory 4 --disk 20 --port-forwarder grpc
```

> `--port-forwarder grpc` est important : le forwarder `ssh` (par défaut) ne relaie pas l'UDP,
> donc le DNS ne répondrait pas.

Appliquer le correctif réseau dans la VM (port 53 + DNS de la VM) :

```bash
./scripts/fix-colima-dns.sh
```

### Récupérer le projet

```bash
git clone https://github.com/lentoxps/home-network-control-center.git
cd home-network-control-center
```

### Configurer les secrets

```bash
cp .env.example .env
chmod 600 .env
# Éditer .env et renseigner SPEEDTEST_APP_KEY :
#   echo "SPEEDTEST_APP_KEY=base64:$(openssl rand -base64 32)"

# (Optionnel, réseau maison uniquement) Décommenter dans .env :
#   DNS_BIND=0.0.0.0   # expose le DNS 53 au LAN ; laisser 127.0.0.1 partout ailleurs

# Mot de passe Pi-hole dans un Docker secret (jamais dans .env)
mkdir -p secrets && chmod 700 secrets
openssl rand -base64 18 > secrets/pihole_password.txt
chmod 600 secrets/pihole_password.txt
```

Puis lancer la stack :

```bash
docker compose up -d
```

> Les identifiants de Speedtest Tracker ne sont pas versionnés : définir l'email et un mot
> de passe robuste à la première connexion, et les conserver hors du dépôt (par exemple
> dans `secrets/speedtest_credentials.txt`, ignoré par Git).

### Sur un autre hôte Docker (Linux, etc.)

Le correctif Colima n'est pas nécessaire : copier `.env.example` vers `.env`, créer le secret
`secrets/pihole_password.txt`, renseigner `SPEEDTEST_APP_KEY` puis `docker compose up -d`.
Sur Linux, adapter l'UID de Kuma (`user: "501:1000"`) à l'utilisateur local.

## Vérifications

```bash
# État des services
docker compose ps

# DNS : doit résoudre
dig @127.0.0.1 google.com

# Blocage : doit répondre 0.0.0.0
dig @127.0.0.1 doubleclick.net

# Vérifications locales (Compose, script, gitleaks)
make check

# Interfaces admin : uniquement 127.0.0.1
lsof -nP -iTCP -sTCP:LISTEN | grep -E ':(3001|8080|8081)\b'
```

`make check` exécute `gitleaks` s'il est installé (`brew install gitleaks`) et échoue s'il
détecte un secret ; s'il n'est pas installé, le scan est ignoré avec un message explicite
(la CI GitHub Actions effectue le scan dans tous les cas).

Accès DNS depuis le réseau local (optionnel, réseau maison uniquement) :

1. Dans `.env`, ajouter `DNS_BIND=0.0.0.0`, puis relancer Pi-hole :
   `docker compose up -d pihole`.
2. Tester la résolution depuis la machine :

```bash
dig @$(ipconfig getifaddr en0) google.com
```

Pour bloquer les publicités sur tout le réseau, configurer le DNS de la box vers l'IP LAN de
la machine. ⚠️ La machine doit rester allumée et Colima démarré, sinon la résolution DNS du
réseau tombe. Avec `DNS_BIND=0.0.0.0`, le DNS est joignable par tout le réseau connecté :
à éviter sur un Wi-Fi public (café, école). Ne jamais exposer le port 53 sur Internet.

## Sécurité — bonnes pratiques du dépôt

- Les secrets (mot de passe Pi-hole dans `secrets/`, `SPEEDTEST_APP_KEY` dans `.env`) ne sont
  jamais versionnés ; `.env.example` ne contient que des valeurs d'exemple.
- Les volumes (`data/`) sont ignorés par Git.
- Ne pas exécuter `sqlite3` sur une base vivante depuis l'hôte (montage virtiofs) : utiliser
  l'API ou arrêter le conteneur.
- Signaler toute vulnérabilité via le reporting privé GitHub (voir [`SECURITY.md`](SECURITY.md)).

## Structure

```
.
├── .github/
│   ├── dependabot.yml
│   └── workflows/security.yml
├── docker-compose.yml
├── Makefile
├── .env.example
├── SECURITY.md
├── LICENSE
├── README.md
├── docs/
│   ├── securite.md
│   └── troubleshooting.md
├── scripts/
│   └── fix-colima-dns.sh
├── screenshots/
│   ├── uptime-kuma-status.png
│   ├── pihole-dashboard.png
│   └── speedtest-dashboard.png
├── secrets/              # Docker secret + identifiants locaux (ignoré par git)
└── data/                 # volumes Docker (ignoré par git)
```

## Ce que j'ai appris

- Résolution DNS, listes de blocage, cache DNS, différence UDP/TCP
- Ports TCP/UDP et publication de ports avec Docker
- Réseau Docker : résolution par nom de service (`pihole`, `speedtest-tracker`)
- Différence entre forwarding TCP et UDP (Colima / Lima)
- Supervision HTTP, TCP et ICMP avec Uptime Kuma
- Docker Compose : services, volumes, variables d'environnement, Docker secrets
- Débogage réseau : `dig`, `ss`, `lsof`, logs de conteneurs
- Sécurité opérationnelle : principe du moindre privilège (`cap_drop`, `no-new-privileges`,
  image rootless, `read_only`), gestion des secrets, épinglage d'images par digest,
  scan de secrets (gitleaks) et automatisation Dependabot / GitHub Actions
- Migration d'une base SQLite et précautions avec les montages virtiofs

## Roadmap

- [x] Créer les comptes admin Uptime Kuma + Speedtest Tracker
- [x] Page de statut Uptime Kuma (`/status/lab`)
- [x] Documentation, script de correctif et captures d'écran
- [x] Audit de sécurité, durcissement Docker, CI gitleaks et Dependabot
- [ ] Revue trimestrielle du digest `gitleaks` de la CI (hors Dependabot)
- [ ] Sauvegardes chiffrées automatiques
- [ ] Reverse proxy TLS local (Caddy) + 2FA Uptime Kuma
- [ ] Résolveur amont DNS chiffré (DoH/DoT)
- [ ] Alertes Telegram (Uptime Kuma)
- [ ] Dashboard Grafana (métriques Pi-hole + débit)
- [ ] Lab VLAN / pfSense (semestre 2)

## Licence

MIT — voir [LICENSE](LICENSE).
