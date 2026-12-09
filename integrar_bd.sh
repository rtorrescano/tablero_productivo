#!/usr/bin/env bash
set -euo pipefail
umask 077
cd "$(dirname "$0")"
[[ $# == 1 ]] || { echo 'Uso: bash integrar_bd.sh /ruta/respaldo_mac'; exit 1; }
SRC=$(cd "$1" && pwd)
(cd "$SRC"; if command -v sha256sum >/dev/null; then sha256sum -c SHA256SUMS.txt; else shasum -a 256 -c SHA256SUMS.txt; fi)
[[ ! -e respaldos/dashboard.dump ]] || { echo 'Ya existe dump; no se sobrescribe'; exit 1; }
for f in dashboard.dump inventario.txt versiones.txt preflight_origen.txt; do cp "$SRC/$f" "respaldos/$f"; chmod 600 "respaldos/$f"; done
(cd respaldos; if command -v sha256sum >/dev/null; then sha256sum aplicativo.tar.gz dashboard.dump inventario.txt versiones.txt preflight_origen.txt; else shasum -a 256 aplicativo.tar.gz dashboard.dump inventario.txt versiones.txt preflight_origen.txt; fi > SHA256SUMS.txt)
echo 'Paquete integrado. Mantener privado.'
