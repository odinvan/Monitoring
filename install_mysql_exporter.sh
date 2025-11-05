#!/bin/bash

# MySQL Exporter Installation Script
# For Oracle Linux 9.6 / RHEL-based systems
# Version: 0.15.1

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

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

# Variables
EXPORTER_VERSION="0.15.1"
EXPORTER_USER="mysqld_exporter"
INSTALL_DIR="/opt/mysqld_exporter"
CONFIG_FILE="/etc/mysqld_exporter.cnf"
SERVICE_FILE="/etc/systemd/system/mysqld_exporter.service"

echo "╔══════════════════════════════════════════════════════════════╗"
echo "║           MySQL Exporter Installation Script                ║"
echo "║                    Version: ${EXPORTER_VERSION}                      ║"
echo "╚══════════════════════════════════════════════════════════════╝"
echo ""

# Create user
print_info "Создание пользователя ${EXPORTER_USER}..."
if id "${EXPORTER_USER}" &>/dev/null; then
    print_info "Пользователь ${EXPORTER_USER} уже существует"
else
    useradd --system --no-create-home --shell /bin/false ${EXPORTER_USER}
    print_success "Пользователь ${EXPORTER_USER} создан"
fi

# Download and extract
print_info "Скачивание mysqld_exporter v${EXPORTER_VERSION}..."
cd /tmp
wget https://github.com/prometheus/mysqld_exporter/releases/download/v${EXPORTER_VERSION}/mysqld_exporter-${EXPORTER_VERSION}.linux-amd64.tar.gz

print_info "Распаковка..."
tar xzf mysqld_exporter-${EXPORTER_VERSION}.linux-amd64.tar.gz

# Install binary
print_info "Установка бинарного файла..."
mkdir -p ${INSTALL_DIR}
cp mysqld_exporter-${EXPORTER_VERSION}.linux-amd64/mysqld_exporter ${INSTALL_DIR}/
chown ${EXPORTER_USER}:${EXPORTER_USER} ${INSTALL_DIR}/mysqld_exporter
chmod +x ${INSTALL_DIR}/mysqld_exporter

print_success "Бинарный файл установлен в ${INSTALL_DIR}"

# Clean up
rm -rf mysqld_exporter-${EXPORTER_VERSION}.linux-amd64*

# Create config file
print_info "Создание конфигурационного файла..."
cat > ${CONFIG_FILE} << 'EOF'
[client]
user=exporter
password=CHANGE_THIS_PASSWORD
host=localhost
port=3306
EOF

chown ${EXPORTER_USER}:${EXPORTER_USER} ${CONFIG_FILE}
chmod 600 ${CONFIG_FILE}

print_success "Конфигурационный файл создан: ${CONFIG_FILE}"
print_error "ВАЖНО! Отредактируйте ${CONFIG_FILE} и укажите правильный пароль!"

# Create systemd service
print_info "Создание systemd service..."
cat > ${SERVICE_FILE} << EOF
[Unit]
Description=MySQL Exporter
After=network.target mysql.service
Wants=mysql.service

[Service]
Type=simple
User=${EXPORTER_USER}
Group=${EXPORTER_USER}
ExecStart=${INSTALL_DIR}/mysqld_exporter \\
  --config.my-cnf=${CONFIG_FILE} \\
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
  --web.listen-address=0.0.0.0:9104

Restart=always
RestartSec=10s

[Install]
WantedBy=multi-user.target
EOF

print_success "Systemd service создан"

# Enable and start service
print_info "Включение и запуск сервиса..."
systemctl daemon-reload
systemctl enable mysqld_exporter
print_success "Сервис включен для автозапуска"

# Summary
echo ""
echo "╔══════════════════════════════════════════════════════════════╗"
echo "║              УСТАНОВКА MYSQLD_EXPORTER ЗАВЕРШЕНА             ║"
echo "╚══════════════════════════════════════════════════════════════╝"
echo ""
print_success "mysqld_exporter установлен"
echo ""
echo "📝 СЛЕДУЮЩИЕ ШАГИ:"
echo ""
echo "1. Создайте пользователя в MySQL:"
echo "   mysql -u root -p"
echo "   CREATE USER 'exporter'@'localhost' IDENTIFIED BY 'StrongPassword123!' WITH MAX_USER_CONNECTIONS 3;"
echo "   GRANT PROCESS, REPLICATION CLIENT, SELECT ON *.* TO 'exporter'@'localhost';"
echo "   FLUSH PRIVILEGES;"
echo ""
echo "2. Отредактируйте конфигурационный файл:"
echo "   ${CONFIG_FILE}"
echo ""
echo "3. Запустите сервис:"
echo "   systemctl start mysqld_exporter"
echo ""
echo "4. Проверьте статус:"
echo "   systemctl status mysqld_exporter"
echo ""
echo "5. Проверьте метрики:"
echo "   curl http://localhost:9104/metrics"
echo ""
echo "6. Настройте firewall (если нужен удаленный доступ):"
echo "   firewall-cmd --permanent --add-port=9104/tcp"
echo "   firewall-cmd --reload"
echo ""
print_info "Exporter будет доступен на порту 9104"
