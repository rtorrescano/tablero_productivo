#!/usr/bin/env bash
set -euo pipefail
[[ $EUID == 0 ]]
bash "$(dirname "$0")/diagnostico.sh"
source /etc/os-release
case "$ID" in
 debian|ubuntu) apt-get update; apt-get install --no-install-recommends python3 python3-venv nginx openssl ca-certificates curl postgresql-client-common;;
 rocky|almalinux|rhel|fedora) dnf install python3 nginx openssl ca-certificates curl;;
esac
echo 'PostgreSQL 18 y PostGIS deben estar instalados y activos por el administrador; no se cambia ningún clúster existente.'
