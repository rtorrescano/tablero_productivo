#!/usr/bin/env bash
set -euo pipefail
source /etc/os-release
printf 'Linux: %s\nArquitectura: %s\n' "$PRETTY_NAME" "$(uname -m)"
case "$ID" in debian|ubuntu) gestor=apt;; rocky|almalinux|rhel|fedora) gestor=dnf;; *) echo 'Distribución no soportada automáticamente'; exit 1;; esac
echo "Gestor: $gestor"
[[ $(ps -p 1 -o comm=) == systemd ]] || { echo 'Se requiere systemd'; exit 1; }
free -h; df -h /opt; nproc
for c in python3 python3.12 python3.13 psql pg_restore nginx openssl; do command -v "$c" || true; done
ss -lntp || true
