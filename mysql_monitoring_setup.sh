#!/bin/bash

# MySQL Performance Monitoring Setup Script
# Oracle Linux 9.6 + MySQL 8.0.41
# Stack: Prometheus + Grafana + MySQL Exporter

set -e

echo "=== MySQL Performance Monitoring Setup ==="
echo "Starting installation..."

# Variables
PROMETHEUS_VERSION="2.47.0"
GRAFANA_VERSION="10.2.0"
MYSQLD_EXPORTER_VERSION="0.15.1"
INSTALL_DIR="/opt/monitoring"
PROMETHEUS_USER="prometheus"
GRAFANA_USER="grafana"

# Create users
echo "Creating system users..."
sudo useradd --no-create-home --shell /bin/false ${PROMETHEUS_USER} 2>/dev/null || true
sudo useradd --no-create-home --shell /bin/false ${GRAFANA_USER} 2>/dev/null || true

# Install dependencies
echo "Installing dependencies..."
sudo dnf install -y wget tar

# Create directories
echo "Creating directories..."
sudo mkdir -p ${INSTALL_DIR}/{prometheus,grafana,mysqld_exporter}
sudo mkdir -p /var/lib/prometheus
sudo mkdir -p /etc/prometheus

# === Install Prometheus ===
echo "Installing Prometheus ${PROMETHEUS_VERSION}..."
cd /tmp
wget https://github.com/prometheus/prometheus/releases/download/v${PROMETHEUS_VERSION}/prometheus-${PROMETHEUS_VERSION}.linux-amd64.tar.gz
tar -xzf prometheus-${PROMETHEUS_VERSION}.linux-amd64.tar.gz
sudo cp prometheus-${PROMETHEUS_VERSION}.linux-amd64/prometheus /usr/local/bin/
sudo cp prometheus-${PROMETHEUS_VERSION}.linux-amd64/promtool /usr/local/bin/
sudo cp -r prometheus-${PROMETHEUS_VERSION}.linux-amd64/consoles /etc/prometheus/
sudo cp -r prometheus-${PROMETHEUS_VERSION}.linux-amd64/console_libraries /etc/prometheus/

# Prometheus configuration
sudo tee /etc/prometheus/prometheus.yml > /dev/null <<'EOF'
global:
  scrape_interval: 15s
  evaluation_interval: 15s

scrape_configs:
  - job_name: 'prometheus'
    static_configs:
      - targets: ['localhost:9090']

  - job_name: 'mysql'
    static_configs:
      - targets: ['localhost:9104']
        labels:
          instance: 'mysql-server'
EOF

sudo chown -R ${PROMETHEUS_USER}:${PROMETHEUS_USER} /etc/prometheus /var/lib/prometheus

# Prometheus systemd service
sudo tee /etc/systemd/system/prometheus.service > /dev/null <<EOF
[Unit]
Description=Prometheus
Wants=network-online.target
After=network-online.target

[Service]
User=${PROMETHEUS_USER}
Group=${PROMETHEUS_USER}
Type=simple
ExecStart=/usr/local/bin/prometheus \\
  --config.file=/etc/prometheus/prometheus.yml \\
  --storage.tsdb.path=/var/lib/prometheus/ \\
  --web.console.templates=/etc/prometheus/consoles \\
  --web.console.libraries=/etc/prometheus/console_libraries

[Install]
WantedBy=multi-user.target
EOF

# === Install MySQL Exporter ===
echo "Installing MySQL Exporter ${MYSQLD_EXPORTER_VERSION}..."
cd /tmp
wget https://github.com/prometheus/mysqld_exporter/releases/download/v${MYSQLD_EXPORTER_VERSION}/mysqld_exporter-${MYSQLD_EXPORTER_VERSION}.linux-amd64.tar.gz
tar -xzf mysqld_exporter-${MYSQLD_EXPORTER_VERSION}.linux-amd64.tar.gz
sudo cp mysqld_exporter-${MYSQLD_EXPORTER_VERSION}.linux-amd64/mysqld_exporter /usr/local/bin/
sudo chown ${PROMETHEUS_USER}:${PROMETHEUS_USER} /usr/local/bin/mysqld_exporter

