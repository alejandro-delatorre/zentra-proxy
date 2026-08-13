#!/bin/bash
set -euo pipefail

ZBX_TAG="7.0.27"
PKG_VERSION="${ZBX_TAG}-1"
WORKDIR="$(pwd)/_build"
SRC_DIR="${WORKDIR}/zbx-src"
PKGROOT="${WORKDIR}/pkgroot"
DIST_DIR="$(pwd)/dist"

echo "==> [1/9] Dependencias de build"
apt-get update -qq
apt-get install -y -qq \
    git build-essential autoconf automake libtool pkg-config \
    libsqlite3-dev libpcre2-dev zlib1g-dev libssl-dev libcurl4-openssl-dev \
    libevent-dev \
    >/dev/null

rm -rf "${WORKDIR}" "${DIST_DIR}"
mkdir -p "${WORKDIR}" "${DIST_DIR}"

echo "==> [2/9] Clonando código fuente oficial (tag ${ZBX_TAG})"
git clone --depth 1 --branch "${ZBX_TAG}" https://github.com/zabbix/zabbix.git "${SRC_DIR}" -q

cd "${SRC_DIR}"

echo "==> [3/9] Parcheando strings de marca"

sed -i \
    -e 's/title_message\[\] = "zabbix_proxy"/title_message[] = "zentra_proxy"/' \
    -e 's/syslog_app_name\[\] = "zabbix_proxy"/syslog_app_name[] = "zentra_proxy"/' \
    -e 's/Zabbix Proxy stopped\. Zabbix %s (revision %s)\./Zentra Proxy stopped. Engine build %s (rev %s)./' \
    -e 's/Starting Zabbix Proxy (%s) \[%s\]\. Zabbix %s (revision %s)\./Starting Zentra Proxy (%s) [%s]. Engine build %s (rev %s)./g' \
    -e 's/A Zabbix daemon that collects monitoring data from devices and sends it to/A Zentra daemon that collects monitoring data from devices and sends it to/' \
    -e 's/"Zabbix server\."/"Zentra core."/' \
    -e 's/Run Zabbix proxy in foreground/Run Zentra proxy in foreground/' \
    -e 's/database is not a Zabbix database/database is not a Zentra database/' \
    -e 's/Zabbix proxy cannot work with a/Zentra proxy cannot work with a/' \
    -e 's/" Zabbix server database", zbx_config_dbhigh->config_dbname);/" Zentra core database", zbx_config_dbhigh->config_dbname);/' \
    src/zabbix_proxy/proxy.c

sed -i \
    -e 's/printf("%s (Zabbix) %s\\n", title_message, ZABBIX_VERSION);/printf("%s (Zentra) %s\\n", title_message, ZABBIX_VERSION);/' \
    src/libs/zbxcommon/misc.c

sed -i \
    -e 's#Report bugs to: <https://support.zabbix.com>#Report bugs to: <soporte@nuanet.com.mx>#' \
    -e 's#Zabbix home page: <https://www.zabbix.com>#Zentra: <https://zentra.nuanet.com.mx>#' \
    -e 's#"Documentation: <https://www.zabbix.com/documentation>\\n"##' \
    src/libs/zbxbincommon/bincommon.c

sed -i \
    -e 's#PROXY_CONFIG_FILE="\${sysconfdir}/zabbix_proxy.conf"#PROXY_CONFIG_FILE="\${sysconfdir}/zentra_proxy.conf"#' \
    -e 's#\${datadir}/zabbix/#${datadir}/zentra/#g' \
    configure.ac

sed -i \
    -e 's/This is a configuration file for Zabbix proxy daemon/This is a configuration file for Zentra Proxy/' \
    -e '/To get more information about Zabbix, visit https:\/\/www.zabbix.com/d' \
    conf/zabbix_proxy.conf

# {ZABBIX_REVISION} solo se sustituye en el dist-hook oficial (make dist),
# no en un build directo desde git — lo resolvemos a mano.
sed -i "s/{ZABBIX_REVISION}/$(git rev-parse --short HEAD)/g" include/version.h

echo "==> [4/9] Regenerando autotools"
autoreconf -fvi

echo "==> [5/9] Configurando build"
./configure \
    --enable-proxy --enable-ipv6 --with-sqlite3 --with-libpcre2 --with-openssl --with-net-snmp \
    --sysconfdir=/etc/zentra --localstatedir=/var --prefix=/usr \
    >/dev/null

echo "==> [6/9] Compilando (desde la raíz, no solo src/zabbix_proxy)"
make -j"$(nproc)"

