#!/usr/bin/env bash
set -Eeuo pipefail

# Run once from idempotent cloud-init/custom data. The provisioning author must
# stage monitoring/ at CONFIG_SOURCE and scripts/ at SCRIPTS_SOURCE before invocation.
CONFIG_SOURCE="${CONFIG_SOURCE:-/opt/labassist/bootstrap-config}"
SCRIPTS_SOURCE="${SCRIPTS_SOURCE:-/opt/labassist/bootstrap-config/scripts}"
[[ $EUID -eq 0 ]] || { echo "bootstrap.sh must run as root." >&2; exit 77; }
[[ -d "$CONFIG_SOURCE" ]] || { echo "Missing monitoring configuration directory: $CONFIG_SOURCE" >&2; exit 66; }
export DEBIAN_FRONTEND=noninteractive

apt-get update
apt-get install -y --no-install-recommends ca-certificates curl gnupg unzip jq python3 \
  nginx prometheus prometheus-node-exporter prometheus-blackbox-exporter crudini openssl

# Microsoft-maintained Azure CLI repository, signed by Microsoft's package key.
install -d -m 0755 /etc/apt/keyrings
curl --fail --silent --show-error --location https://packages.microsoft.com/keys/microsoft.asc |
  gpg --dearmor --yes -o /etc/apt/keyrings/microsoft.gpg
chmod 0644 /etc/apt/keyrings/microsoft.gpg
. /etc/os-release
printf 'deb [arch=%s signed-by=/etc/apt/keyrings/microsoft.gpg] https://packages.microsoft.com/repos/azure-cli/ %s main\n' \
  "$(dpkg --print-architecture)" "$VERSION_CODENAME" > /etc/apt/sources.list.d/azure-cli.list

# Grafana's official signed apt repository. The package is updated only when
# this idempotent bootstrap runs; pin an exact package version per trainer policy.
curl --fail --silent --show-error --location https://apt.grafana.com/gpg.key |
  gpg --dearmor --yes -o /etc/apt/keyrings/grafana.gpg
chmod 0644 /etc/apt/keyrings/grafana.gpg
printf 'deb [signed-by=/etc/apt/keyrings/grafana.gpg] https://apt.grafana.com stable main\n' \
  > /etc/apt/sources.list.d/grafana.list
apt-get update
apt-get install -y --no-install-recommends azure-cli grafana

install -d -o prometheus -g prometheus -m 0750 /var/lib/prometheus
install -d -o root -g prometheus -m 0750 /etc/prometheus
install -d -o root -g root -m 0755 /opt/labassist/releases
install -d -o root -g root -m 0755 /etc/grafana/dashboards
install -d -o root -g root -m 0755 /etc/grafana/provisioning/datasources
install -d -o root -g root -m 0755 /etc/grafana/provisioning/dashboards
install -d -o root -g root -m 0755 /usr/local/sbin

install -m 0644 "$CONFIG_SOURCE/prometheus.yml" /etc/prometheus/prometheus.yml
install -m 0644 "$CONFIG_SOURCE/blackbox.yml" /etc/prometheus/blackbox.yml
install -m 0644 "$CONFIG_SOURCE/alert-rules.yml" /etc/prometheus/alert-rules.yml
install -m 0644 "$CONFIG_SOURCE/grafana-dashboard.json" /etc/grafana/dashboards/labassist-sre.json
install -m 0644 "$CONFIG_SOURCE/grafana-provisioning/datasources/prometheus.yml" /etc/grafana/provisioning/datasources/labassist.yml
install -m 0644 "$CONFIG_SOURCE/grafana-provisioning/dashboards/provider.yml" /etc/grafana/provisioning/dashboards/labassist.yml

