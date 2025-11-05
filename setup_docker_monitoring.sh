#!/bin/bash

# MySQL Performance Monitoring Setup Script
# Oracle Linux 9.6 + MySQL 8.0.41
# Stack: VictoriaMetrics + Grafana + MySQL Exporter + vmalert + Node Exporter
# Docker Compose решение

set -e

echo "╔══════════════════════════════════════════════════════════════╗"
echo "║      MySQL Monitoring Setup - Docker Compose Edition         ║"
echo "╚══════════════════════════════════════════════════════════════╝"
echo ""

# Variables
INSTALL_DIR="/opt/monitoring/docker"
VICTORIAMETRICS_PORT=8428
VMALERT_PORT=8880
GRAFANA_PORT=3000
NODE_EXPORTER_PORT=9100

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Functions
print_success() {
    echo -e "${GREEN}✓${NC} $1"
}

print_error() {
    echo -e "${RED}✗${NC} $1"
}

print_info() {
    echo -e "${YELLOW}→${NC} $1"
}

# Check if running as root
if [ "$EUID" -ne 0 ]; then 
    print_error "Пожалуйста, запустите скрипт с sudo"
    exit 1
fi

print_info "Создание структуры директорий..."

# Create directory structure
mkdir -p ${INSTALL_DIR}/{victoriametrics/data,vmalert/{rules,templates},grafana/{provisioning/{datasources,dashboards},data},alertmanager/{data,templates}}

print_success "Структура директорий создана"

# Create docker-compose.yml
print_info "Создание docker-compose.yml..."

cat > ${INSTALL_DIR}/docker-compose.yml << 'EOF'
version: '3.8'

networks:
  monitoring:
    driver: bridge

volumes:
  victoriametrics_data:
  grafana_data:
  alertmanager_data:

services:
  victoriametrics:
    image: victoriametrics/victoria-metrics:latest
    container_name: victoriametrics
    restart: unless-stopped
    volumes:
      - victoriametrics_data:/victoria-metrics-data
      - ./victoriametrics/promscrape.yml:/etc/prometheus/prometheus.yml:ro
    command:
      - '--storageDataPath=/victoria-metrics-data'
      - '--retentionPeriod=15d'
      - '--httpListenAddr=:8428'
      - '--promscrape.config=/etc/prometheus/prometheus.yml'
    ports:
      - "8428:8428"
    networks:
      - monitoring

  vmalert:
    image: victoriametrics/vmalert:latest
    container_name: vmalert
    restart: unless-stopped
    volumes:
      - ./vmalert/rules:/etc/vmalert/rules:ro
    command:
      - '--datasource.url=http://victoriametrics:8428'
      - '--remoteRead.url=http://victoriametrics:8428'
      - '--remoteWrite.url=http://victoriametrics:8428'
      - '--notifier.url=http://alertmanager:9093'
      - '--rule=/etc/vmalert/rules/*.yml'
      - '--httpListenAddr=:8880'
      - '--evaluationInterval=15s'
    ports:
      - "8880:8880"
    networks:
      - monitoring
    depends_on:
      - victoriametrics
      - alertmanager

  grafana:
    image: grafana/grafana:latest
    container_name: grafana
    restart: unless-stopped
    volumes:
      - grafana_data:/var/lib/grafana
      - ./grafana/provisioning:/etc/grafana/provisioning
    environment:
      - GF_SECURITY_ADMIN_USER=admin
      - GF_SECURITY_ADMIN_PASSWORD=admin
      - GF_USERS_ALLOW_SIGN_UP=false
      - GF_SERVER_ROOT_URL=http://localhost:3000
      - GF_INSTALL_PLUGINS=grafana-clock-panel,grafana-simple-json-datasource,grafana-piechart-panel
    ports:
      - "3000:3000"
    networks:
      - monitoring
    depends_on:
      - victoriametrics

  alertmanager:
    image: prom/alertmanager:latest
    container_name: alertmanager
    restart: unless-stopped
    volumes:
      - ./alertmanager/alertmanager.yml:/etc/alertmanager/alertmanager.yml
      - ./alertmanager/templates:/etc/alertmanager/templates
      - alertmanager_data:/alertmanager
    command:
      - '--config.file=/etc/alertmanager/alertmanager.yml'
      - '--storage.path=/alertmanager'
      - '--web.external-url=http://localhost:9093'
    ports:
      - "9093:9093"
    networks:
      - monitoring

  node-exporter:
    image: prom/node-exporter:latest
    container_name: node-exporter
    restart: unless-stopped
    command:
      - '--path.rootfs=/host'
      - '--path.procfs=/host/proc'
      - '--path.sysfs=/host/sys'
      - '--collector.filesystem.mount-points-exclude=^/(sys|proc|dev|host|etc)($$|/)'
    volumes:
      - /:/host:ro,rslave
    ports:
      - "9100:9100"
    networks:
      - monitoring
