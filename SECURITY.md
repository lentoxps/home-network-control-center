# Politique de sécurité

## Versions prises en charge

Seule la branche `main` reçoit les correctifs de sécurité. Ce dépôt est un
laboratoire personnel : il n'y a pas de version LTS.

## Signaler une vulnérabilité

Merci de **ne pas ouvrir d'issue publique** pour un problème de sécurité.

Le dépôt étant **privé** (GitHub Free), le signalement privé GitHub via l'onglet Security
n'est pas disponible. En attendant, signaler le problème directement et en privé au
mainteneur. Si le dépôt devient public ou passe sur GitHub Pro :

1. Onglet **Security** du dépôt → **Report a vulnerability**
2. Décrivez le problème, l'impact et les étapes de reproduction
3. Indiquez la version ou le commit concerné

Une réponse sera apportée sous 7 jours ouvrés. Les rapports sont traités de
manière confidentielle jusqu'à la publication d'un correctif.

## Périmètre

- `docker-compose.yml` et configuration des conteneurs
- `scripts/` (script de correctif Colima)
- Documentation et captures d'écran
- Secrets éventuellement exposés dans le dépôt ou son historique

## Mesures en place

- Aucun secret versionné : `.env`, `secrets/` et `data/` sont dans `.gitignore`
- Images Docker épinglées par tag + digest, mises à jour via Dependabot
- Scan `gitleaks` de l'historique Git à chaque push (GitHub Actions, image épinglée par
  digest ; hors périmètre Dependabot → digest revu manuellement chaque trimestre)
- Alertes et correctifs automatiques Dependabot activés (dépôt privé GitHub Free : Secret
  Scanning/Push Protection et protection de branche indisponibles ; le scan gitleaks reste
  exécuté par la CI)
- Interfaces d'administration liées à `127.0.0.1` uniquement ; DNS `53/tcp+udp` lié à
  `127.0.0.1` par défaut (`DNS_BIND=0.0.0.0` dans `.env` pour l'ouvrir au réseau local)
- Mot de passe Pi-hole stocké dans un Docker secret (pas en variable d'environnement)
- Conteneurs durcis (limites RAM/PIDs, rotation des logs ; `cap_drop: ALL` + capacités
  minimales sur Pi-hole et Speedtest ; `no-new-privileges` sur Uptime Kuma et Speedtest ;
  exception `setcap`/`capsh` documentée pour Pi-hole)
- Uptime Kuma 2.x en image *rootless* (utilisateur non-root, système de fichiers
  racine en lecture seule)

## Hors périmètre

- La sécurité physique de la machine et du réseau domestique
- Les risques liés au démon Docker local (accès équivalent root pour l'utilisateur
  du groupe `docker`)
- Les services tiers (Docker Hub, GitHub, fournisseurs DNS `1.1.1.1` / `8.8.8.8`)

Le détail de l'audit et les risques résiduels sont dans
[`docs/securite.md`](docs/securite.md).
