# MySQL Monitoring с Zabbix 6.0.25
# Альтернативный вариант

## Преимущества Zabbix для MySQL:
- Уже установлен (Zabbix 6.0.25)
- Готовые шаблоны для MySQL
- Встроенная система алертинга
- Централизованный мониторинг

## Шаги настройки:

### 1. Установка Zabbix Agent 2 на MySQL сервер

```bash
# Установка zabbix-agent2
sudo dnf install -y zabbix-agent2 zabbix-agent2-plugin-mysql

# Создание пользователя MySQL для Zabbix
mysql -u root -p <<EOF
CREATE USER IF NOT EXISTS 'zbx_monitor'@'localhost' 
  IDENTIFIED BY 'ZabbixMonitor2024!' 
  WITH MAX_USER_CONNECTIONS 5;
GRANT REPLICATION CLIENT, PROCESS, SHOW DATABASES, SHOW VIEW 
  ON *.* TO 'zbx_monitor'@'localhost';
GRANT SELECT ON performance_schema.* TO 'zbx_monitor'@'localhost';
FLUSH PRIVILEGES;
EOF

# Настройка плагина MySQL в Zabbix Agent
sudo tee /etc/zabbix/zabbix_agent2.d/mysql.conf > /dev/null <<'EOF'
Plugins.Mysql.Sessions.default.Uri=tcp://localhost:3306
Plugins.Mysql.Sessions.default.User=zbx_monitor
Plugins.Mysql.Sessions.default.Password=ZabbixMonitor2024!
EOF

sudo chmod 600 /etc/zabbix/zabbix_agent2.d/mysql.conf
sudo chown zabbix:zabbix /etc/zabbix/zabbix_agent2.d/mysql.conf

# Настройка основного конфига zabbix-agent2
sudo sed -i 's/Server=127.0.0.1/Server=YOUR_ZABBIX_SERVER_IP/' /etc/zabbix/zabbix_agent2.conf
sudo sed -i 's/ServerActive=127.0.0.1/ServerActive=YOUR_ZABBIX_SERVER_IP/' /etc/zabbix/zabbix_agent2.conf
sudo sed -i 's/Hostname=Zabbix server/Hostname=mysql-server/' /etc/zabbix/zabbix_agent2.conf

# Firewall
sudo firewall-cmd --permanent --add-port=10050/tcp
sudo firewall-cmd --reload

# Запуск агента
sudo systemctl enable zabbix-agent2
sudo systemctl start zabbix-agent2
sudo systemctl status zabbix-agent2
```

### 2. Настройка в Zabbix Server (Web UI)

1. **Добавить хост:**
   - Configuration → Hosts → Create host
   - Host name: mysql-server
   - Groups: Databases
   - Agent interfaces: IP-адрес MySQL сервера, порт 10050

2. **Добавить шаблон:**
   - Templates → Link new templates
   - Выбрать: "MySQL by Zabbix agent 2"
   - Add

3. **Проверить сбор данных:**
   - Monitoring → Latest data
   - Выбрать хост mysql-server
   - Проверить метрики MySQL

### 3. Основные метрики, которые будут собираться:

**Производительность:**
- Queries per second
- Connections (current, max, failed)
- Threads (running, connected, cached)
- Buffer pool utilization (InnoDB)

**Операции:**
- SELECT, INSERT, UPDATE, DELETE операций/сек
- Slow queries
- Table locks

**Репликация:**
- Slave status
- Replication lag

**Ресурсы:**
- Memory usage
- Disk I/O
- Cache hit ratio

### 4. Настройка триггеров (алертов)

Zabbix автоматически создаст триггеры:
- MySQL is down
- Too many connections
- High slow query rate
- Replication lag is too high
- InnoDB buffer pool efficiency is low

### 5. Создание дашборда

В Zabbix Web UI:
1. Monitoring → Dashboards → Create dashboard
2. Добавить виджеты:
   - Graph: MySQL queries per second
   - Graph: MySQL connections
   - Graph: InnoDB buffer pool usage
   - Plain text: MySQL uptime
   - Graph: Slow queries

### 6. Дополнительные User Parameters (опционально)

Для кастомных метрик создайте файл:

```bash
sudo tee /etc/zabbix/zabbix_agent2.d/mysql_custom.conf > /dev/null <<'EOF'
# Custom MySQL checks
UserParameter=mysql.custom.deadlocks,mysql -uzbx_monitor -pZabbixMonitor2024! -ANe "SHOW ENGINE INNODB STATUS\G" | grep -i "deadlocks" | awk '{print $2}'
UserParameter=mysql.custom.table_count,mysql -uzbx_monitor -pZabbixMonitor2024! -ANe "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema NOT IN ('information_schema','mysql','performance_schema','sys')"
EOF

sudo systemctl restart zabbix-agent2
```

### 7. Проверка работы

```bash
# Проверка подключения к MySQL
zabbix_agent2 -t mysql.ping

# Проверка получения метрик
zabbix_agent2 -t mysql.version
zabbix_agent2 -t mysql.status[Connections]
zabbix_agent2 -t mysql.status[Queries]
```

## Рекомендации:

1. **Настройте email notifications** в Zabbix для критичных алертов
2. **Создайте maintenance windows** для плановых работ
3. **Регулярно проверяйте** Dashboard для выявления трендов
4. **Настройте retention** для исторических данных
5. **Используйте maps** для визуализации зависимостей

## Troubleshooting:

```bash
# Логи агента
sudo tail -f /var/log/zabbix/zabbix_agent2.log

# Проверка конфигурации
sudo zabbix_agent2 -t mysql.ping

# Проверка соединения с сервером
sudo zabbix_agent2 -t agent.ping
```