EOF

print_success "docker-compose.yml создан"

# Create VictoriaMetrics scrape configuration
print_info "Создание конфигурации VictoriaMetrics..."

cat > ${INSTALL_DIR}/victoriametrics/promscrape.yml << 'EOF'
global:
  scrape_interval: 15s
  external_labels:
    monitor: 'mysql-monitoring'

# Scrape configurations
scrape_configs:
  - job_name: 'victoriametrics'
    static_configs:
      - targets: ['localhost:8428']

  - job_name: 'mysql'
    static_configs:
      - targets: ['YOUR_MYSQL_SERVER_IP:9104']
        labels:
          instance: 'mysql-prod'
          env: 'production'

  - job_name: 'node'
    static_configs:
      - targets: ['YOUR_MYSQL_SERVER_IP:9100']
        labels:
          instance: 'mysql-server'
          env: 'production'

  - job_name: 'node_exporter'
    static_configs:
      - targets: ['node-exporter:9100']
        labels:
          instance: 'monitoring-server'
          env: 'monitoring'
EOF

print_success "promscrape.yml создан"

# Create MySQL alert rules
print_info "Создание правил алертов для MySQL..."

cat > ${INSTALL_DIR}/vmalert/rules/mysql_alerts.yml << 'EOF'
groups:
  - name: mysql_alerts
    interval: 30s
    rules:
      # MySQL Server Down
      - alert: MySQLDown
        expr: mysql_up == 0
        for: 1m
        labels:
          severity: critical
          component: mysql
        annotations:
          summary: "MySQL сервер недоступен (instance {{ $labels.instance }})"
          description: "MySQL сервер {{ $labels.instance }} не отвечает более 1 минуты.\nЗначение: {{ $value }}"

      # High number of connections
      - alert: MySQLTooManyConnections
        expr: (mysql_global_status_threads_connected / mysql_global_variables_max_connections) * 100 > 80
        for: 5m
        labels:
          severity: warning
          component: mysql
        annotations:
          summary: "Слишком много подключений к MySQL (instance {{ $labels.instance }})"
          description: "Использовано {{ $value | humanizePercentage }} от максимального количества подключений.\nТекущие: {{ $labels.threads_connected }}\nМаксимум: {{ $labels.max_connections }}"

      # High thread running
      - alert: MySQLHighThreadsRunning
        expr: mysql_global_status_threads_running > 10
        for: 5m
        labels:
          severity: warning
          component: mysql
        annotations:
          summary: "Много активных потоков MySQL (instance {{ $labels.instance }})"
          description: "Количество активных потоков: {{ $value }}\nВозможна проблема с производительностью запросов."

      # Slow queries
      - alert: MySQLSlowQueries
        expr: rate(mysql_global_status_slow_queries[5m]) > 3
        for: 5m
        labels:
          severity: warning
          component: mysql
        annotations:
          summary: "Обнаружены медленные запросы MySQL (instance {{ $labels.instance }})"
          description: "Скорость медленных запросов: {{ $value | humanize }}/сек\nПроверьте slow query log."

      # Replication lag
      - alert: MySQLReplicationLag
        expr: mysql_slave_status_seconds_behind_master > 30
        for: 5m
        labels:
          severity: warning
          component: mysql
        annotations:
          summary: "Задержка репликации MySQL (instance {{ $labels.instance }})"
          description: "Задержка репликации: {{ $value }} секунд"

      # Replication stopped
      - alert: MySQLReplicationStopped
        expr: mysql_slave_status_slave_sql_running == 0 or mysql_slave_status_slave_io_running == 0
        for: 1m
        labels:
          severity: critical
          component: mysql
        annotations:
          summary: "Репликация MySQL остановлена (instance {{ $labels.instance }})"
          description: "SQL Thread Running: {{ $labels.slave_sql_running }}\nIO Thread Running: {{ $labels.slave_io_running }}"

      # InnoDB buffer pool efficiency
      - alert: MySQLInnoDBBufferPoolEfficiency
        expr: (mysql_global_status_innodb_buffer_pool_read_requests / (mysql_global_status_innodb_buffer_pool_read_requests + mysql_global_status_innodb_buffer_pool_reads)) < 0.95
        for: 10m
        labels:
          severity: warning
          component: mysql
        annotations:
          summary: "Низкая эффективность InnoDB Buffer Pool (instance {{ $labels.instance }})"
          description: "Эффективность buffer pool: {{ $value | humanizePercentage }}\nРассмотрите увеличение innodb_buffer_pool_size"

      # High disk usage
      - alert: MySQLHighDiskUsage
        expr: (node_filesystem_avail_bytes{mountpoint="/",fstype!="tmpfs"} / node_filesystem_size_bytes{mountpoint="/",fstype!="tmpfs"}) * 100 < 15
        for: 5m
        labels:
          severity: warning
          component: system
        annotations:
          summary: "Мало свободного места на диске (instance {{ $labels.instance }})"
          description: "Свободно: {{ $value | humanize }}%\nПроверьте использование дискового пространства"

      # MySQL restarted
      - alert: MySQLRestarted
        expr: mysql_global_status_uptime < 300
        for: 1m
        labels:
          severity: info
          component: mysql
        annotations:
          summary: "MySQL сервер был перезапущен (instance {{ $labels.instance }})"
          description: "MySQL Uptime: {{ $value | humanizeDuration }}"

      # High CPU usage
      - alert: HighCPUUsage
        expr: 100 - (avg by(instance) (rate(node_cpu_seconds_total{mode="idle"}[5m])) * 100) > 80
        for: 5m
        labels:
          severity: warning
          component: system
        annotations:
          summary: "Высокая загрузка CPU (instance {{ $labels.instance }})"
          description: "Загрузка CPU: {{ $value | humanize }}%"

      # High memory usage
      - alert: HighMemoryUsage
        expr: (1 - (node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes)) * 100 > 90
        for: 5m
        labels:
          severity: warning
          component: system
        annotations:
          summary: "Высокое использование памяти (instance {{ $labels.instance }})"
          description: "Использование памяти: {{ $value | humanize }}%"
