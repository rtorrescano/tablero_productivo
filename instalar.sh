#!/usr/bin/env bash
set -euo pipefail
umask 077
[[ $EUID == 0 && $# -le 1 ]] || { echo 'Uso: sudo bash instalar.sh /ruta/respaldos'; exit 1; }
KIT=$(cd "$(dirname "$0")"; pwd); SRC=$(realpath "${1:-$KIT/respaldos}")
DEST=/opt/dashboard/releases/v1.0.0; CONF=/etc/dashboard-v1; SVC=dashboard-v1; OSUSER=dashboardv1
bash "$KIT/diagnostico.sh"
(cd "$SRC"; sha256sum -c SHA256SUMS.txt; gzip -t aplicativo.tar.gz)
for p in "$DEST" "$CONF" /etc/systemd/system/dashboard-v1.service /etc/nginx/conf.d/dashboard-v1.conf; do [[ ! -e $p ]] || { echo "Ya existe $p; detener y revisar"; exit 1; }; done
! id "$OSUSER" >/dev/null 2>&1 || { echo 'Usuario Linux ya existe'; exit 1; }
for p in 8016 8443; do [[ -z $(ss -H -lnt "sport = :$p") ]] || { echo "Puerto ocupado: $p"; exit 1; }; done
for c in nginx openssl curl runuser systemctl; do command -v "$c" >/dev/null; done
PY=${PYTHON_BIN:-python3}; "$PY" -c 'import sys; assert (3,12)<=sys.version_info[:2]<=(3,13), "Requiere Python 3.12 o 3.13"'
PG_BIN=${PG_BIN:-/usr/lib/postgresql/18/bin}; [[ -x $PG_BIN/psql ]] || PG_BIN=/usr/pgsql-18/bin
export PATH="$PG_BIN:$PATH"
pg_restore --version | grep -E ' 18\.'
export PGPORT=${PGPORT:-5432}; [[ $PGPORT =~ ^[0-9]+$ ]]
pg(){ runuser -u postgres -- psql -X -v ON_ERROR_STOP=1 -p "$PGPORT" "$@"; }
[[ $(pg -At -d postgres -c 'SHOW server_version_num') =~ ^18[0-9]{4}$ ]]
[[ $(pg -At -d postgres -c "SELECT count(*) FROM pg_available_extensions WHERE name IN ('postgis','pgcrypto')") == 2 ]]
[[ $(pg -At -d postgres -c "SELECT count(*) FROM pg_database WHERE datname='dashboard_v1_prod'") == 0 ]]
[[ $(pg -At -d postgres -c "SELECT count(*) FROM pg_roles WHERE rolname='dashboard_v1_app'") == 0 ]]
pg_restore -l "$SRC/dashboard.dump" >/dev/null
nginx -t
# No extraer rutas absolutas, enlaces ni archivos especiales.
"$PY" - "$SRC/aplicativo.tar.gz" <<'PYCODE'
import sys,tarfile
from pathlib import PurePosixPath
with tarfile.open(sys.argv[1]) as t:
 for m in t:
  p=PurePosixPath(m.name)
  if p.is_absolute() or '..' in p.parts or not (m.isfile() or m.isdir()): raise SystemExit('Entrada insegura: '+m.name)
  if any(x in ('.git','.venv','.etl_private') or (x.startswith('.env') and not x.endswith('.example')) for x in p.parts): raise SystemExit('Archivo privado: '+m.name)
PYCODE
read -r -p 'Instalar en acceso privado, creando BD y servicio nuevos? Escriba SI: ' ok; [[ $ok == SI ]]
useradd --system --user-group --no-create-home --shell /usr/sbin/nologin "$OSUSER"
install -d -m 0755 "$DEST"; install -d -m 0750 -o root -g "$OSUSER" "$CONF"
tar --no-same-owner --no-same-permissions -xzf "$SRC/aplicativo.tar.gz" -C "$DEST"
cd "$DEST"; [[ -f manage.py && -f requirements.lock.txt && -f deploy/rc6/preflight.py ]]
"$PY" -m venv .venv
.venv/bin/python -m pip install -r requirements.lock.txt
.venv/bin/python -m pip check
.venv/bin/python -m gunicorn --version
PASS=$(openssl rand -hex 32); SECRET=$(openssl rand -hex 48)
# Contraseña aleatoria hexadecimal; SQL por stdin, no argumentos de proceso.
pg -d postgres <<SQL
CREATE ROLE dashboard_v1_app LOGIN PASSWORD '$PASS' NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS;
CREATE DATABASE dashboard_v1_prod OWNER dashboard_v1_app;
REVOKE CONNECT ON DATABASE dashboard_v1_prod FROM PUBLIC;
SQL
pg -d dashboard_v1_prod <<'SQL'
CREATE EXTENSION postgis;
CREATE EXTENSION pgcrypto;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.spatial_ref_sys TO dashboard_v1_app;
SQL
LIST=$(mktemp); trap 'rm -f "$LIST"; pg -d dashboard_v1_prod -c "REVOKE SELECT, INSERT, UPDATE, DELETE ON public.spatial_ref_sys FROM dashboard_v1_app;" >/dev/null || true' EXIT
pg_restore -l "$SRC/dashboard.dump" | sed '/COMMENT.*EXTENSION/s/^/;/' > "$LIST"; chown postgres "$LIST"
runuser -u postgres -- pg_restore -p "$PGPORT" -d dashboard_v1_prod --role=dashboard_v1_app --no-owner --no-acl --exit-on-error --single-transaction -L "$LIST" < "$SRC/dashboard.dump"
pg -d dashboard_v1_prod -c 'REVOKE SELECT, INSERT, UPDATE, DELETE ON public.spatial_ref_sys FROM dashboard_v1_app;'
rm -f "$LIST"; trap - EXIT
cat > "$CONF/app.env" <<ENV
DJANGO_SETTINGS_MODULE=config.settings
DJANGO_DEBUG=0
DJANGO_SECRET_KEY=$SECRET
DJANGO_ALLOWED_HOSTS=localhost,127.0.0.1
DJANGO_CSRF_TRUSTED_ORIGINS=https://localhost:8443
DJANGO_TRUST_PROXY=1
DJANGO_HSTS_SECONDS=0
DJANGO_ETL_ENABLED=0
DJANGO_RC5_RESTRICTED=1
DJANGO_GOLD_EXPORT_ENABLED=0
DJANGO_PUBLIC_EXPORT_ENABLED=0
DB_NAME=dashboard_v1_prod
DB_USER=dashboard_v1_app
DB_PASSWORD=$PASS
DB_HOST=127.0.0.1
DB_PORT=$PGPORT
ETL_PRIVATE_DIR=/var/lib/dashboard-v1/private
ENV
unset PASS SECRET
chown root:$OSUSER "$CONF/app.env"; chmod 640 "$CONF/app.env"
set -a; source "$CONF/app.env"; set +a
.venv/bin/python manage.py check --database default
.venv/bin/python manage.py migrate --check
.venv/bin/python manage.py shell < deploy/rc6/preflight.py
.venv/bin/python manage.py collectstatic --noinput
chown -R root:root "$DEST"; chmod -R a+rX,go-w "$DEST"
install -d -o "$OSUSER" -g "$OSUSER" -m 0700 /var/lib/dashboard-v1/private
openssl req -x509 -newkey rsa:3072 -nodes -days 30 -subj /CN=localhost -addext 'subjectAltName=DNS:localhost,IP:127.0.0.1' -keyout "$CONF/local.key" -out "$CONF/local.crt"
install -m 0644 "$KIT/dashboard-v1.service" /etc/systemd/system/dashboard-v1.service
install -m 0644 "$KIT/nginx-v1.conf" /etc/nginx/conf.d/dashboard-v1.conf
nginx -t
systemctl daemon-reload; systemctl start dashboard-v1
if systemctl is-active --quiet nginx; then systemctl reload nginx; else systemctl start nginx; fi
curl --fail --cacert "$CONF/local.crt" https://localhost:8443/ --retry 5 --retry-connrefused --retry-delay 2 -o /dev/null
systemctl enable dashboard-v1
echo 'Instalación privada completada. No habilitar acceso público sin certificación.'
