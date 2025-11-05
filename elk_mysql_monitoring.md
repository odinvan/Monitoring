# MySQL Monitoring с Elasticsearch Stack
# Вариант с ELK Stack (Elasticsearch + Logstash + Kibana)

## Архитектура:
MySQL → Filebeat → Logstash → Elasticsearch → Kibana
или
MySQL → Metricbeat → Elasticsearch → Kibana

## Преимущества:
- У вас уже есть Elasticsearch 8.8.1
- Отличная визуализация в Kibana
- Корреляция логов и метрик
- Мощный поиск и анализ

## Вариант 1: Metricbeat (рекомендуется для метрик)

### 1. Установка Metricbeat

```bash
# Установка Metricbeat
sudo rpm --import https://artifacts.elastic.co/GPG-KEY-elasticsearch

sudo tee /etc/yum.repos.d/elastic.repo > /dev/null <<'EOF'
[elastic-8.x]
name=Elastic repository for 8.x packages
baseurl=https://artifacts.elastic.co/packages/8.x/yum
gpgcheck=1
gpgkey=https://artifacts.elastic.co/GPG-KEY-elasticsearch
enabled=1
autorefresh=1
type=rpm-md
EOF

sudo dnf install -y metricbeat

# Включение модуля MySQL
sudo metricbeat modules enable mysql

# Настройка модуля MySQL
sudo tee /etc/metricbeat/modules.d/mysql.yml > /dev/null <<'EOF'
# Module: mysql
# Docs: https://www.elastic.co/guide/en/beats/metricbeat/current/metricbeat-module-mysql.html

- module: mysql
  metricsets:
    - status
    - galera_status
  period: 10s
  hosts: ["tcp(127.0.0.1:3306)/"]
  username: metricbeat_user
  password: "MetricBeat2024!"

- module: mysql
  metricsets:
    - performance
  period: 60s
  hosts: ["tcp(127.0.0.1:3306)/"]
  username: metricbeat_user
  password: "MetricBeat2024!"
EOF

# Настройка подключения к Elasticsearch
sudo tee /etc/metricbeat/metricbeat.yml > /dev/null <<'EOF'
metricbeat.config.modules:
  path: ${path.config}/modules.d/*.yml
  reload.enabled: false

setup.template.settings:
  index.number_of_shards: 1
  index.codec: best_compression

setup.kibana:
  host: "localhost:5601"

output.elasticsearch:
  hosts: ["localhost:9200"]
  # Если ES с аутентификацией:
  # username: "elastic"
  # password: "changeme"
  # protocol: "https"
  # ssl.verification_mode: none

processors:
  - add_host_metadata: ~
  - add_cloud_metadata: ~
  - add_docker_metadata: ~
EOF

# Создание пользователя MySQL для Metricbeat
mysql -u root -p <<'EOSQL'
CREATE USER IF NOT EXISTS 'metricbeat_user'@'localhost' 
  IDENTIFIED BY 'MetricBeat2024!';
GRANT SELECT ON *.* TO 'metricbeat_user'@'localhost';
GRANT PROCESS ON *.* TO 'metricbeat_user'@'localhost';
GRANT REPLICATION CLIENT ON *.* TO 'metricbeat_user'@'localhost';
FLUSH PRIVILEGES;
EOSQL

# Тестирование конфигурации
sudo metricbeat test config
sudo metricbeat test modules mysql
sudo metricbeat test output

# Установка дашбордов в Kibana
sudo metricbeat setup --dashboards

# Запуск Metricbeat
sudo systemctl enable metricbeat
sudo systemctl start metricbeat
sudo systemctl status metricbeat
```

### 2. Установка и настройка Kibana (если еще не установлена)

```bash
# Установка Kibana
sudo dnf install -y kibana

# Настройка Kibana
sudo tee /etc/kibana/kibana.yml > /dev/null <<'EOF'
server.port: 5601
server.host: "0.0.0.0"
elasticsearch.hosts: ["http://localhost:9200"]

# Если ES с аутентификацией:
# elasticsearch.username: "kibana_system"
# elasticsearch.password: "changeme"
EOF

# Firewall
sudo firewall-cmd --permanent --add-port=5601/tcp
sudo firewall-cmd --reload

# Запуск Kibana
sudo systemctl enable kibana
sudo systemctl start kibana

# Ждем запуска (может занять минуту)
sleep 60
```

### 3. Доступ к дашбордам

Откройте в браузере: http://YOUR_SERVER_IP:5601

Готовые дашборды MySQL:
- **[Metricbeat MySQL] Overview** - общий обзор
- **[Metricbeat MySQL] Performance** - производительность

## Вариант 2: Filebeat для логов + Metricbeat для метрик

### 1. Установка Filebeat для сбора логов

