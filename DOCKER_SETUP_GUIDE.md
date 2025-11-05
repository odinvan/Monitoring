╔══════════════════════════════════════════════════════════════════════════════╗
║                  ПОЛНОЕ РУКОВОДСТВО ПО МОНИТОРИНГУ MySQL                    ║
║                      Docker Compose Implementation                           ║
║              Oracle Linux 9.6 + MySQL 8.0.41 + VictoriaMetrics               ║
╚══════════════════════════════════════════════════════════════════════════════╝

═══════════════════════════════════════════════════════════════════════════════
СОДЕРЖАНИЕ
═══════════════════════════════════════════════════════════════════════════════

1. ОБЗОР РЕШЕНИЯ
2. АРХИТЕКТУРА
3. ПРЕДВАРИТЕЛЬНЫЕ ТРЕБОВАНИЯ
4. УСТАНОВКА СЕРВЕРА МОНИТОРИНГА
5. УСТАНОВКА MYSQL EXPORTER
6. УСТАНОВКА NODE EXPORTER
7. КОНФИГУРАЦИЯ PROMETHEUS
8. КОНФИГУРАЦИЯ GRAFANA
9. КОНФИГУРАЦИЯ ALERTMANAGER
10. ПРАВИЛА АЛЕРТОВ
11. ДАШБОРДЫ
12. TROUBLESHOOTING
13. ОБСЛУЖИВАНИЕ
14. BEST PRACTICES

═══════════════════════════════════════════════════════════════════════════════
1. ОБЗОР РЕШЕНИЯ
═══════════════════════════════════════════════════════════════════════════════

ЦЕЛЬ:
Полный мониторинг производительности MySQL сервера с визуализацией метрик
и оповещениями о проблемах в Telegram.

КОМПОНЕНТЫ:

┌──────────────────────────────────────────────────────────────────────────┐
│                         МОНИТОРИНГ СЕРВЕР                                │
│  ┌────────────────┐  ┌──────────┐  ┌──────────────┐                    │
│  │ VictoriaMetrics│  │ vmalert  │  │   Grafana    │                    │
│  │     :8428      │  │  :8880   │  │    :3000     │                    │
│  └────────────────┘  └──────────┘  └──────────────┘                    │
│         ▲                │                  │                            │
│         │                │                  │                            │
│         │                ▼                  ▼                            │
│         │         Alertmanager      Data Visualization                  │
│         │            :9093                                               │
│         │                │                                               │
│         │                ▼                                               │
│         │          Telegram Bot                                         │
│         │                                                                │
└─────────┼────────────────────────────────────────────────────────────────┘
          │
          │ Scrapes metrics every 15s
          │
┌─────────▼────────────────────────────────────────────────────────────────┐
│                            MySQL СЕРВЕР                                  │
│  ┌──────────────────┐         ┌──────────────────┐                      │
│  │ mysqld_exporter  │         │  node_exporter   │                      │
│  │      :9104       │         │      :9100       │                      │
│  │                  │         │                  │                      │
│  │  MySQL метрики   │         │ Системные метрики│                      │
│  └──────────────────┘         └──────────────────┘                      │
│          ▲                             ▲                                 │
│          │                             │                                 │
│   ┌──────┴──────┐                     │                                 │
│   │    MySQL    │                     │                                 │
│   │   Server    │              System (CPU, RAM, Disk)                  │
│   └─────────────┘                                                        │
└──────────────────────────────────────────────────────────────────────────┘

ПРЕИМУЩЕСТВА DOCKER РЕШЕНИЯ:

✓ Быстрое развертывание (10 минут)
✓ Изолированная среда
✓ Простое обновление компонентов
✓ Портативность и масштабируемость
✓ Простое управление (docker compose up/down)
✓ Persistent storage для данных
✓ Автоматический рестарт контейнеров

═══════════════════════════════════════════════════════════════════════════════
2. АРХИТЕКТУРА
═══════════════════════════════════════════════════════════════════════════════

ПОТОК ДАННЫХ:

1. mysqld_exporter собирает метрики из MySQL каждые 15 секунд
2. node_exporter собирает системные метрики
3. VictoriaMetrics забирает (scrapes) метрики с обоих exporters
4. VictoriaMetrics хранит метрики локально (retention: 15 дней)
5. vmalert оценивает правила алертов каждые 15 секунд
6. При срабатывании алертов → Alertmanager → Telegram
7. Grafana запрашивает данные из VictoriaMetrics для визуализации

СЕТЕВАЯ АРХИТЕКТУРА:

Monitoring Server:
• Порт 8428 - VictoriaMetrics HTTP API
• Порт 8880 - vmalert Web UI
• Порт 3000 - Grafana Web UI
• Порт 9093 - Alertmanager Web UI
• Порт 9100 - Node Exporter (мониторинг самого сервера)

