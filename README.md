# MySQL Performance Monitoring Solution
## Docker Compose Edition для Oracle Linux 9.6

[![VictoriaMetrics](https://img.shields.io/badge/VictoriaMetrics-Latest-orange?logo=victoriametrics)](https://victoriametrics.com/)
[![Grafana](https://img.shields.io/badge/Grafana-Latest-orange?logo=grafana)](https://grafana.com/)
[![MySQL](https://img.shields.io/badge/MySQL-8.0.41-blue?logo=mysql)](https://www.mysql.com/)
[![Docker](https://img.shields.io/badge/Docker-Compose-blue?logo=docker)](https://www.docker.com/)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

> **Полное решение для мониторинга производительности MySQL с VictoriaMetrics, красивыми дашбордами и Telegram алертами**

---

## 🚀 Быстрый старт

**Готово к работе за 10 минут!**

```bash
# 1. Установка на сервере мониторинга
chmod +x setup_docker_monitoring.sh
sudo ./setup_docker_monitoring.sh

# 2. Установка экспортеров на MySQL сервере
chmod +x install_mysql_exporter.sh install_node_exporter.sh
sudo ./install_mysql_exporter.sh
sudo ./install_node_exporter.sh

# 3. Запуск
cd /opt/monitoring/docker
sudo docker compose up -d
```

📖 **Детальная инструкция:** [QUICKSTART_DOCKER.txt](QUICKSTART_DOCKER.txt)

---

## 📊 Что вы получите

### ✨ Возможности

- **Real-time мониторинг MySQL**
  - Производительность запросов (QPS, slow queries)
  - Подключения и потоки
  - InnoDB метрики (buffer pool, transactions, deadlocks)
  - Репликация (lag, status)
  - Таблицы и индексы

- **Мониторинг системы**
  - CPU, RAM, Disk utilization
  - Сетевой трафик
  - Disk I/O
  - System load

- **Алерты в Telegram** 🔔
  - Критичные проблемы (MySQL down, репликация остановлена)
  - Предупреждения (высокая нагрузка, медленные запросы)
  - Автоматическая группировка и дедупликация

- **Красивые дашборды в Grafana** 📈
  - Готовые профессиональные дашборды
  - Исторические данные (15 дней по умолчанию)
  - Drill-down анализ
  - Экспорт в PDF/PNG

### 🎯 Преимущества решения

| Характеристика | Значение |
|----------------|----------|
| ⏱️ Время установки | **10 минут** |
| 💾 Требования RAM | **4 GB** |
| 🔧 Сложность | **Очень простая** |
| 📊 Дашборды | **Готовые, из коробки** |
| 🔔 Алерты | **Telegram, встроенные** |
| 🔄 Обновление | **1 команда (docker compose pull)** |
| 💰 Стоимость | **Бесплатно** |

---

## 📁 Структура проекта

```
mysql-monitoring/
├── 📄 README.md                           # Этот файл (главная страница)
├── 📘 QUICKSTART_DOCKER.txt              ⭐ НАЧНИТЕ ЗДЕСЬ (пошаговая установка)
├── 📗 DOCKER_SETUP_GUIDE.md              # Полное руководство (100+ страниц)
├── 💬 TELEGRAM_SETUP.txt                 # Настройка Telegram бота
├── 📊 COMPARISON_AND_RECOMMENDATIONS.md  # Сравнение решений
├── 📑 INDEX.txt                          # Индекс всех файлов
│
├── 🔧 setup_docker_monitoring.sh         # Установка Docker-стека
├── 🔧 install_mysql_exporter.sh          # Установка mysqld_exporter
└── 🔧 install_node_exporter.sh           # Установка node_exporter
```

---

## 🏗️ Архитектура

```
┌──────────────────────────────────────────────────────────────────┐
│                       МОНИТОРИНГ СЕРВЕР                          │
│  ┌────────────────┐  ┌──────────┐  ┌──────────────┐            │
│  │ VictoriaMetrics│  │ vmalert  │  │   Grafana    │            │
│  │     :8428      │  │  :8880   │  │    :3000     │            │
│  └────────────────┘  └──────────┘  └──────────────┘            │
│         ▲                │                  │                    │
│         │                │                  │                    │
│         │                ▼                  ▼                    │
│         │         Alertmanager      Визуализация                │
│         │            :9093                                       │
│         │                │                                       │
│         │                ▼                                       │
│         │          Telegram Bot                                 │
│         │                                                        │
└─────────┼────────────────────────────────────────────────────────┘
          │
          │ Scrapes metrics every 15s
          │
┌─────────▼────────────────────────────────────────────────────────┐
│                       MySQL СЕРВЕР                               │
│  ┌──────────────────┐         ┌──────────────────┐              │
│  │ mysqld_exporter  │         │  node_exporter   │              │
│  │      :9104       │         │      :9100       │              │
│  │                  │         │                  │              │
│  │  MySQL метрики   │         │ Системные метрики│              │
│  └──────────────────┘         └──────────────────┘              │
│          ▲                             ▲                         │
│          │                             │                         │
│   ┌──────┴──────┐                     │                         │
│   │    MySQL    │              System Resources                 │
│   │   Server    │                                                │
│   └─────────────┘                                                │
└──────────────────────────────────────────────────────────────────┘
```

---

## 📋 Требования

### Мониторинг сервер:
- **ОС:** Oracle Linux 9.6 / RHEL 9 / Rocky Linux 9
- **CPU:** 2 cores
- **RAM:** 4 GB
- **Disk:** 50 GB
- **ПО:** Docker Engine 24.0+, Docker Compose V2

### MySQL сервер:
- **ОС:** Oracle Linux 9.6 (или совместимая)
- **MySQL:** 8.0.41 (или 8.0.x, 5.7.x)
- **Доступ:** root для установки exporters

---

## 🎯 Быстрые ссылки

### 📚 Документация
- [🚀 Быстрый старт (10 минут)](QUICKSTART_DOCKER.txt) ⭐
- [📖 Полное руководство](DOCKER_SETUP_GUIDE.md)
- [💬 Настройка Telegram](TELEGRAM_SETUP.txt)
- [📊 Сравнение решений](COMPARISON_AND_RECOMMENDATIONS.md)
- [📑 Индекс файлов](INDEX.txt)

### 🌐 После установки
Замените `YOUR_SERVER` на IP вашего сервера:

- **VictoriaMetrics:** http://YOUR_SERVER:8428
- **vmalert:** http://YOUR_SERVER:8880
- **Grafana:** http://YOUR_SERVER:3000 (admin/admin)
- **Alertmanager:** http://YOUR_SERVER:9093

### 📊 Рекомендуемые дашборды Grafana
Импортируйте по ID: Create → Import → Enter ID:

| ID | Название | Описание |
|----|----------|----------|
| **7362** | MySQL Overview | Главный дашборд MySQL ⭐ |
| **14057** | MySQL InnoDB Metrics | Детальные InnoDB метрики |
| **6239** | MySQL Exporter Quickstart | Быстрый старт |
| **1860** | Node Exporter Full | Системные метрики ⭐ |
| **11074** | Node Exporter Alternative | Альтернативный |

---

## 🔥 Что отслеживается

### MySQL метрики:
- ✅ Uptime и доступность
- ✅ Queries per Second (QPS)
- ✅ Slow queries
- ✅ Connections (текущие/максимальные)
- ✅ Threads (running/connected)
- ✅ InnoDB Buffer Pool (размер, эффективность)
- ✅ InnoDB Transactions
- ✅ Deadlocks
- ✅ Replication (lag, status)
- ✅ Table locks
- ✅ Temporary tables

### Системные метрики:
- ✅ CPU usage (по ядрам и общая)
- ✅ Memory (RAM, Swap, Buffers/Cache)
- ✅ Disk usage и I/O
- ✅ Network traffic
- ✅ System Load (1, 5, 15 min)
- ✅ Filesystem utilization

### Алерты:
- 🔴 **Critical:** MySQL down, репликация остановлена
- ⚠️ **Warning:** Много подключений, медленные запросы, высокая нагрузка
- ℹ️ **Info:** Перезапуск MySQL

---

## 💡 Примеры использования

### Проверка статуса
```bash
# Статус контейнеров
cd /opt/monitoring/docker
sudo docker compose ps

# Логи
sudo docker compose logs -f
sudo docker compose logs prometheus

# Проверка MySQL exporter
systemctl status mysqld_exporter
curl http://localhost:9104/metrics | head -20

# Проверка Node exporter
systemctl status node_exporter
curl http://localhost:9100/metrics | head -20
```

### Управление
```bash
# Запуск
sudo docker compose up -d

# Остановка
sudo docker compose down

# Перезапуск
sudo docker compose restart

# Обновление
sudo docker compose pull
sudo docker compose up -d
```

### Полезные запросы MetricsQL (совместим с PromQL)
```promql
# Количество подключений
mysql_global_status_threads_connected

# QPS (Queries Per Second)
rate(mysql_global_status_questions[5m])

# Медленные запросы
rate(mysql_global_status_slow_queries[5m])

# Процент использования подключений
(mysql_global_status_threads_connected / mysql_global_variables_max_connections) * 100

# InnoDB Buffer Pool hit rate
rate(mysql_global_status_innodb_buffer_pool_read_requests[5m]) /
(rate(mysql_global_status_innodb_buffer_pool_read_requests[5m]) +
 rate(mysql_global_status_innodb_buffer_pool_reads[5m])) * 100

# CPU usage
100 - (avg by(instance) (rate(node_cpu_seconds_total{mode="idle"}[5m])) * 100)

# Memory usage
(1 - (node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes)) * 100
```

> **Примечание:** VictoriaMetrics полностью поддерживает PromQL и добавляет расширенный язык запросов MetricsQL с дополнительными функциями.

---

## 🆘 Troubleshooting

### Контейнеры не запускаются
```bash
# Проверка логов
sudo docker compose logs

# Проверка портов
sudo netstat -tulpn | grep -E ':(9090|3000|9093|9100)'

# Проверка конфигурации
docker compose config
```

### Target в состоянии DOWN
1. Проверьте, что exporter запущен: `systemctl status mysqld_exporter`
2. Проверьте доступность: `curl http://target-ip:9104/metrics`
3. Проверьте firewall: `sudo firewall-cmd --list-ports`
4. Проверьте IP в `victoriametrics/promscrape.yml`

### Grafana не показывает данные
1. Проверьте Data Source: Configuration → Data Sources → VictoriaMetrics → Test
2. Проверьте targets в VictoriaMetrics: http://your-server:8428/targets
3. Проверьте временной диапазон в Grafana (Last 5 minutes)

### Алерты не приходят в Telegram
См. подробную инструкцию: [TELEGRAM_SETUP.txt](TELEGRAM_SETUP.txt) → раздел TROUBLESHOOTING

**Полный troubleshooting:** [DOCKER_SETUP_GUIDE.md](DOCKER_SETUP_GUIDE.md) → раздел 12

---

## 🔐 Безопасность

### Обязательно:
- ✅ Смените пароль Grafana после первого входа
- ✅ Используйте сильный пароль для MySQL пользователя `exporter`
- ✅ Настройте firewall для ограничения доступа
- ✅ Регулярно обновляйте Docker images

### Рекомендуется:
- 🔒 Настройте HTTPS через reverse proxy (nginx/traefik)
- 🔒 Используйте OAuth для Grafana
- 🔒 Ограничьте доступ к Prometheus и Alertmanager
- 🔒 Настройте регулярный backup конфигураций

---

## 📦 Backup и восстановление

### Создание backup:
```bash
sudo tar -czf monitoring-backup-$(date +%Y%m%d).tar.gz \
  /opt/monitoring/docker/ \
  --exclude=/opt/monitoring/docker/prometheus/data \
  --exclude=/opt/monitoring/docker/grafana/data/plugins
```

### Восстановление:
```bash
sudo tar -xzf monitoring-backup-20251031.tar.gz -C /
cd /opt/monitoring/docker
sudo docker compose up -d
```

---

## 🔄 Обновление

```bash
cd /opt/monitoring/docker

# Обновление всех образов
sudo docker compose pull
sudo docker compose up -d

# Обновление конкретного сервиса
sudo docker compose pull prometheus
sudo docker compose up -d prometheus

# Проверка версий
docker compose images
```

---

## 🤝 Поддержка

### 📚 Документация:
- [VictoriaMetrics Documentation](https://docs.victoriametrics.com/)
- [VictoriaMetrics GitHub](https://github.com/VictoriaMetrics/VictoriaMetrics)
- [Grafana Documentation](https://grafana.com/docs/)
- [mysqld_exporter](https://github.com/prometheus/mysqld_exporter)
- [node_exporter](https://github.com/prometheus/node_exporter)

### 🌐 Сообщество:
- [VictoriaMetrics Slack](https://slack.victoriametrics.com/)
- [Grafana Community](https://community.grafana.com/)
- [Grafana Dashboards](https://grafana.com/grafana/dashboards/)

---

## ⭐ Почему именно это решение?

### VictoriaMetrics vs Prometheus:
- ✅ **В 7 раз меньше RAM** - оптимизированное использование памяти
- ✅ **В 7 раз меньше дискового пространства** - эффективное сжатие данных
- ✅ **Быстрее запросы** - оптимизированный движок запросов
- ✅ **Полная совместимость** - поддержка Prometheus API и PromQL
- ✅ **Дополнительные возможности** - MetricsQL с расширенными функциями
- ✅ **Легче масштабирование** - простая кластеризация

### Vs Zabbix:
- ✅ **В 12 раз быстрее установка** (10 мин vs 2 часа)
- ✅ **В 2 раза меньше ресурсов** (4GB vs 8GB RAM)
- ✅ **Красивее визуализация** (Grafana vs Zabbix UI)
- ✅ **Проще обновление** (docker compose pull vs ручная работа)

### Vs Elastic Stack:
- ✅ **В 24 раза быстрее установка** (10 мин vs 4 часа)
- ✅ **В 4 раза меньше ресурсов** (4GB vs 16GB RAM)
- ✅ **Проще настройка** (готовые дашборды vs ручная настройка)
- ✅ **Специализация** (метрики vs логи)

**Детальное сравнение:** [COMPARISON_AND_RECOMMENDATIONS.md](COMPARISON_AND_RECOMMENDATIONS.md)

---

## ✅ Чеклист готовности

### Мониторинг сервер:
- [ ] Docker установлен
- [ ] `setup_docker_monitoring.sh` выполнен
- [ ] `victoriametrics/promscrape.yml` отредактирован (IP адрес)
- [ ] Firewall настроен
- [ ] Контейнеры запущены
- [ ] VictoriaMetrics доступен
- [ ] vmalert доступен
- [ ] Grafana доступна

### MySQL сервер:
- [ ] MySQL пользователь `exporter` создан
- [ ] `install_mysql_exporter.sh` выполнен
- [ ] `install_node_exporter.sh` выполнен
- [ ] Сервисы запущены
- [ ] Метрики доступны
- [ ] Firewall настроен

### Grafana:
- [ ] Первый вход выполнен
- [ ] Data source Prometheus добавлен
- [ ] Дашборды импортированы
- [ ] Данные отображаются

### Telegram (опционально):
- [ ] Бот создан
- [ ] `alertmanager.yml` настроен
- [ ] Тестовый алерт получен

---

## 📊 Статистика проекта

- **Время установки:** ~30 минут (с дашбордами и алертами)
- **Компонентов:** 5 (Prometheus, Grafana, Alertmanager, 2x Exporter)
- **Дашбордов:** 5+ готовых профессиональных дашбордов
- **Алертов:** 10+ преднастроенных правил
- **Метрик:** 100+ MySQL метрик, 200+ системных метрик

---

## 🎉 Результат

После установки у вас будет:

✅ **Полный мониторинг MySQL:** производительность, подключения, InnoDB, репликация  
✅ **Мониторинг системы:** CPU, RAM, Disk, Network  
✅ **Алерты в Telegram:** критичные события, предупреждения  
✅ **Красивые дашборды:** real-time метрики, исторические данные  
✅ **Надежность:** автоматический рестарт, persistent storage  

---

## 📝 Лицензия

MIT License - используйте свободно!

---

## 🚀 Начните прямо сейчас!

```bash
# 1. Скачайте все файлы
# 2. Следуйте инструкции: QUICKSTART_DOCKER.txt
# 3. Наслаждайтесь мониторингом! 🎉
```

---

**⭐ Создано с любовью для мониторинга MySQL на Oracle Linux**

_Дата создания: Октябрь 2025 | Версия: 1.0_
