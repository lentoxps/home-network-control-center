# Dépannage — macOS + Colima

Ce document décrit les ajustements nécessaires pour faire tourner Pi-hole sur macOS
avec Colima.

## 1. Port 53 occupé dans la VM (dnsmasq)

### Symptôme

```text
Error response from daemon: failed to bind host port 0.0.0.0:53/tcp: address already in use
```

### Cause

Colima installe `dnsmasq` dans la VM pour fournir le DNS. Il écoute sur
`127.0.0.1:53` et `192.168.5.1:53`, ce qui empêche Docker de publier le port 53
de Pi-hole.

### Correctif

```bash
colima ssh -- sudo systemctl disable --now dnsmasq
colima ssh -- sudo rm -f /etc/resolv.conf
colima ssh -- bash -c 'printf "nameserver 192.168.5.2\nnameserver 1.1.1.1\n" | sudo tee /etc/resolv.conf >/dev/null'
docker compose up -d
```

Le script [`scripts/fix-colima-dns.sh`](../scripts/fix-colima-dns.sh) applique ces commandes.

### Après une mise à jour de Colima

Vérifier que le service est toujours désactivé :

```bash
colima ssh -- systemctl is-enabled dnsmasq   # doit afficher "disabled"
```

Si nécessaire, relancer le script.

## 2. DNS UDP qui ne répond pas depuis macOS

### Symptôme

```bash
dig @127.0.0.1 google.com        # timeout
dig +tcp @127.0.0.1 google.com   # fonctionne
```

### Cause

Le forwarder de ports par défaut de Colima (`ssh`) ne relaie que le TCP.

### Correctif

Redémarrer Colima avec le forwarder `grpc` (gvproxy), qui supporte l'UDP :

```bash
colima stop
colima start --port-forwarder grpc
```

Le réglage est persisté dans `~/.colima/default/colima.yaml`.

### Vérification

```bash
dig @127.0.0.1 google.com
dig @127.0.0.1 doubleclick.net   # 0.0.0.0 = bloqué
```

## 3. Vérifications rapides

```bash
colima status
docker compose ps
docker compose logs pihole --tail 20
curl -s -o /dev/null -w '%{http_code}\n' http://localhost:8081/admin/
```

## 4. Bonnes pratiques

- Garder le Mac éveillé (Réglages → Batterie) si Pi-hole sert tout le réseau.
- Réserver une IP fixe (bail DHCP) pour le Mac sur la box.
- Après un redémarrage du Mac : `colima start` puis `docker compose up -d`
  (ou `brew services start colima` pour démarrer Colima à l'ouverture de session).