EOF

print_success "mysql_alerts.yml создан"

# Create Alertmanager configuration
print_info "Создание конфигурации Alertmanager..."

cat > ${INSTALL_DIR}/alertmanager/alertmanager.yml << 'EOF'
global:
  resolve_timeout: 5m

route:
  group_by: ['alertname', 'cluster', 'service']
  group_wait: 10s
  group_interval: 10s
  repeat_interval: 12h
  receiver: 'telegram'

  routes:
    - match:
        severity: critical
      receiver: telegram
      continue: true

    - match:
        severity: warning
      receiver: telegram
      continue: true

receivers:
  - name: 'telegram'
    telegram_configs:
      - bot_token: 'YOUR_BOT_TOKEN'
        chat_id: YOUR_CHAT_ID
        parse_mode: 'HTML'
        message: |
          {{ range .Alerts }}
          <b>{{ .Labels.severity | toUpper }}</b>
          {{ if eq .Labels.severity "critical" }}🔴{{ else if eq .Labels.severity "warning" }}⚠️{{ else }}ℹ️{{ end }} <b>{{ .Labels.alertname }}</b>
          
          <b>Instance:</b> {{ .Labels.instance }}
          <b>Status:</b> {{ .Status }}
          
          {{ .Annotations.summary }}
          
          <b>Details:</b>
          {{ .Annotations.description }}
          
          <b>Time:</b> {{ .StartsAt.Format "2006-01-02 15:04:05" }}
          {{ end }}

inhibit_rules:
  - source_match:
      severity: 'critical'
    target_match:
      severity: 'warning'
    equal: ['alertname', 'instance']
