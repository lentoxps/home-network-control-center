# Home Network Control Center

> Laboratoire personnel de services réseau, 100 % Docker, sur macOS (Apple Silicon).

## Objectif

Mettre en place un mini-centre de contrôle pour le réseau de la maison :

- **Pi-hole** — serveur DNS avec filtrage et blocage des publicités
- **Uptime Kuma** — supervision de la disponibilité des services + alertes
- **Speedtest Tracker** — historique du débit Internet

Ce projet est un lab d'apprentissage : il sert de base pour comprendre le DNS, les ports, la supervision et Docker, avant d'aller vers des sujets plus avancés (VLAN, pfSense, Ansible).

## Architecture

```mermaid
flowchart LR
    Internet((Internet)) --> Routeur[Routeur / Box]
    Routeur --> Mac["Mac (Colima + Docker)"]
    subgraph Mac
        P["Pi-hole<br/>:53 DNS · :8081 admin"]
        U["Uptime Kuma<br/>:3001"]
        S["Speedtest Tracker<br/>:8080"]
    end
```

## Services

| Service           | Rôle                   | URL locale                          |
| ----------------- | ---------------------- | ----------------------------------- |
| Pi-hole           | DNS + blocage des pubs | http://localhost:8081/admin         |
| Uptime Kuma       | Monitoring + alertes   | http://localhost:3001               |
| Speedtest Tracker | Historique du débit    | http://localhost:8080               |

## Captures

**Uptime Kuma — page de statut** (http://localhost:3001/status/lab)

![Page de statut Uptime Kuma](screenshots/uptime-kuma-status.png)

**Pi-hole — DNS & blocage**

![Dashboard Pi-hole](screenshots/pihole-dashboard.png)

**Speedtest Tracker — débit**

![Dashboard Speedtest Tracker](screenshots/speedtest-dashboard.png)

## Stack

- macOS (Apple Silicon)
- [Colima](https://github.com/abiosoft/colima) — Docker sans Docker Desktop
- Docker Compose
- Pi-hole v6, Uptime Kuma, Speedtest Tracker

## Prérequis macOS (Colima)

```bash
brew install colima docker docker-compose
colima start --cpu 2 --memory 4 --disk 20 --port-forwarder grpc
```

> `--port-forwarder grpc` est important : le forwarder `ssh` (par défaut) ne relaie pas l'UDP,
> donc le DNS ne répondrait pas.

Deux ajustements dans la VM sont nécessaires et documentés dans
[docs/troubleshooting.md](docs/troubleshooting.md) :

1. désactiver `dnsmasq` (DNS interne de Colima) qui occupe le port 53 ;
2. pointer le DNS de la VM vers l'hôte.

## Démarrage

```bash
cp .env.example .env
# éditer .env : PIHOLE_PASSWORD et SPEEDTEST_APP_KEY
docker compose up -d
```

Vérifier que tout tourne :

```bash
docker compose ps
```

Tester le DNS (UDP) et le blocage :

```bash
dig @127.0.0.1 google.com        # doit résoudre
dig @127.0.0.1 doubleclick.net   # doit répondre 0.0.0.0 (bloqué)
```

## Accès depuis le réseau local (optionnel)

Pi-hole écoute aussi sur l'IP LAN du Mac :

```bash
dig @$(ipconfig getifaddr en0) google.com
```

Pour bloquer les pubs sur tout le réseau, configurer le DNS de la box vers l'IP du Mac.
⚠️ Le Mac doit rester allumé et Colima démarré, sinon la résolution DNS du réseau tombe.

## Structure

```
.
├── docker-compose.yml
├── Makefile
├── .env.example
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

- Résolution DNS, listes de blocage, cache DNS
- Ports TCP/UDP et publication de ports avec Docker
- Différence entre forwarding TCP et UDP (Colima / Lima)
- Supervision HTTP, alertes et pages de statut
- Docker Compose : services, volumes, variables d'environnement

## Limitations connues

- Le Mac doit rester allumé et Colima démarré pour que Pi-hole réponde.
- Modifier le DNS de la box crée une dépendance à ce Mac (à faire en connaissance de cause).

## Roadmap

- [ ] Créer les comptes admin Uptime Kuma + Speedtest Tracker
- [ ] Alertes Telegram (Uptime Kuma)
- [ ] Dashboard Grafana (métriques Pi-hole + débit)
- [ ] Lab VLAN / pfSense (semestre 2)