# MySQL Exporter configuration
sudo tee /etc/.mysqld_exporter.cnf > /dev/null <<'EOF'
[client]
user=exporter
password=CHANGE_THIS_PASSWORD
host=localhost
port=3306
EOF

sudo chown ${PROMETHEUS_USER}:${PROMETHEUS_USER} /etc/.mysqld_exporter.cnf
sudo chmod 600 /etc/.mysqld_exporter.cnf

# MySQL Exporter systemd service
sudo tee /etc/systemd/system/mysqld_exporter.service > /dev/null <<EOF
[Unit]
Description=MySQL Exporter
After=network.target

[Service]
User=${PROMETHEUS_USER}
Group=${PROMETHEUS_USER}
Type=simple
ExecStart=/usr/local/bin/mysqld_exporter \\
  --config.my-cnf=/etc/.mysqld_exporter.cnf \\
  --collect.global_status \\
  --collect.info_schema.innodb_metrics \\
  --collect.auto_increment.columns \\
  --collect.info_schema.processlist \\
  --collect.binlog_size \\
  --collect.info_schema.tablestats \\
  --collect.global_variables \\
  --collect.info_schema.query_response_time \\
  --collect.info_schema.userstats \\
  --collect.info_schema.tables \\
  --collect.perf_schema.tablelocks \\
  --collect.perf_schema.file_events \\
  --collect.perf_schema.eventswaits \\
  --collect.perf_schema.indexiowaits \\
  --collect.perf_schema.tableiowaits \\
  --collect.slave_status \\
  --web.listen-address=:9104

[Install]
WantedBy=multi-user.target
EOF

# === Install Grafana ===
echo "Installing Grafana..."
sudo tee /etc/yum.repos.d/grafana.repo > /dev/null <<'EOF'
[grafana]
name=grafana
baseurl=https://rpm.grafana.com
repo_gpgcheck=1
enabled=1
gpgcheck=1
gpgkey=https://rpm.grafana.com/gpg.key
sslverify=1
sslcacert=/etc/pki/tls/certs/ca-bundle.crt
EOF

sudo dnf install -y grafana

# Configure firewall
echo "Configuring firewall..."
sudo firewall-cmd --permanent --add-port=9090/tcp  # Prometheus
sudo firewall-cmd --permanent --add-port=3000/tcp  # Grafana
sudo firewall-cmd --permanent --add-port=9104/tcp  # MySQL Exporter
sudo firewall-cmd --reload 2>/dev/null || echo "Firewall not running"

# Reload systemd and start services
echo "Starting services..."
sudo systemctl daemon-reload
sudo systemctl enable prometheus
sudo systemctl enable mysqld_exporter
sudo systemctl enable grafana-server

echo ""
echo "=== Setup Complete ==="
echo ""
echo "Next steps:"
echo "1. Create MySQL monitoring user:"
echo "   mysql -u root -p"
echo "   > CREATE USER 'exporter'@'localhost' IDENTIFIED BY 'your_secure_password' WITH MAX_USER_CONNECTIONS 3;"
echo "   > GRANT PROCESS, REPLICATION CLIENT, SELECT ON *.* TO 'exporter'@'localhost';"
echo "   > FLUSH PRIVILEGES;"
echo ""
echo "2. Update password in /etc/.mysqld_exporter.cnf"
echo ""
echo "3. Start services:"
echo "   sudo systemctl start prometheus"
echo "   sudo systemctl start mysqld_exporter"
echo "   sudo systemctl start grafana-server"
echo ""
echo "4. Access interfaces:"
echo "   - Prometheus: http://YOUR_SERVER_IP:9090"
echo "   - Grafana: http://YOUR_SERVER_IP:3000 (admin/admin)"
echo "   - MySQL Exporter metrics: http://YOUR_SERVER_IP:9104/metrics"
echo ""
echo "5. In Grafana:"
echo "   - Add Prometheus data source (http://localhost:9090)"
echo "   - Import dashboard ID: 7362 (MySQL Overview)"
echo "   - Import dashboard ID: 14057 (MySQL InnoDB Metrics)"
echo ""
