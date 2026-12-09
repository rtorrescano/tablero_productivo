#!/bin/bash
set -euo pipefail
umask 077
export PATH="/Library/PostgreSQL/18/bin:$PATH"
SRC=/Applications/Desarrollos/dashboard_rc6_0
OUT="$HOME/despliegue_v1.0.0_$(date +%Y%m%d_%H%M%S)"
mkdir "$OUT"; mkdir "$OUT/app"
cd "$SRC"
[[ -f .env.mac_preprod && -x .venv/bin/python && -f mvs_helpers.py ]]
set -a; source .env.mac_preprod; set +a
[[ $DB_NAME == dashboard_rc6_mac && $DB_USER == dashboard_rc6_mac_app && $DB_HOST == 127.0.0.1 && $DB_PORT == 5432 ]]
[[ ${DJANGO_ETL_ENABLED:-0} == 0 ]]
.venv/bin/python -m pip check
.venv/bin/python -m gunicorn --version
.venv/bin/python manage.py migrate --check
.venv/bin/python manage.py shell < deploy/rc6/preflight.py > "$OUT/preflight_origen.txt"
# Solo código y recursos fuente; no copiar entornos, datos privados ni secretos.
for p in config catalogos tableros usuarios templates scripts; do
 rsync -a --exclude='__pycache__' --exclude='*.pyc' --exclude='.env*' --exclude='*.dump' --exclude='*.bak' --exclude='*.key' --exclude='*.pem' --exclude='*.sqlite3' --exclude='*.xlsx' --exclude='*.csv' --exclude='media' --exclude='logs' "$p" "$OUT/app/"
done
cp manage.py mvs_helpers.py requirements.txt "$OUT/app/"
if [[ -d static ]]; then rsync -a static "$OUT/app/"; fi
mkdir -p "$OUT/app/deploy/rc6"
cp deploy/rc6/preflight.py "$OUT/app/deploy/rc6/"
.venv/bin/python -m pip freeze > "$OUT/app/requirements.lock.txt"
.venv/bin/python --version > "$OUT/versiones.txt"
pg_dump --version >> "$OUT/versiones.txt"
# El administrador puede leer todos los objetos; no usar la contraseña de la app.
pg_dump -h 127.0.0.1 -p 5432 -U postgres -W -Fc --no-owner --no-acl -f "$OUT/dashboard.dump" dashboard_rc6_mac
pg_restore -l "$OUT/dashboard.dump" > "$OUT/inventario.txt"
(cd "$OUT/app"; tar -czf "$OUT/aplicativo.tar.gz" .)
rm -rf "$OUT/app"
(cd "$OUT"; shasum -a 256 aplicativo.tar.gz dashboard.dump inventario.txt versiones.txt preflight_origen.txt > SHA256SUMS.txt)
printf 'Respaldo generado en %s\n' "$OUT"
