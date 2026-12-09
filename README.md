# Instalador integral v1.0.0 — RC6.0.1
Incluye el código de dashboard_rc6_0_1_despliegue_integral.zip, empaquetado como respaldos/aplicativo.tar.gz. No es una copia verificada de la última instalación Mac. Se conserva requirements.txt y se añade requirements.lock.txt con Gunicorn 23.0.0 como decisión de empaquetado; no se ha resuelto ni probado en Linux. No incluye el dump real de 49 MB, que permanece en la Mac.

## Integrar la base en Mac antes de entregar
Descomprimir el ZIP, entrar a instalador_integral_v1 y ejecutar:

    bash integrar_bd.sh ~/despliegue_v1.0.0_20261208_141756

Verifica los hashes originales y copia el dump y evidencias, sin sustituir el código incluido. Genera un manifiesto nuevo. Para usar exactamente el código aprobado en Mac en lugar del incluido, copiar también su aplicativo.tar.gz ANTES de integrar la BD. Comparar versiones y cambios antes de autorizar.

    cd ..
    umask 077
    tar -czf dashboard_v1_entrega.tar.gz instalador_integral_v1
    chmod 600 dashboard_v1_entrega.tar.gz
    shasum -a 256 dashboard_v1_entrega.tar.gz > dashboard_v1_entrega.sha256

Transferir ambos por canal autorizado y almacenar cifrado; el paquete contiene datos individuales. No publicar ni enviar por correo abierto.

## En Linux
Verificar hash con sha256sum -c dashboard_v1_entrega.sha256 y extraer en directorio privado. Entrar a instalador_integral_v1.

    bash diagnostico.sh

Revisar distribución, arquitectura, puertos y recursos. Debian/Ubuntu APT o Rocky/Alma/RHEL/Fedora DNF; soporte condicionado. Requiere systemd, Python 3.12/3.13, PostgreSQL 18 servidor/cliente, PostGIS, pgcrypto, NGINX. Instalar PostgreSQL/PostGIS según distribución y política institucional; no se agregan repositorios ni se inicializan clústeres automáticamente. Revisar SELinux sin desactivarlo. Con autorización:

    sudo bash preparar.sh
    sudo bash instalar.sh

El instalador exige dump y manifiesto completos, crea BD y rol independientes, credenciales aleatorias, entorno virtual, verifica migraciones sin aplicarlas, ocho controles de datos, configura Gunicorn/systemd/NGINX privado. Si falla, no reejecutar sin revisar restos. No borra bases existentes. Los scripts ejecutan código confiable con privilegios administrativos: revisar procedencia. Puede seleccionar PYTHON_BIN, PG_BIN y PGPORT mediante sudo env. Requiere autenticación local postgres por socket y TCP con contraseña para app.

## Validación
    sudo systemctl status dashboard-v1 --no-pager
    sudo journalctl -u dashboard-v1 -n 100 --no-pager
    sudo curl --cacert /etc/dashboard-v1/local.crt https://localhost:8443/ -o /dev/null

Acceso por túnel SSH al puerto 8443; verificar certificado local antes de confiar. No habilitar acceso público hasta certificar privacidad, seguridad, rendimiento, restauración y reversión. ETL y exportaciones deshabilitados inicialmente. detener.sh conserva datos y código. No es reversión completa.

Validaciones realizadas: sintaxis Bash, archivo tar y ZIP. No instalación real ni restauración probada. No se garantiza disponibilidad de dependencias en repositorios desconocidos.
