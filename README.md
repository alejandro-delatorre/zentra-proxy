# Zentra Proxy
Componente recolector de Zentra (Nuanet Monitoring-as-a-Service).

## Instalación

Descarga el `.deb` correcto según tu versión de Ubuntu desde [Releases](../../releases/latest):

**Ubuntu 24.04 (Noble):**
```bash
wget https://github.com/alejandro-delatorre/zentra-proxy/releases/latest/download/zentra-proxy_7.0.27-1_amd64.deb
sudo dpkg -i zentra-proxy_7.0.27-1_amd64.deb
```

**Ubuntu 22.04 (Jammy):**
```bash
wget https://github.com/alejandro-delatorre/zentra-proxy/releases/latest/download/zentra-proxy_7.0.27-1_amd64_jammy.deb
sudo dpkg -i zentra-proxy_7.0.27-1_amd64_jammy.deb
```

Ambos builds están compilados nativamente contra la libc de su respectivo OS — no requieren symlinks ni `--ignore-depends`.

## Post-instalación
1. Edita `/etc/zentra/zentra_proxy.conf` — configura `Server`, `Hostname`, y PSK (`TLSConnect=psk`, `TLSPSKIdentity`, `TLSPSKFile`)
2. `sudo systemctl enable --now zentra-proxy`

## Build
El script `build.sh` compila desde el source oficial de Zabbix (tag configurado en `ZBX_TAG`) y aplica el rebranding Zentra. Debe correrse **nativamente** en el OS objetivo (no en contenedor/WSL de otra versión) para evitar incompatibilidades de glibc/libevent entre releases de Ubuntu.
