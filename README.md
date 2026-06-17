# Zentra Proxy

Componente recolector de Zentra (Nuanet Monitoring-as-a-Service).

Descarga el `.deb` desde [Releases](../../releases/latest).

## Instalación

```bash
wget https://github.com/alejandro-delatorre/zentra-proxy/releases/latest/download/zentra-proxy_7.0.27-1_amd64.deb
sudo dpkg -i zentra-proxy_7.0.27-1_amd64.deb
```

## Post-instalación

1. Edita `/etc/zentra/zentra_proxy.conf` — configura `Server` y `Hostname`
2. `sudo systemctl enable --now zentra-proxy`