```bash
sudo dnf install -y filebeat

# Включение модуля MySQL
sudo filebeat modules enable mysql

# Настройка модуля
sudo tee /etc/filebeat/modules.d/mysql.yml > /dev/null <<'EOF'
- module: mysql
  error:
    enabled: true
    var.paths: ["/var/log/mysql/error.log"]
    
  slowlog:
    enabled: true
    var.paths: ["/var/log/mysql/mysql-slow.log"]
EOF

# Настройка output
sudo tee /etc/filebeat/filebeat.yml > /dev/null <<'EOF'
filebeat.config.modules:
  path: ${path.config}/modules.d/*.yml
  reload.enabled: false

setup.kibana:
  host: "localhost:5601"

output.elasticsearch:
  hosts: ["localhost:9200"]

processors:
  - add_host_metadata: ~
  - add_cloud_metadata: ~
EOF

# Создание директории для логов
sudo mkdir -p /var/log/mysql
sudo chown mysql:mysql /var/log/mysql

# Убедитесь, что в /etc/my.cnf включены логи:
# [mysqld]
# log_error = /var/log/mysql/error.log
# slow_query_log = 1
# slow_query_log_file = /var/log/mysql/mysql-slow.log
# long_query_time = 2

# Перезапуск MySQL для применения изменений логирования
sudo systemctl restart mysqld

# Установка дашбордов
sudo filebeat setup --dashboards

# Запуск Filebeat
sudo systemctl enable filebeat
sudo systemctl start filebeat
```

## Вариант 3: Logstash для расширенной обработки (опционально)

```bash
# Установка Logstash
sudo dnf install -y logstash

# Создание конфигурации для MySQL
sudo tee /etc/logstash/conf.d/mysql-metrics.conf > /dev/null <<'EOF'
input {
  jdbc {
    jdbc_driver_library => "/usr/share/logstash/mysql-connector-java.jar"
    jdbc_driver_class => "com.mysql.jdbc.Driver"
    jdbc_connection_string => "jdbc:mysql://localhost:3306/mysql"
    jdbc_user => "logstash_user"
    jdbc_password => "LogstashPass2024!"
    schedule => "*/30 * * * * *"
    statement => "SELECT 
      VARIABLE_NAME, VARIABLE_VALUE 
      FROM performance_schema.global_status 
      WHERE VARIABLE_NAME IN (
        'Connections', 'Queries', 'Slow_queries', 
        'Threads_connected', 'Threads_running',
        'Innodb_buffer_pool_read_requests',
        'Innodb_buffer_pool_reads'
      )"
  }
}

filter {
  mutate {
    convert => { "VARIABLE_VALUE" => "integer" }
    rename => { "VARIABLE_NAME" => "metric_name" }
    rename => { "VARIABLE_VALUE" => "metric_value" }
    add_field => { "[@metadata][index]" => "mysql-metrics" }
  }
}

output {
  elasticsearch {
    hosts => ["localhost:9200"]
    index => "mysql-metrics-%{+YYYY.MM.dd}"
  }
}
EOF

# Скачивание MySQL JDBC драйвера
cd /tmp
wget https://dev.mysql.com/get/Downloads/Connector-J/mysql-connector-java-8.0.33.tar.gz
tar -xzf mysql-connector-java-8.0.33.tar.gz
sudo cp mysql-connector-java-8.0.33/mysql-connector-java-8.0.33.jar /usr/share/logstash/mysql-connector-java.jar

# Создание пользователя для Logstash
mysql -u root -p <<'EOSQL'
CREATE USER IF NOT EXISTS 'logstash_user'@'localhost' 
  IDENTIFIED BY 'LogstashPass2024!';
GRANT SELECT ON *.* TO 'logstash_user'@'localhost';
GRANT PROCESS ON *.* TO 'logstash_user'@'localhost';
FLUSH PRIVILEGES;
EOSQL

# Запуск Logstash
sudo systemctl enable logstash
sudo systemctl start logstash
```

## Создание кастомных визуализаций в Kibana

1. Откройте Kibana: http://YOUR_SERVER_IP:5601
2. Перейдите в **Analytics → Dashboard**
3. Найдите готовые дашборды MySQL или создайте свой

### Полезные визуализации:

**Метрики производительности:**
- Line chart: mysql.status.queries (queries per second)
- Gauge: mysql.status.threads.connected
- Area chart: mysql.status.connections
- Metric: mysql.status.slow_queries

**Логи:**
- Data table: MySQL error logs
- Bar chart: Slow queries by time

## Настройка алертинга в Kibana

```
Stack Management → Rules → Create rule

Пример правила для медленных запросов:
- Index: metricbeat-*
- Condition: mysql.status.slow_queries > 10 за последние 5 минут
- Action: Email/Slack notification
```

## Проверка работы

```bash
# Проверка индексов в Elasticsearch
curl -X GET "localhost:9200/_cat/indices/metricbeat-*?v"

# Проверка данных
curl -X GET "localhost:9200/metricbeat-*/_search?size=1&pretty"

# Логи Metricbeat
sudo journalctl -u metricbeat -f

# Логи Filebeat
sudo journalctl -u filebeat -f
```

## Рекомендации:

1. **Index Lifecycle Management (ILM)** - настройте ротацию индексов
2. **Retention policy** - удаляйте старые данные (например, через 30 дней)
3. **Создайте alerts** для критичных метрик
4. **Используйте Kibana Canvas** для презентабельных дашбордов
5. **Настройте Watchers** для автоматических действий

## Troubleshooting:

```bash
# Если Metricbeat не собирает данные
sudo metricbeat -e -d "*" # Debug mode

# Проверка доступа к MySQL
mysql -u metricbeat_user -p -e "SHOW STATUS"

# Проверка Elasticsearch
curl http://localhost:9200/_cluster/health?pretty
```
