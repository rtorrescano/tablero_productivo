#!/usr/bin/env bash
set -euo pipefail
[[ $EUID == 0 ]]
systemctl disable --now dashboard-v1
if [[ -f /etc/nginx/conf.d/dashboard-v1.conf ]]; then
 mv /etc/nginx/conf.d/dashboard-v1.conf /etc/nginx/conf.d/dashboard-v1.conf.disabled
 nginx -t && systemctl reload nginx
fi
echo 'Servicio detenido; código, configuración y BD conservados. No equivale a restaurar una versión previa.'
