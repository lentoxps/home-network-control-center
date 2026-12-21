#!/usr/bin/env bash
# Libère le port 53 dans la VM Colima (dnsmasq) et configure le DNS de la VM.
# À lancer une fois Colima démarré : ./scripts/fix-colima-dns.sh
set -euo pipefail

if ! colima status >/dev/null 2>&1; then
  echo "Colima n'est pas démarré. Lancez d'abord :"
  echo "  colima start --port-forwarder grpc"
  exit 1
fi

echo "1/3 — Désactivation de dnsmasq dans la VM..."
colima ssh -- sudo systemctl disable --now dnsmasq || true

echo "2/3 — Configuration de /etc/resolv.conf..."
colima ssh -- sudo rm -f /etc/resolv.conf
colima ssh -- bash -c 'printf "nameserver 192.168.5.2\nnameserver 1.1.1.1\n" | sudo tee /etc/resolv.conf >/dev/null'

echo "3/3 — Vérification DNS dans la VM..."
colima ssh -- getent hosts google.com

echo "OK. Redémarrez la stack si nécessaire :"
echo "  docker compose up -d"