cat > /etc/nginx/sites-available/labassist <<'NGINX'
server {
    listen 127.0.0.1:80 default_server;
    listen [::1]:80 default_server;
    server_name _;
    root /opt/labassist/current;
    index index.html;
    server_tokens off;

    location / {
        try_files $uri $uri/ =404;
        add_header X-Content-Type-Options nosniff always;
        add_header Referrer-Policy no-referrer always;
    }
}
NGINX
rm -f /etc/nginx/sites-enabled/default
ln -sfn /etc/nginx/sites-available/labassist /etc/nginx/sites-enabled/labassist

cat > /etc/systemd/system/prometheus-blackbox-exporter.service <<'UNIT'
[Unit]
Description=Prometheus Blackbox Exporter
After=network-online.target

[Service]
User=prometheus
Group=prometheus
ExecStart=/usr/bin/prometheus-blackbox-exporter --config.file=/etc/prometheus/blackbox.yml --web.listen-address=127.0.0.1:9115
Restart=on-failure
NoNewPrivileges=true
ProtectSystem=strict
ProtectHome=true

[Install]
WantedBy=multi-user.target
UNIT
install -d -m 0755 /etc/systemd/system/prometheus-node-exporter.service.d
cat > /etc/systemd/system/prometheus-node-exporter.service.d/override.conf <<'UNIT'
[Service]
ExecStart=
ExecStart=/usr/bin/prometheus-node-exporter --web.listen-address=127.0.0.1:9100
UNIT
install -d -m 0755 /etc/systemd/system/prometheus.service.d
cat > /etc/systemd/system/prometheus.service.d/override.conf <<'UNIT'
[Service]
ExecStart=
ExecStart=/usr/bin/prometheus --config.file=/etc/prometheus/prometheus.yml --storage.tsdb.path=/var/lib/prometheus/metrics2 --web.console.templates=/etc/prometheus/consoles --web.console.libraries=/etc/prometheus/console_libraries --web.listen-address=127.0.0.1:9090 --web.external-url=http://127.0.0.1:9090 --storage.tsdb.retention.time=15d
UNIT

for entry in "verify.sh:labassist-verify" "deploy.sh:labassist-deploy" "rollback.sh:labassist-rollback"; do
  source_name="${entry%%:*}"
  target_name="${entry##*:}"
  [[ -f "$SCRIPTS_SOURCE/$source_name" ]] || { echo "Missing required script: $SCRIPTS_SOURCE/$source_name" >&2; exit 66; }
  install -m 0755 "$SCRIPTS_SOURCE/$source_name" "/usr/local/sbin/$target_name"
done

crudini --set /etc/grafana/grafana.ini server http_addr 127.0.0.1
crudini --set /etc/grafana/grafana.ini server http_port 3000
crudini --set /etc/grafana/grafana.ini server domain localhost
crudini --set /etc/grafana/grafana.ini server root_url '%(protocol)s://%(domain)s:%(http_port)s/'
crudini --set /etc/grafana/grafana.ini security cookie_secure false
crudini --set /etc/grafana/grafana.ini security disable_gravatar true
crudini --set /etc/grafana/grafana.ini users allow_sign_up false
crudini --set /etc/grafana/grafana.ini users viewers_can_edit false
crudini --set /etc/grafana/grafana.ini auth.anonymous enabled false

systemctl daemon-reload
if systemctl is-active --quiet grafana-server; then
  systemctl stop grafana-server
fi
password_file=/root/.labassist-grafana-bootstrap-password
if [[ ! -s "$password_file" ]]; then
  umask 077
  password="$(openssl rand -base64 36 | tr -d '\n')"
  grafana-cli --homepath /usr/share/grafana admin reset-admin-password "$password"
  printf '%s\n' "$password" > "$password_file"
  chmod 0600 "$password_file"
fi
for service in nginx prometheus prometheus-node-exporter prometheus-blackbox-exporter grafana-server; do
  systemctl enable --now "$service"
done
nginx -t
systemctl is-active --quiet walinuxagent || systemctl is-active --quiet waagent || {
  echo "Azure VM agent is not ready; check the image's waagent service." >&2; exit 1;
}
printf 'BOOTSTRAP_OK nginx=active prometheus=active node_exporter=active blackbox=active grafana=active\n'