MySQL Server:
• Порт 9104 - mysqld_exporter metrics
• Порт 9100 - node_exporter metrics
• Порт 3306 - MySQL (не нужен для exporters)

ХРАНЕНИЕ ДАННЫХ:

Docker volumes (persistent):
• victoriametrics_data - метрики VictoriaMetrics
• grafana_data - дашборды и настройки Grafana
• alertmanager_data - состояние алертов

Конфигурационные файлы (bind mounts):
• ./victoriametrics/promscrape.yml
• ./vmalert/rules/*.yml
• ./grafana/provisioning/
• ./alertmanager/alertmanager.yml

═══════════════════════════════════════════════════════════════════════════════
3. ПРЕДВАРИТЕЛЬНЫЕ ТРЕБОВАНИЯ
═══════════════════════════════════════════════════════════════════════════════

МОНИТОРИНГ СЕРВЕР:

Операционная система:
• Oracle Linux 9.6 / RHEL 9 / CentOS Stream 9 / Rocky Linux 9

Минимальные ресурсы:
• CPU: 2 cores
• RAM: 4 GB
• Disk: 50 GB (для хранения метрик)

Сеть:
• Доступ к интернету (для скачивания Docker images)
• Доступ к MySQL серверу по портам 9104 и 9100

Программное обеспечение:
• Docker Engine 24.0+
• Docker Compose V2 (docker compose)

MySQL СЕРВЕР:

Операционная система:
• Oracle Linux 9.6 (или совместимая)

MySQL:
• MySQL 8.0.41 (или 8.0.x, 5.7.x)
• InnoDB engine (по умолчанию в MySQL 8.0)

Права:
• root доступ для установки exporters
• MySQL пользователь с правами на чтение метрик

═══════════════════════════════════════════════════════════════════════════════
4. УСТАНОВКА СЕРВЕРА МОНИТОРИНГА
═══════════════════════════════════════════════════════════════════════════════

ШАГ 4.1: УСТАНОВКА DOCKER

# Установка репозитория Docker
sudo dnf install -y dnf-utils
sudo dnf config-manager --add-repo https://download.docker.com/linux/centos/docker-ce.repo

# Установка Docker Engine
sudo dnf install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin

# Запуск и автозапуск Docker
sudo systemctl enable --now docker

# Проверка установки
docker --version
# Ожидаемый вывод: Docker version 24.x.x

docker compose version
# Ожидаемый вывод: Docker Compose version v2.x.x

# Добавление текущего пользователя в группу docker (опционально)
sudo usermod -aG docker $USER
# После этой команды нужно перелогиниться

# Тест Docker
sudo docker run hello-world

═══════════════════════════════════════════════════════════════════════════════

ШАГ 4.2: СОЗДАНИЕ СТРУКТУРЫ ПРОЕКТА

# Скачайте и запустите скрипт установки
chmod +x setup_docker_monitoring.sh
sudo ./setup_docker_monitoring.sh

Скрипт создаст следующую структуру:

/opt/monitoring/docker/
├── docker-compose.yml
├── victoriametrics/
│   ├── promscrape.yml
│   └── data/                    # Создается автоматически
├── vmalert/
│   ├── rules/
│   │   └── mysql_alerts.yml
│   └── templates/
├── grafana/
│   ├── provisioning/
│   │   ├── datasources/
│   │   │   └── victoriametrics.yml
│   │   └── dashboards/
│   │       └── default.yml
│   └── data/                    # Создается автоматически
└── alertmanager/
    ├── alertmanager.yml
    ├── templates/
    └── data/                    # Создается автоматически

═══════════════════════════════════════════════════════════════════════════════

ШАГ 4.3: НАСТРОЙКА FIREWALL

# Открытие портов
sudo firewall-cmd --permanent --add-port=8428/tcp  # VictoriaMetrics
sudo firewall-cmd --permanent --add-port=8880/tcp  # vmalert
sudo firewall-cmd --permanent --add-port=3000/tcp  # Grafana
sudo firewall-cmd --permanent --add-port=9093/tcp  # Alertmanager
sudo firewall-cmd --permanent --add-port=9100/tcp  # Node Exporter

# Применение изменений
sudo firewall-cmd --reload

# Проверка открытых портов
sudo firewall-cmd --list-ports

═══════════════════════════════════════════════════════════════════════════════

ШАГ 4.4: КОНФИГУРАЦИЯ VICTORIAMETRICS

Отредактируйте файл victoriametrics/promscrape.yml:

sudo nano /opt/monitoring/docker/victoriametrics/promscrape.yml

Найдите и замените YOUR_MYSQL_SERVER_IP на реальный IP адрес вашего MySQL сервера:

scrape_configs:
  - job_name: 'mysql'
    static_configs:
      - targets: ['192.168.1.50:9104']  # ← Замените на ваш IP
        labels:
          instance: 'mysql-prod'
          env: 'production'

  - job_name: 'node'
    static_configs:
      - targets: ['192.168.1.50:9100']  # ← Замените на ваш IP
        labels:
          instance: 'mysql-server'
          env: 'production'

Сохраните: Ctrl+O, Enter, Ctrl+X

═══════════════════════════════════════════════════════════════════════════════

ШАГ 4.5: ЗАПУСК КОНТЕЙНЕРОВ

cd /opt/monitoring/docker

# Запуск всех сервисов
sudo docker compose up -d

# Проверка статуса
sudo docker compose ps

Ожидаемый вывод:
NAME              COMMAND                  SERVICE         STATUS         PORTS
alertmanager      "/bin/alertmanager..."   alertmanager    Up 10 seconds  0.0.0.0:9093->9093/tcp
grafana           "/run.sh"                grafana         Up 10 seconds  0.0.0.0:3000->3000/tcp
node-exporter     "/bin/node_exporter..."  node-exporter   Up 10 seconds  0.0.0.0:9100->9100/tcp
prometheus        "/bin/prometheus..."     prometheus      Up 10 seconds  0.0.0.0:9090->9090/tcp

# Просмотр логов
sudo docker compose logs -f

# Остановка (Ctrl+C)

═══════════════════════════════════════════════════════════════════════════════

ШАГ 4.6: ПРОВЕРКА ДОСТУПНОСТИ

Откройте в браузере:

• VictoriaMetrics: http://your-monitoring-server:8428
• vmalert:         http://your-monitoring-server:8880
• Grafana:         http://your-monitoring-server:3000
• Alertmanager:    http://your-monitoring-server:9093

Если не открывается - проверьте:
1. Статус контейнеров: docker compose ps
2. Логи: docker compose logs <service_name>
3. Firewall: sudo firewall-cmd --list-ports
4. Занятые порты: sudo netstat -tulpn | grep -E ':(8428|8880|3000|9093)'

═══════════════════════════════════════════════════════════════════════════════
5. УСТАНОВКА MYSQL EXPORTER
═══════════════════════════════════════════════════════════════════════════════

Выполняется на MySQL СЕРВЕРЕ.

ШАГ 5.1: СОЗДАНИЕ ПОЛЬЗОВАТЕЛЯ MYSQL

mysql -u root -p

CREATE USER 'exporter'@'localhost' 
IDENTIFIED BY 'StrongPassword123!' 
WITH MAX_USER_CONNECTIONS 3;

GRANT PROCESS, REPLICATION CLIENT, SELECT 
ON *.* 
TO 'exporter'@'localhost';

FLUSH PRIVILEGES;

-- Проверка
SHOW GRANTS FOR 'exporter'@'localhost';

EXIT;

ПРИМЕЧАНИЕ: Если Prometheus сервер находится на другом хосте и вам нужно
разрешить подключение с него, создайте дополнительного пользователя:

CREATE USER 'exporter'@'%' 
IDENTIFIED BY 'StrongPassword123!' 
WITH MAX_USER_CONNECTIONS 3;

GRANT PROCESS, REPLICATION CLIENT, SELECT 
ON *.* 
TO 'exporter'@'%';

FLUSH PRIVILEGES;

═══════════════════════════════════════════════════════════════════════════════

ШАГ 5.2: УСТАНОВКА MYSQLD_EXPORTER

# Скачайте и запустите скрипт установки
chmod +x install_mysql_exporter.sh
sudo ./install_mysql_exporter.sh

Скрипт автоматически:
• Создаст пользователя mysqld_exporter
• Скачает и установит mysqld_exporter v0.15.1
• Создаст конфигурационный файл /etc/mysqld_exporter.cnf
• Создаст systemd service
• Включит автозапуск

═══════════════════════════════════════════════════════════════════════════════

ШАГ 5.3: НАСТРОЙКА КОНФИГУРАЦИИ

Отредактируйте конфигурационный файл:

sudo nano /etc/mysqld_exporter.cnf

[client]
user=exporter
password=StrongPassword123!  # ← Укажите ваш пароль
host=localhost
port=3306

Сохраните: Ctrl+O, Enter, Ctrl+X

Важно! Файл должен быть доступен только для чтения пользователем mysqld_exporter:
sudo chmod 600 /etc/mysqld_exporter.cnf
sudo chown mysqld_exporter:mysqld_exporter /etc/mysqld_exporter.cnf

═══════════════════════════════════════════════════════════════════════════════

ШАГ 5.4: ЗАПУСК СЕРВИСА

# Запуск
sudo systemctl start mysqld_exporter

# Проверка статуса
sudo systemctl status mysqld_exporter

Ожидаемый вывод:
● mysqld_exporter.service - MySQL Exporter
     Loaded: loaded (/etc/systemd/system/mysqld_exporter.service; enabled)
     Active: active (running) since ...
   Main PID: ...
      Tasks: 5
     Memory: ...
        CPU: ...
     CGroup: /system.slice/mysqld_exporter.service
             └─.../mysqld_exporter --config.my-cnf=/etc/mysqld_exporter.cnf ...

# Включение автозапуска (если еще не включен)
sudo systemctl enable mysqld_exporter

═══════════════════════════════════════════════════════════════════════════════

ШАГ 5.5: ПРОВЕРКА МЕТРИК

# Проверка доступности метрик
curl http://localhost:9104/metrics | head -20

Ожидаемый вывод (первые строки):
# HELP mysql_up Whether the MySQL server is up.
# TYPE mysql_up gauge
mysql_up 1
# HELP mysql_global_status_threads_connected
# TYPE mysql_global_status_threads_connected gauge
mysql_global_status_threads_connected 5
...

Если видите "mysql_up 1" - отлично, exporter работает!

═══════════════════════════════════════════════════════════════════════════════

ШАГ 5.6: НАСТРОЙКА FIREWALL

Если Prometheus находится на другом сервере, откройте порт:

sudo firewall-cmd --permanent --add-port=9104/tcp
sudo firewall-cmd --reload

# Проверка с удаленного сервера
curl http://mysql-server-ip:9104/metrics

═══════════════════════════════════════════════════════════════════════════════
6. УСТАНОВКА NODE EXPORTER
═══════════════════════════════════════════════════════════════════════════════

Выполняется на MySQL СЕРВЕРЕ (для мониторинга системных метрик).

ШАГ 6.1: УСТАНОВКА

# Скачайте и запустите скрипт установки
chmod +x install_node_exporter.sh
sudo ./install_node_exporter.sh

Скрипт автоматически:
• Создаст пользователя node_exporter
• Скачает и установит node_exporter v1.7.0
• Создаст systemd service
• Запустит и включит автозапуск

═══════════════════════════════════════════════════════════════════════════════

ШАГ 6.2: ПРОВЕРКА РАБОТЫ

# Статус сервиса
sudo systemctl status node_exporter

# Проверка метрик
curl http://localhost:9100/metrics | head -20

Ожидаемый вывод:
# HELP node_cpu_seconds_total
# TYPE node_cpu_seconds_total counter
node_cpu_seconds_total{cpu="0",mode="idle"} 12345.67
node_cpu_seconds_total{cpu="0",mode="system"} 123.45
...

═══════════════════════════════════════════════════════════════════════════════

ШАГ 6.3: НАСТРОЙКА FIREWALL

sudo firewall-cmd --permanent --add-port=9100/tcp
sudo firewall-cmd --reload

═══════════════════════════════════════════════════════════════════════════════
7. КОНФИГУРАЦИЯ VICTORIAMETRICS
═══════════════════════════════════════════════════════════════════════════════

ОСНОВНЫЕ ПАРАМЕТРЫ:

global:
  scrape_interval: 15s        # Частота сбора метрик

scrape_configs:
  - job_name: 'mysql'
    scrape_interval: 15s      # Можно переопределить для конкретного job
    static_configs:
      - targets: ['mysql-server:9104']

ПРОВЕРКА КОНФИГУРАЦИИ:

# Проверка синтаксиса (используя promtool)
sudo docker run --rm -v /opt/monitoring/docker/victoriametrics:/config \
  prom/prometheus:latest promtool check config /config/promscrape.yml

# Перезагрузка конфигурации
sudo docker compose restart victoriametrics

# Проверка логов
sudo docker compose logs victoriametrics

ПРОВЕРКА TARGETS:

Откройте: http://your-monitoring-server:8428/targets

Все targets должны быть в состоянии "UP":
✓ victoriametrics (localhost:8428)
✓ mysql (mysql-server-ip:9104)
✓ node (mysql-server-ip:9100)
✓ node_exporter (node-exporter:9100)

Если target в состоянии "DOWN":
1. Проверьте доступность: curl http://target-ip:port/metrics
2. Проверьте firewall
3. Проверьте, что exporter запущен: systemctl status <exporter>
4. Проверьте логи VictoriaMetrics: docker compose logs victoriametrics

═══════════════════════════════════════════════════════════════════════════════
8. КОНФИГУРАЦИЯ GRAFANA
═══════════════════════════════════════════════════════════════════════════════

ШАГ 8.1: ПЕРВЫЙ ВХОД

URL: http://your-monitoring-server:3000

Логин: admin
Пароль: admin

При первом входе Grafana попросит сменить пароль.

═══════════════════════════════════════════════════════════════════════════════

ШАГ 8.2: ДОБАВЛЕНИЕ DATA SOURCE

1. Нажмите на ⚙️ (Configuration) в левом меню
2. Выберите "Data Sources"
3. Нажмите "Add data source"
4. Выберите "Prometheus"

Настройки:
• Name: VictoriaMetrics (или оставьте по умолчанию)
• Type: Prometheus
• URL: http://victoriametrics:8428
• Access: Server (default)
• Scrape interval: 15s

Нажмите "Save & Test"

Должно появиться зеленое сообщение: "Data source is working"

ПРИМЕЧАНИЕ: Благодаря provisioning (grafana/provisioning/datasources/victoriametrics.yml),
data source должен быть добавлен автоматически при первом запуске.

VictoriaMetrics полностью совместим с Prometheus API, поэтому используйте тип "Prometheus".

═══════════════════════════════════════════════════════════════════════════════

ШАГ 8.3: ИМПОРТ ДАШБОРДОВ

Grafana позволяет импортировать готовые дашборды по ID.

1. Нажмите на + (Create) → Import
2. Введите ID дашборда
3. Нажмите "Load"
4. Выберите Prometheus data source
5. Нажмите "Import"

РЕКОМЕНДУЕМЫЕ ДАШБОРДЫ ДЛЯ MySQL:

┌──────────┬─────────────────────────────────┬──────────────────────────┐
│ ID       │ Название                        │ Описание                 │
├──────────┼─────────────────────────────────┼──────────────────────────┤
│ 7362     │ MySQL Overview                  │ Главный дашборд MySQL    │
│ 14057    │ MySQL InnoDB Metrics            │ Детальные InnoDB метрики │
│ 6239     │ MySQL Exporter Quickstart       │ Быстрый старт            │
└──────────┴─────────────────────────────────┴──────────────────────────┘

РЕКОМЕНДУЕМЫЕ ДАШБОРДЫ ДЛЯ СИСТЕМЫ:

┌──────────┬─────────────────────────────────┬──────────────────────────┐
│ ID       │ Название                        │ Описание                 │
├──────────┼─────────────────────────────────┼──────────────────────────┤
│ 1860     │ Node Exporter Full              │ Полные системные метрики │
│ 11074    │ Node Exporter for Prometheus    │ Альтернативный дашборд   │
└──────────┴─────────────────────────────────┴──────────────────────────┘

ИМПОРТ ЧЕРЕЗ ФАЙЛ:

Если у вас есть JSON файл дашборда:
1. Create → Import
2. Upload JSON file
3. Выберите data source
4. Import

═══════════════════════════════════════════════════════════════════════════════

ШАГ 8.4: НАСТРОЙКА REFRESH ИНТЕРВАЛА

В правом верхнем углу дашборда:
• Выберите временной диапазон (например, "Last 6 hours")
• Установите auto-refresh (например, "30s")

═══════════════════════════════════════════════════════════════════════════════

ШАГ 8.5: СОЗДАНИЕ ПОЛЬЗОВАТЕЛЕЙ (ОПЦИОНАЛЬНО)

⚙️ Configuration → Users → Invite

Роли:
• Admin - полный доступ
• Editor - создание/редактирование дашбордов
• Viewer - только просмотр

═══════════════════════════════════════════════════════════════════════════════
9. КОНФИГУРАЦИЯ ALERTMANAGER
═══════════════════════════════════════════════════════════════════════════════

См. подробное руководство в файле: TELEGRAM_SETUP.txt

ОСНОВНЫЕ ПАРАМЕТРЫ:

route:
  group_by: ['alertname', 'cluster', 'service']
  group_wait: 10s         # Ожидание перед отправкой первого алерта в группе
  group_interval: 10s     # Интервал между отправками групп алертов
  repeat_interval: 12h    # Повтор алерта, если проблема не решена

receivers:
  - name: 'telegram'
    telegram_configs:
      - bot_token: 'YOUR_BOT_TOKEN'
        chat_id: YOUR_CHAT_ID

ПРОВЕРКА КОНФИГУРАЦИИ:

# Проверка синтаксиса
sudo docker compose exec alertmanager amtool check-config /etc/alertmanager/alertmanager.yml

# Перезапуск после изменений
sudo docker compose restart alertmanager

# Просмотр логов
sudo docker compose logs -f alertmanager

WEB UI:

http://your-monitoring-server:9093

Здесь можно увидеть:
• Активные алерты
• Молчащие (silenced) алерты
• Статус receivers

═══════════════════════════════════════════════════════════════════════════════
10. ПРАВИЛА АЛЕРТОВ
═══════════════════════════════════════════════════════════════════════════════

Правила находятся в: prometheus/rules/mysql_alerts.yml

СТРУКТУРА ПРАВИЛА:

- alert: AlertName
  expr: PromQL_expression
  for: 5m
  labels:
    severity: warning|critical|info
    component: mysql|system
  annotations:
    summary: "Краткое описание"
    description: "Детальное описание с переменными {{ $value }}"

ОСНОВНЫЕ АЛЕРТЫ:

🔴 CRITICAL:
• MySQLDown - MySQL сервер недоступен
• MySQLReplicationStopped - репликация остановлена

⚠️ WARNING:
• MySQLTooManyConnections - много подключений (>80%)
• MySQLHighThreadsRunning - много активных потоков (>10)
• MySQLSlowQueries - обнаружены медленные запросы
• MySQLReplicationLag - задержка репликации (>30 сек)
• MySQLInnoDBBufferPoolEfficiency - низкая эффективность buffer pool (<95%)
• MySQLHighDiskUsage - мало места на диске (<15%)
• HighCPUUsage - высокая загрузка CPU (>80%)
• HighMemoryUsage - высокое использование памяти (>90%)

ℹ️ INFO:
• MySQLRestarted - MySQL был перезапущен (uptime <5 мин)

СОЗДАНИЕ НОВОГО АЛЕРТА:

1. Отредактируйте prometheus/rules/mysql_alerts.yml:

   - alert: MyCustomAlert
     expr: mysql_global_status_threads_connected > 100
     for: 2m
     labels:
       severity: warning
       component: mysql
     annotations:
       summary: "Слишком много подключений"
       description: "Подключений: {{ $value }}"

2. Проверьте синтаксис:
   docker compose exec prometheus promtool check rules /etc/prometheus/rules/mysql_alerts.yml

3. Перезагрузите Prometheus:
   curl -X POST http://localhost:9090/-/reload
   # или
   docker compose restart prometheus

4. Проверьте в Prometheus UI:
   http://your-monitoring-server:9090/alerts

ТЕСТИРОВАНИЕ АЛЕРТОВ:

# Способ 1: Остановка mysqld_exporter (вызовет MySQLDown)
sudo systemctl stop mysqld_exporter
# Подождите 1-2 минуты, затем запустите обратно
sudo systemctl start mysqld_exporter

# Способ 2: Отправка тестового алерта через API
curl -H "Content-Type: application/json" -d '[{
  "labels": {"alertname":"TestAlert","severity":"warning"},
  "annotations": {"summary":"Test"}
}]' http://localhost:9093/api/v1/alerts

═══════════════════════════════════════════════════════════════════════════════
11. ДАШБОРДЫ
═══════════════════════════════════════════════════════════════════════════════

MYSQL OVERVIEW (ID: 7362)

Основные панели:
• MySQL Uptime - время работы без перезапуска
• Questions/sec - количество запросов в секунду
• Connections - текущие и максимальные подключения
• Threads - активные потоки и их состояния
• Slow Queries - медленные запросы
• Table Locks - блокировки таблиц
• InnoDB Buffer Pool - использование и эффективность
• InnoDB Rows - операции чтения/записи
• InnoDB Data - размер данных и индексов

MYSQL INNODB METRICS (ID: 14057)

Детальные метрики InnoDB:
• Buffer Pool Size и использование
• Read/Write requests
• Disk reads и buffer pool efficiency
• Row operations (insert, update, delete)
• Transaction statistics
• Deadlocks
• Log file usage

NODE EXPORTER FULL (ID: 1860)

Системные метрики:
• CPU Usage (по ядрам и общая)
• Memory Usage (RAM, Swap, Buffers/Cache)
• Disk Usage (свободное место, I/O операции)
• Network Traffic (in/out по интерфейсам)
• System Load (1, 5, 15 минут)
• Disk I/O (read/write throughput)
• Network Errors и Drops

СОЗДАНИЕ СОБСТВЕННОГО ДАШБОРДА:

1. Create → Dashboard → Add visualization
2. Выберите Prometheus data source
3. Введите PromQL запрос, например:
   rate(mysql_global_status_questions[5m])
4. Настройте визуализацию (график, gauge, table)
5. Добавьте заголовок и описание
6. Save dashboard

ПОЛЕЗНЫЕ PROMQL ЗАПРОСЫ:

# Количество подключений
mysql_global_status_threads_connected

# Процент использования подключений
(mysql_global_status_threads_connected / mysql_global_variables_max_connections) * 100

# Queries Per Second (QPS)
rate(mysql_global_status_questions[5m])

# Slow queries per second
rate(mysql_global_status_slow_queries[5m])

# InnoDB buffer pool hit rate
rate(mysql_global_status_innodb_buffer_pool_read_requests[5m]) /
(rate(mysql_global_status_innodb_buffer_pool_read_requests[5m]) + 
 rate(mysql_global_status_innodb_buffer_pool_reads[5m])) * 100

# CPU usage
100 - (avg by(instance) (rate(node_cpu_seconds_total{mode="idle"}[5m])) * 100)

# Memory usage
(1 - (node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes)) * 100

# Disk usage
(1 - (node_filesystem_avail_bytes{mountpoint="/"} / 
      node_filesystem_size_bytes{mountpoint="/"})) * 100

═══════════════════════════════════════════════════════════════════════════════
12. TROUBLESHOOTING
═══════════════════════════════════════════════════════════════════════════════

ПРОБЛЕМА: Контейнеры не запускаются

Диагностика:
sudo docker compose ps
sudo docker compose logs
sudo docker compose logs <service_name>

Возможные причины:
1. Порты уже заняты
   Проверка: sudo netstat -tulpn | grep -E ':(9090|3000|9093|9100)'
   Решение: остановите процесс или измените порт в docker-compose.yml

2. Ошибки конфигурации
   Проверка: docker compose config
   Решение: исправьте синтаксис в конфигурационных файлах

3. Недостаточно прав
   Проверка: ls -la /opt/monitoring/docker/
   Решение: chown -R <user>:<group> /opt/monitoring/docker/

═══════════════════════════════════════════════════════════════════════════════

ПРОБЛЕМА: Target в состоянии DOWN в Prometheus

Диагностика:
http://your-monitoring-server:9090/targets

Возможные причины:
1. Exporter не запущен
   Проверка: systemctl status mysqld_exporter
   Решение: systemctl start mysqld_exporter

2. Firewall блокирует порт
   Проверка: sudo firewall-cmd --list-ports
   Решение: sudo firewall-cmd --permanent --add-port=9104/tcp
            sudo firewall-cmd --reload

3. Неправильный IP в конфигурации
   Проверка: cat /opt/monitoring/docker/prometheus/prometheus.yml
   Решение: исправьте IP и перезапустите prometheus

4. Exporter недоступен
   Проверка: curl http://target-ip:9104/metrics
   Решение: проверьте сеть, firewall, SELinux

═══════════════════════════════════════════════════════════════════════════════

ПРОБЛЕМА: Grafana не показывает данные

Диагностика:
1. Проверьте data source: Configuration → Data Sources → Prometheus → Test
2. Проверьте, что Prometheus собирает данные: http://your-monitoring-server:9090/graph
   Введите запрос: mysql_up
   Должно быть значение 1

Возможные причины:
1. Data source неправильно настроен
   Решение: измените URL на http://prometheus:9090 (не localhost!)

2. Нет данных в Prometheus
   Решение: проверьте targets в Prometheus UI

3. Неправильный временной диапазон
   Решение: выберите "Last 5 minutes" в правом верхнем углу

4. Метрики используют другие labels
   Решение: проверьте labels в Prometheus и подкорректируйте запросы

═══════════════════════════════════════════════════════════════════════════════

ПРОБЛЕМА: Алерты не приходят в Telegram

См. файл TELEGRAM_SETUP.txt, раздел TROUBLESHOOTING

Краткая диагностика:
1. Проверьте BOT_TOKEN и CHAT_ID
2. Проверьте логи: docker compose logs alertmanager
3. Проверьте, что вы отправили /start боту
4. Тестовый алерт: см. TELEGRAM_SETUP.txt

═══════════════════════════════════════════════════════════════════════════════

ПРОБЛЕМА: mysqld_exporter не может подключиться к MySQL

Диагностика:
sudo journalctl -u mysqld_exporter -f

Возможные причины:
1. Неправильный пароль в /etc/mysqld_exporter.cnf
   Решение: проверьте пароль, убедитесь что он совпадает с MySQL

2. Пользователь не создан или нет прав
   Проверка: mysql -u exporter -p
   Решение: пересоздайте пользователя с нужными правами

3. MySQL не запущен
   Проверка: systemctl status mysqld
   Решение: systemctl start mysqld

═══════════════════════════════════════════════════════════════════════════════

ПРОБЛЕМА: Высокое использование дискового пространства

Prometheus хранит метрики 15 дней (по умолчанию).

Проверка размера:
sudo du -sh /opt/monitoring/docker/prometheus/data/

Решения:
1. Уменьшить retention в docker-compose.yml:
   --storage.tsdb.retention.time=7d

2. Очистить старые данные:
   docker compose stop prometheus
   sudo rm -rf /opt/monitoring/docker/prometheus/data/*
   docker compose start prometheus

3. Увеличить диск

═══════════════════════════════════════════════════════════════════════════════
13. ОБСЛУЖИВАНИЕ
═══════════════════════════════════════════════════════════════════════════════

РЕЗЕРВНОЕ КОПИРОВАНИЕ:

Что бэкапить:
• /opt/monitoring/docker/grafana/data/ - дашборды и настройки Grafana
• /opt/monitoring/docker/prometheus/ - конфигурация Prometheus и rules
• /opt/monitoring/docker/alertmanager/ - конфигурация Alertmanager

Команда backup:
sudo tar -czf monitoring-backup-$(date +%Y%m%d).tar.gz \
  /opt/monitoring/docker/ \
  --exclude=/opt/monitoring/docker/prometheus/data \
  --exclude=/opt/monitoring/docker/grafana/data/plugins

Восстановление:
sudo tar -xzf monitoring-backup-20251031.tar.gz -C /

═══════════════════════════════════════════════════════════════════════════════

ОБНОВЛЕНИЕ КОМПОНЕНТОВ:

# Обновление Docker images
cd /opt/monitoring/docker
sudo docker compose pull
sudo docker compose up -d

# Обновление конкретного сервиса
sudo docker compose pull prometheus
sudo docker compose up -d prometheus

# Проверка версий
docker compose images

═══════════════════════════════════════════════════════════════════════════════

МОНИТОРИНГ САМОГО МОНИТОРИНГА:

Создайте алерты для мониторинга компонентов:

- alert: PrometheusDown
  expr: up{job="prometheus"} == 0
  for: 1m
  labels:
    severity: critical
  annotations:
    summary: "Prometheus недоступен"

- alert: GrafanaDown
  expr: up{job="grafana"} == 0
  for: 1m
  labels:
    severity: critical
  annotations:
    summary: "Grafana недоступна"

═══════════════════════════════════════════════════════════════════════════════

РОТАЦИЯ ЛОГОВ:

Docker по умолчанию ротирует логи контейнеров.

Проверка размера логов:
docker compose logs --tail=100 <service>

Ручная очистка:
docker compose down
docker system prune -a --volumes
docker compose up -d

═══════════════════════════════════════════════════════════════════════════════

МОНИТОРИНГ ПРОИЗВОДИТЕЛЬНОСТИ:

# Использование ресурсов контейнерами
docker stats

# Детальная информация
docker compose ps
docker compose top

═══════════════════════════════════════════════════════════════════════════════
14. BEST PRACTICES
═══════════════════════════════════════════════════════════════════════════════

БЕЗОПАСНОСТЬ:

1. Смените пароль администратора Grafana сразу после установки
2. Используйте сильные пароли для MySQL пользователя exporter
3. Ограничьте доступ к портам через firewall
4. Используйте HTTPS для production (настройте reverse proxy)
5. Регулярно обновляйте Docker images

ПРОИЗВОДИТЕЛЬНОСТЬ:

1. Настройте retention в Prometheus в зависимости от нужд:
   --storage.tsdb.retention.time=15d  (по умолчанию)
   
2. Уменьшите scrape_interval для менее критичных метрик
3. Используйте recording rules для сложных запросов
4. Мониторьте использование диска Prometheus

МОНИТОРИНГ:

1. Создайте дашборд для обзора всех критичных метрик
2. Настройте алерты на уровне WARNING до критичных проблем
3. Регулярно пересматривайте и обновляйте правила алертов
4. Документируйте runbooks для каждого типа алертов

МАСШТАБИРОВАНИЕ:

1. Для мониторинга нескольких MySQL серверов:
   - Добавьте новые targets в prometheus.yml
   - Используйте labels для идентификации (env, cluster, role)

2. Для высоконагруженных систем:
   - Используйте Prometheus federation
   - Рассмотрите Thanos или Cortex для долгосрочного хранения

3. Для распределенных систем:
   - Используйте service discovery (consul, kubernetes)
   - Настройте central Alertmanager

═══════════════════════════════════════════════════════════════════════════════

🎉 ПОЗДРАВЛЯЕМ!

Вы настроили полный стек мониторинга MySQL с:
✓ Real-time метриками
✓ Исторически данными
✓ Красивыми дашбордами
✓ Алертами в Telegram
✓ Мониторингом системы

═══════════════════════════════════════════════════════════════════════════════

📚 ДОПОЛНИТЕЛЬНЫЕ РЕСУРСЫ:

• VictoriaMetrics Documentation: https://docs.victoriametrics.com/
• VictoriaMetrics GitHub: https://github.com/VictoriaMetrics/VictoriaMetrics
• MetricsQL Guide: https://docs.victoriametrics.com/MetricsQL.html
• Grafana Documentation: https://grafana.com/docs/
• mysqld_exporter: https://github.com/prometheus/mysqld_exporter
• node_exporter: https://github.com/prometheus/node_exporter
• Grafana Dashboards: https://grafana.com/grafana/dashboards/

═══════════════════════════════════════════════════════════════════════════════
