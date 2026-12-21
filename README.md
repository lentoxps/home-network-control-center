# Home Network Control Center

[![Docker Compose](https://img.shields.io/badge/Docker-Compose-2496ED?logo=docker&logoColor=white)](docker-compose.yml)
[![Platform](https://img.shields.io/badge/platform-macOS%20%7C%20Colima-000000?logo=apple&logoColor=white)](#prérequis-et-installation)
[![License](https://img.shields.io/badge/license-MIT-green)](LICENSE)

Laboratoire personnel de services réseau, **100 % Docker**, sur macOS (Apple Silicon) avec
[Colima](https://github.com/abiosoft/colima).

## Aperçu

Trois services auto-hébergés pour le réseau de la maison :

- **Pi-hole** — serveur DNS avec filtrage et blocage des publicités (liste de ~92 000 domaines)
- **Uptime Kuma** — supervision de la disponibilité des services + page de statut publique
- **Speedtest Tracker** — historique du débit Internet

Ce projet est un lab d'apprentissage : il sert de base pour comprendre le DNS, les ports,
la supervision et Docker, avant d'aller vers des sujets plus avancés (VLAN, pfSense, Ansible).

## Captures

**Uptime Kuma — page de statut** (`/status/lab`)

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
        P["Pi-hole<br/>:53 DNS · :8081 admin"]
        U["Uptime Kuma<br/>:3001 · /status/lab"]
        S["Speedtest Tracker<br/>:8080"]
    end
    Mac -. "DNS (optionnel)" .-> Routeur
```

## Services

| Service           | Rôle                      | Ports            | URL locale                   | Image Docker                                |
| ----------------- | ------------------------- | ---------------- | ---------------------------- | ------------------------------------------- |
| Pi-hole           | DNS + blocage des pubs    | 53/tcp + 53/udp, 8081 | http://localhost:8081/admin | `pihole/pihole:latest`                      |
| Uptime Kuma       | Supervision + page statut | 3001             | http://localhost:3001        | `louislam/uptime-kuma:1`                    |
| Speedtest Tracker | Historique du débit       | 8080             | http://localhost:8080        | `lscr.io/linuxserver/speedtest-tracker:latest` |

## Stack technique

- macOS (Apple Silicon) + **Colima** (Docker sans Docker Desktop)
- **Docker Compose** avec volumes persistants (`./data/`)
- Pi-hole v6, Uptime Kuma 1.23, Speedtest Tracker 1.15
- Scripts Bash + Makefile pour l'exploitation

## Ce qui a été réalisé

1. **Mise en place de l'environnement** — installation de Colima, Docker CLI et Docker Compose ;
   création de la VM (2 CPU, 4 Go de RAM, 20 Go de disque).
2. **Stack Docker Compose** — trois services isolés sur un réseau Docker dédié, avec redémarrage
   automatique (`restart: unless-stopped`) et volumes persistants pour les données.
3. **Pi-hole** — serveur DNS avec listes de blocage (~92 000 domaines), résolution des requêtes
   et blocage vérifiés en ligne de commande (`dig`).
4. **Uptime Kuma** — 5 monitors configurés : google (HTTP), Pi-hole (HTTP), routeur (ping),
   Speedtest Tracker (HTTP) et DNS Pi-hole (port TCP 53), avec page de statut « Home Lab ».
5. **Speedtest Tracker** — compte admin créé, premier test exécuté et historique visualisable
   (débit descendant, montant, ping, perte de paquets).
6. **Accès réseau local** — le DNS de Pi-hole est aussi joignable sur l'IP LAN de la machine
   (utile pour un usage familial, avec les précautions nécessaires).
7. **Documentation** — README, guide de dépannage macOS/Colima, script de correctif, Makefile
   et captures d'écran.
8. **Sécurité** — secrets isolés dans `.env` (non versionné), exemples fournis dans
   `.env.example`, identifiants par défaut changés, aucun secret dans l'historique Git.

## Problèmes rencontrés et solutions

| Problème | Cause | Solution |
| --- | --- | --- |
| `failed to bind host port 0.0.0.0:53` | `dnsmasq` interne de Colima occupe le port 53 dans la VM | Désactivation de `dnsmasq` + DNS de la VM pointé vers l'hôte |
| DNS UDP qui ne répond pas (`dig` en timeout) | Le forwarder `ssh` par défaut de Colima ne relaie que le TCP | Redémarrage de Colima avec `--port-forwarder grpc` (gvproxy) |
| Page de statut en 404 | Slug resté sur la valeur par défaut `slug` | Slug corrigé en `lab` + redémarrage de Kuma |

Le détail des commandes est dans [`docs/troubleshooting.md`](docs/troubleshooting.md) et le
correctif est automatisé dans [`scripts/fix-colima-dns.sh`](scripts/fix-colima-dns.sh).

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
cp .env.example .env
```

Générer les secrets et les renseigner dans `.env` :

```bash
echo "PIHOLE_PASSWORD=$(openssl rand -base64 18)"
echo "SPEEDTEST_APP_KEY=base64:$(openssl rand -base64 32)"
```

Puis lancer la stack :

```bash
docker compose up -d
```

### Sur un autre hôte Docker (Linux, etc.)

Le correctif Colima n'est pas nécessaire : copier `.env.example` vers `.env`, renseigner les
secrets puis `docker compose up -d`.

## Vérifications

```bash
docker compose ps

# DNS : doit résoudre
dig @127.0.0.1 google.com

# Blocage : doit répondre 0.0.0.0
dig @127.0.0.1 doubleclick.net
```

Accès depuis le réseau local (optionnel) :

```bash
dig @$(ipconfig getifaddr en0) google.com
```

Pour bloquer les publicités sur tout le réseau, configurer le DNS de la box vers l'IP LAN de
la machine. ⚠️ La machine doit rester allumée et Colima démarré, sinon la résolution DNS du
réseau tombe.

## Sécurité

- Les secrets (`PIHOLE_PASSWORD`, `SPEEDTEST_APP_KEY`) sont uniquement dans `.env`, ignoré par Git.
- `.env.example` ne contient que des valeurs d'exemple.
- Les volumes (`data/`) sont ignorés par Git.
- Aucun mot de passe ni secret ne figure dans l'historique Git.
- Les captures d'écran ne contiennent aucune donnée sensible.
- Les identifiants par défaut de Speedtest Tracker ont été modifiés.

## Structure

```
.
├── docker-compose.yml
├── Makefile
├── .env.example
├── LICENSE
├── README.md
├── docs/
│   └── troubleshooting.md
├── scripts/
│   └── fix-colima-dns.sh
├── screenshots/
│   ├── uptime-kuma-status.png
│   ├── pihole-dashboard.png
│   └── speedtest-dashboard.png
└── data/                 # volumes Docker (ignoré par git)
```

## Ce que j'ai appris

- Résolution DNS, listes de blocage, cache DNS, différence UDP/TCP
- Ports TCP/UDP et publication de ports avec Docker
- Réseau Docker : résolution par nom de service (`pihole`, `speedtest-tracker`)
- Différence entre forwarding TCP et UDP (Colima / Lima)
- Supervision HTTP, TCP et ICMP avec Uptime Kuma
- Docker Compose : services, volumes, variables d'environnement
- Débogage réseau : `dig`, `ss`, `lsof`, logs de conteneurs, SQLite

## Roadmap

- [x] Créer les comptes admin Uptime Kuma + Speedtest Tracker
- [x] Page de statut Uptime Kuma (`/status/lab`)
- [x] Documentation, script de correctif et captures d'écran
- [ ] Alertes Telegram (Uptime Kuma)
- [ ] Dashboard Grafana (métriques Pi-hole + débit)
- [ ] Lab VLAN / pfSense (semestre 2)

## Licence

MIT — voir [LICENSE](LICENSE).