echo "==> [7/9] Verificación de marca antes de empaquetar"
TMP_CHECK="$(mktemp)"
cp src/zabbix_proxy/zabbix_proxy "${TMP_CHECK}"
echo "  -- esperado: SOLO debe aparecer la línea de Copyright/AGPL --"
{ "${TMP_CHECK}" -V; "${TMP_CHECK}" -h; } 2>&1 | grep -ni zabbix || true
rm -f "${TMP_CHECK}"

echo "==> [8/9] Ensamblando paquete .deb"
rm -rf "${PKGROOT}"
mkdir -p "${PKGROOT}/usr/sbin" "${PKGROOT}/etc/zentra" "${PKGROOT}/lib/systemd/system" "${PKGROOT}/DEBIAN"

cp src/zabbix_proxy/zabbix_proxy "${PKGROOT}/usr/sbin/zentra-proxy"
strip --strip-unneeded "${PKGROOT}/usr/sbin/zentra-proxy"
chmod 755 "${PKGROOT}/usr/sbin/zentra-proxy"

cp conf/zabbix_proxy.conf "${PKGROOT}/etc/zentra/zentra_proxy.conf"
sed -i \
    -e 's/^# ProxyMode=0/ProxyMode=0/' \
    -e 's/^Server=.*/Server=__ZENTRA_CORE_HOST__/' \
    -e 's/^Hostname=.*/Hostname=__ZENTRA_PROXY_HOSTNAME__/' \
    "${PKGROOT}/etc/zentra/zentra_proxy.conf" 2>/dev/null || true

cat >> "${PKGROOT}/etc/zentra/zentra_proxy.conf" <<'EOC'

############ Zentra overrides ############
LogFile=/var/log/zentra/zentra-proxy.log
LogFileSize=10
PidFile=/run/zentra/zentra-proxy.pid
DBName=/var/lib/zentra/zentra_proxy.db
EOC

cp "$(dirname "$0")/zentra-proxy.service" "${PKGROOT}/lib/systemd/system/zentra-proxy.service"

PKG_SIZE=$(du -sk "${PKGROOT}" | cut -f1)
cat > "${PKGROOT}/DEBIAN/control" <<EOC
Package: zentra-proxy
Version: ${PKG_VERSION}
Section: net
Priority: optional
Architecture: amd64
Installed-Size: ${PKG_SIZE}
Depends: libsqlite3-0, libpcre2-8-0, libssl3, libcurl4, libevent-2.1-7, libevent-extra-2.1-7, libevent-pthreads-2.1-7, libsnmp40
Maintainer: Nuanet <soporte@nuanet.com.mx>
Description: Zentra Monitoring Proxy
 Componente recolector de Zentra (Nuanet Monitoring-as-a-Service).
 Recopila métricas de disponibilidad y desempeño y las reporta de
 forma cifrada al núcleo central de Zentra.
EOC

echo "/etc/zentra/zentra_proxy.conf" > "${PKGROOT}/DEBIAN/conffiles"

cat > "${PKGROOT}/DEBIAN/postinst" <<'EOC'
#!/bin/bash
set -e
getent group zentra >/dev/null || groupadd --system zentra
getent passwd zentra >/dev/null || useradd --system --gid zentra --no-create-home \
    --home-dir /var/lib/zentra --shell /usr/sbin/nologin zentra

mkdir -p /var/log/zentra /var/lib/zentra /run/zentra
chown -R zentra:zentra /var/log/zentra /var/lib/zentra /run/zentra
chmod 750 /var/log/zentra /var/lib/zentra /run/zentra
chown root:zentra /etc/zentra/zentra_proxy.conf
chmod 640 /etc/zentra/zentra_proxy.conf

systemctl daemon-reload
echo ""
echo "Zentra Proxy instalado. Antes de iniciar:"
echo "  1) Edita /etc/zentra/zentra_proxy.conf (Server / Hostname)"
echo "  2) systemctl enable --now zentra-proxy"
EOC
chmod 755 "${PKGROOT}/DEBIAN/postinst"

cat > "${PKGROOT}/DEBIAN/prerm" <<'EOC'
#!/bin/bash
set -e
systemctl stop zentra-proxy 2>/dev/null || true
EOC
chmod 755 "${PKGROOT}/DEBIAN/prerm"

echo "==> [9/9] Empaquetando"
dpkg-deb --build --root-owner-group "${PKGROOT}" "${DIST_DIR}/zentra-proxy_${PKG_VERSION}_amd64.deb"

echo ""
echo "Listo: ${DIST_DIR}/zentra-proxy_${PKG_VERSION}_amd64.deb"
