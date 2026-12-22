# Audit de sécurité et durcissement

Réalisé le 22 décembre 2026 sur le laboratoire `home-network-control-center`
(macOS + Colima + Docker Compose, 3 services : Pi-hole, Uptime Kuma,
Speedtest Tracker).

## 1. Méthodologie

1. Revue de la configuration (`docker-compose.yml`, `.env`, `.gitignore`, scripts, docs)
2. Scan des secrets dans l'historique Git et l'arbre de travail (`gitleaks`)
3. Test d'exposition réseau : ports d'administration depuis le réseau local (IP LAN)
4. Inspection des conteneurs : utilisateur, capacités, options de sécurité, limites
5. Vérification des fichiers locaux sensibles (permissions, secrets)
6. Analyse des métadonnées et du contenu des captures d'écran
7. Vérification des réglages du dépôt GitHub (Secret Scanning, Dependabot, protections)

## 2. Constats et corrections

| ID | Constat | Gravité | Correction appliquée | Vérification |
| --- | --- | --- | --- | --- |
| S-01 | Interfaces d'administration exposées sur tout le réseau (`0.0.0.0:3001`, `:8080`, `:8081`) — accessibles depuis l'IP LAN ; DNS `53/tcp+udp` publié sur `0.0.0.0` | Moyenne | Publication des interfaces d'administration limitée à `127.0.0.1` ; DNS `53/tcp+udp` lié à `127.0.0.1` par défaut dans Compose (`${DNS_BIND:-127.0.0.1}:53:53`), ouvrable au LAN uniquement via `DNS_BIND=0.0.0.0` dans `.env` | `docker compose config` montre `host_ip: 127.0.0.1` pour 53, 3001, 8080, 8081 ; `curl` et `dig` sur l'IP LAN échouent par défaut |
| S-02 | Mot de passe Pi-hole passé en variable d'environnement (`FTLCONF_webserver_api_password`) : visible dans `docker inspect` et en clair dans `.env` | Moyenne | Docker secret `secrets/pihole_password.txt` lu via `WEBPASSWORD_FILE` ; variable supprimée de `.env` ; dossier `secrets/` en `700`, fichier en `600` et ignoré par Git | `docker inspect pihole` ne montre que `WEBPASSWORD_FILE=pihole_password` ; authentification API Pi-hole validée |
| S-03 | Uptime Kuma `1.23.17` (tag `1`, image de 2023) tournant en `root` | Élevée | Passage à `2.5.13-rootless` : utilisateur non-root (`501:1000`), rootfs `read_only` + `tmpfs /tmp`, `no-new-privileges` ; sauvegarde préalable de la base puis migration testée (redémarrage : 5/5 monitors Up) | `docker inspect uptime-kuma` + API status page + test de redémarrage |
| S-04 | Images flottantes (`latest`, `1`) : risque de mise à jour non maîtrisée / supply chain | Moyenne | Images épinglées par tag exact + digest `sha256` ; mises à jour gérées par Dependabot | `docker compose config` + images locales identiques aux digests |
| S-05 | Speedtest Tracker : compte par défaut `admin@example.com` / mot de passe par défaut | Élevée | Email changé (`admin@homelab.local`), mot de passe aléatoire de 24 caractères (hash bcrypt coût 12), identifiants uniquement dans `secrets/speedtest_credentials.txt` (`600`, ignoré) | Connexion testée dans le navigateur avec les nouveaux identifiants |
| S-06 | Conteneurs sans réduction de privilèges ni limites (caps Docker par défaut, pas de limites RAM/PIDs, logs illimités) | Moyenne | `cap_drop: ALL` + `cap_add` minimal sur Pi-hole (12 caps requis par l'entrypoint/FTL) et Speedtest (7 caps) ; `no-new-privileges` sur Kuma et Speedtest ; `mem_limit`, `pids_limit: 256`, rotation des logs (`10m` × 3), réseau bridge dédié `homenet` | Services healthy, DNS + login + status page fonctionnels |
| S-07 | Permissions locales laxistes (`.env` en `644`) | Faible | `.env` en `600`, `secrets/` en `700`, fichiers de secrets en `600` ; dossier personnel macOS en `750` | `ls -la .env secrets` |
| S-08 | Aucun contrôle automatisé de sécurité sur le dépôt | Faible | Workflow GitHub Actions `Security` (gitleaks sur tout l'historique, validation Compose, fichiers sensibles suivis, shellcheck) ; Dependabot (`docker-compose` + GitHub Actions) ; `SECURITY.md` ; alertes et correctifs automatiques Dependabot activés. Dépôt passé **privé** (GitHub Free) : protection de branche, Secret Scanning/Push Protection et reporting privé ne sont plus disponibles (le scan gitleaks reste assuré par la CI) | Exécution du workflow + API GitHub |
| S-09 | Fuite de secrets dans Git ou dans les captures ? | — | **Aucun constat** : gitleaks sur l'historique = 0 fuite ; `.env` et `data/` (clés TLS générées) ne sont pas suivis ; PNG sans chunk texte/EXIF ; captures sans IP, email ni mot de passe | `gitleaks git .` + inspection des chunks PNG |

### Précisions

- **Pi-hole et `no-new-privileges`** : l'entrypoint de l'image utilise `setcap` puis
  `capsh` pour transmettre les capacités minimales à `pihole-FTL` (utilisateur `pihole`).
  `no-new-privileges` empêche cette transmission (warnings FTL) ; il a donc été retiré
  uniquement pour ce conteneur. Le conteneur reste non privilégié, borné par
  `cap_drop: ALL` et les 12 capacités listées. `CAP_SYS_TIME` n'est volontairement pas
  accordé (la synchro NTP de FTL est désactivée : l'heure vient de l'hôte).
- **DNS Pi-hole** : `FTLCONF_dns_listeningMode: all` est nécessaire pour que FTL écoute
  dans le conteneur, mais le port n'est publié que sur `127.0.0.1` par défaut
  (`${DNS_BIND:-127.0.0.1}:53:53`). `DNS_BIND=0.0.0.0` dans `.env` l'ouvre au réseau local
  (réseau de confiance uniquement, jamais sur un Wi-Fi public). Avec le forwarder `grpc`
  de Colima, `lsof` affiche `limactl ... TCP/UDP *:53` : c'est le *pseudoloopback
  forwarder* de Lima, qui rejette (TCP) ou ignore (UDP) tout client non-loopback —
  `dig @$(ipconfig getifaddr en0) google.com` échoue bien par défaut.
- **Speedtest Tracker** : `read_only` n'est pas activé car l'image LinuxServer.io a besoin
  d'écrire dans `/config`, `/run` et `/var/lib/nginx`, et son mode lecture seule désactive
  `PUID`/`PGID`.
- **Uptime Kuma** : l'image rootless tourne par défaut avec l'UID 1000 ; l'UID `501` est
  utilisé pour correspondre au propriétaire du dossier monté depuis macOS via virtiofs.
  Le message `Failed to start nscd` (cache DNS) est sans impact fonctionnel.
- **Dépôt privé (GitHub Free)** : après le passage du dépôt en privé, la protection de
  branche, Secret Scanning / Push Protection et le signalement privé de vulnérabilités ne
  sont plus disponibles (`403` / `404` via l'API) ; les alertes Dependabot restent activées
  et le workflow `Security` (gitleaks, Compose, ShellCheck) continue de s'exécuter. Alternatives :
  GitHub Pro ou repasser le dépôt en public.

### Incident de manipulation pendant l'audit

Une requête `sqlite3` lancée **depuis l'hôte macOS** sur `data/uptime-kuma/kuma.db`
pendant que Kuma écrivait (mode WAL) a corrompu la page 1 de la base via le montage
virtiofs. La base a été restaurée depuis la sauvegarde pré-upgrade (`data/uptime-kuma.pre-upgrade-v1.bak`),
la migration a été rejouée et un redémarrage de contrôle a confirmé la persistance.

> **Règle** : ne jamais ouvrir une base SQLite vivante depuis l'hôte. Utiliser l'API
> de l'application, ou arrêter le conteneur (ou copier le dossier) avant toute lecture.

## 3. Risques résiduels

| Risque | Niveau | Commentaire / atténuation |
| --- | --- | --- |
| DNS `53` exposé au LAN via `DNS_BIND=0.0.0.0` | Faible (opt-in) | Désactivé par défaut (loopback). Nécessaire pour l'usage « DNS de la maison » sur un réseau de confiance uniquement ; jamais sur un Wi-Fi public, jamais de redirection depuis la box vers Internet. |
| Interfaces d'administration en HTTP (sans TLS) | Faible | Écoute sur `127.0.0.1` uniquement ; un accès local malveillant reste possible. Évolution : reverse proxy TLS. |
| `SPEEDTEST_APP_KEY` en variable d'environnement | Faible | Non versionnée (`.env` en `600`), visible seulement via `docker inspect` par un utilisateur local autorisé. |
| Accès au démon Docker | Accepté | L'utilisateur `ayman` peut lancer des conteneurs = accès équivalent root dans la VM Colima. |
| Données au repos non chiffrées | Moyen | Activer FileVault sur le Mac ; les volumes `data/` contiennent bases, logs et clés TLS. |
| Pas de sauvegarde automatisée | Moyen | Sauvegarde ponctuelle de `data/uptime-kuma.pre-upgrade-v1.bak` ; prévoir une sauvegarde chiffrée régulière. |
| Alertes non configurées | Faible | Monitorer la page de statut ; ajouter Telegram en roadmap. |
| Pi-hole / Speedtest rootfs non `read_only` | Faible | Contraintes des images ; mitigé par `cap_drop: ALL`, limites et réseau dédié. |
| Digest `gitleaks` de la CI non suivi par Dependabot | Faible | L'image `ghcr.io/gitleaks/gitleaks` est épinglée dans une étape `run:` de `security.yml`, hors périmètre Dependabot (`docker-compose.yml` et `uses:`) ; revue et mise à jour manuelles prévues chaque trimestre. |

## 4. Recommandations

- Activer **FileVault** et le verrouillage automatique de session sur le Mac.
- Mettre en place des **sauvegardes chiffrées** (Time Machine + export périodique de `data/`).
- Ajouter un **reverse proxy TLS local** (Caddy) si les interfaces doivent être vues à distance.
- Passer les résolveurs amont en **DNS chiffré (DoH/DoT)** (cloudflared ou Unbound).
- Activer la **2FA** sur Uptime Kuma et Telegram/ntfy pour les alertes.
- Réserver l'**adresse IP du Mac** sur la box et réserver la plage DHCP avant de
  modifier le DNS du réseau.
- Revoir les **PR Dependabot** chaque semaine (images + actions).
- Mettre à jour **manuellement le digest `gitleaks`** de `security.yml` chaque trimestre
  (hors périmètre Dependabot), ou le sortir dans un Dockerfile dédié suivi par Dependabot.
- Isoler les objets connectés dans un **VLAN invité/IoT** (semestre 2).

## 5. Commandes de vérification

```bash
# Conteneurs et santé
docker compose ps

# Interfaces d'administration : uniquement 127.0.0.1
lsof -nP -iTCP -sTCP:LISTEN | grep -E ':(3001|8080|8081)\b'

# Aucune exposition depuis le LAN par défaut (doit échouer)
curl --max-time 3 "http://$(ipconfig getifaddr en0):8081/"
dig +time=2 +tries=1 @$(ipconfig getifaddr en0) google.com

# DNS et interfaces admin liés à 127.0.0.1 par défaut
docker compose config | grep -E 'host_ip|published'

# Le mot de passe Pi-hole n'apparaît plus dans l'environnement du conteneur
docker inspect pihole --format '{{range .Config.Env}}{{println .}}{{end}}' | grep -i password

# Options de sécurité Kuma
docker inspect uptime-kuma --format 'User={{.Config.User}} ReadOnly={{.HostConfig.ReadonlyRootfs}} SecurityOpt={{.HostConfig.SecurityOpt}}'

# Vérifications locales (Compose, script, gitleaks)
make check

# Scan de l'historique Git
gitleaks git . --no-banner --redact
```