EOF

print_success "alertmanager.yml создан"

# Create Grafana datasource provisioning
print_info "Создание provisioning для Grafana..."

mkdir -p ${INSTALL_DIR}/grafana/provisioning/datasources
mkdir -p ${INSTALL_DIR}/grafana/provisioning/dashboards

cat > ${INSTALL_DIR}/grafana/provisioning/datasources/victoriametrics.yml << 'EOF'
apiVersion: 1

datasources:
  - name: VictoriaMetrics
    type: prometheus
    access: proxy
    url: http://victoriametrics:8428
    isDefault: true
    editable: true
    jsonData:
      timeInterval: "15s"
      httpMethod: POST
EOF

cat > ${INSTALL_DIR}/grafana/provisioning/dashboards/default.yml << 'EOF'
apiVersion: 1

providers:
  - name: 'Default'
    orgId: 1
    folder: ''
    type: file
    disableDeletion: false
    updateIntervalSeconds: 10
    allowUiUpdates: true
    options:
      path: /etc/grafana/provisioning/dashboards
EOF

print_success "Grafana provisioning создан"

# Set permissions
print_info "Установка прав доступа..."

chown -R nobody:nobody ${INSTALL_DIR}/victoriametrics
chown -R nobody:nobody ${INSTALL_DIR}/vmalert
chown -R 472:472 ${INSTALL_DIR}/grafana
chown -R nobody:nobody ${INSTALL_DIR}/alertmanager

chmod -R 755 ${INSTALL_DIR}

print_success "Права доступа установлены"

# Summary
echo ""
echo "╔══════════════════════════════════════════════════════════════╗"
echo "║                    УСТАНОВКА ЗАВЕРШЕНА                       ║"
echo "╚══════════════════════════════════════════════════════════════╝"
echo ""
print_success "Структура создана в: ${INSTALL_DIR}"
echo ""
echo "📝 СЛЕДУЮЩИЕ ШАГИ:"
echo ""
echo "1. Отредактируйте конфигурацию VictoriaMetrics:"
echo "   ${INSTALL_DIR}/victoriametrics/promscrape.yml"
echo "   Замените YOUR_MYSQL_SERVER_IP на IP вашего MySQL сервера"
echo ""
echo "2. Установите exporters на MySQL сервере:"
echo "   - mysqld_exporter (порт 9104)"
echo "   - node_exporter (порт 9100)"
echo ""
echo "3. Настройте firewall:"
echo "   sudo firewall-cmd --permanent --add-port=${VICTORIAMETRICS_PORT}/tcp"
echo "   sudo firewall-cmd --permanent --add-port=${VMALERT_PORT}/tcp"
echo "   sudo firewall-cmd --permanent --add-port=${GRAFANA_PORT}/tcp"
echo "   sudo firewall-cmd --permanent --add-port=${NODE_EXPORTER_PORT}/tcp"
echo "   sudo firewall-cmd --permanent --add-port=9093/tcp"
echo "   sudo firewall-cmd --reload"
echo ""
echo "4. Запустите контейнеры:"
echo "   cd ${INSTALL_DIR}"
echo "   docker compose up -d"
echo ""
echo "5. Проверьте статус:"
echo "   docker compose ps"
echo "   docker compose logs -f"
echo ""
echo "6. Откройте в браузере:"
echo "   VictoriaMetrics: http://your-server:${VICTORIAMETRICS_PORT}"
echo "   vmalert:         http://your-server:${VMALERT_PORT}"
echo "   Grafana:         http://your-server:${GRAFANA_PORT} (admin/admin)"
echo "   Alertmanager:    http://your-server:9093"
echo ""
echo "7. Настройте Telegram алерты (опционально):"
echo "   См. файл TELEGRAM_SETUP.txt"
echo ""
echo "💡 ПРЕИМУЩЕСТВА VictoriaMetrics:"
echo "   ✓ До 7x меньше потребление RAM"
echo "   ✓ До 7x меньше использование диска"
echo "   ✓ Полная совместимость с Prometheus API и PromQL"
echo "   ✓ Более быстрые запросы"
echo ""
print_success "Готово! 🎉"
