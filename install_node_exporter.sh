#!/bin/bash

# Node Exporter Installation Script
# For Oracle Linux 9.6 / RHEL-based systems
# Version: 1.7.0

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
EXPORTER_VERSION="1.7.0"
EXPORTER_USER="node_exporter"
INSTALL_DIR="/opt/node_exporter"
SERVICE_FILE="/etc/systemd/system/node_exporter.service"

echo "╔══════════════════════════════════════════════════════════════╗"
echo "║           Node Exporter Installation Script                 ║"
echo "║                    Version: ${EXPORTER_VERSION}                       ║"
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
print_info "Скачивание node_exporter v${EXPORTER_VERSION}..."
cd /tmp
wget https://github.com/prometheus/node_exporter/releases/download/v${EXPORTER_VERSION}/node_exporter-${EXPORTER_VERSION}.linux-amd64.tar.gz

print_info "Распаковка..."
tar xzf node_exporter-${EXPORTER_VERSION}.linux-amd64.tar.gz

# Install binary
print_info "Установка бинарного файла..."
mkdir -p ${INSTALL_DIR}
cp node_exporter-${EXPORTER_VERSION}.linux-amd64/node_exporter ${INSTALL_DIR}/
chown ${EXPORTER_USER}:${EXPORTER_USER} ${INSTALL_DIR}/node_exporter
chmod +x ${INSTALL_DIR}/node_exporter

print_success "Бинарный файл установлен в ${INSTALL_DIR}"

# Clean up
rm -rf node_exporter-${EXPORTER_VERSION}.linux-amd64*

# Create systemd service
print_info "Создание systemd service..."
cat > ${SERVICE_FILE} << EOF
[Unit]
Description=Node Exporter
Documentation=https://github.com/prometheus/node_exporter
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=${EXPORTER_USER}
Group=${EXPORTER_USER}
ExecStart=${INSTALL_DIR}/node_exporter \\
  --collector.filesystem.mount-points-exclude='^/(dev|proc|sys|var/lib/docker/.+|var/lib/kubelet/.+)($|/)' \\
  --collector.filesystem.fs-types-exclude='^(autofs|binfmt_misc|bpf|cgroup2?|configfs|debugfs|devpts|devtmpfs|fusectl|hugetlbfs|iso9660|mqueue|nsfs|overlay|proc|procfs|pstore|rpc_pipefs|securityfs|selinuxfs|squashfs|sysfs|tracefs)$' \\
  --collector.netclass.ignored-devices='^(veth.*|docker.*|br-.*|lo)$' \\
  --collector.netdev.device-exclude='^(veth.*|docker.*|br-.*)$' \\
  --web.listen-address=0.0.0.0:9100

Restart=always
RestartSec=10s

[Install]
WantedBy=multi-user.target
EOF

print_success "Systemd service создан"

# Enable and start service
print_info "Включение и запуск сервиса..."
systemctl daemon-reload
systemctl enable node_exporter
systemctl start node_exporter

# Wait a bit and check status
sleep 2

if systemctl is-active --quiet node_exporter; then
    print_success "Сервис node_exporter запущен"
else
    print_error "Не удалось запустить сервис"
    systemctl status node_exporter
    exit 1
fi

# Summary
echo ""
echo "╔══════════════════════════════════════════════════════════════╗"
echo "║              УСТАНОВКА NODE_EXPORTER ЗАВЕРШЕНА               ║"
echo "╚══════════════════════════════════════════════════════════════╝"
echo ""
print_success "node_exporter установлен и запущен"
echo ""
echo "📝 ПРОВЕРКА:"
echo ""
echo "1. Статус сервиса:"
echo "   systemctl status node_exporter"
echo ""
echo "2. Проверка метрик:"
echo "   curl http://localhost:9100/metrics | head -20"
echo ""
echo "3. Настройка firewall (если нужен удаленный доступ):"
echo "   firewall-cmd --permanent --add-port=9100/tcp"
echo "   firewall-cmd --reload"
echo ""
echo "📊 ДОСТУПНЫЕ МЕТРИКИ:"
echo "   • CPU (загрузка, температура, частота)"
echo "   • Memory (использование, swap, buffers/cache)"
echo "   • Disk (использование, I/O операции)"
echo "   • Network (трафик, ошибки, пакеты)"
echo "   • Filesystem (свободное место, inodes)"
echo "   • System Load (1, 5, 15 минут)"
echo ""
print_info "Exporter доступен на порту 9100"
