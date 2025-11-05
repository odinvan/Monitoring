#!/bin/bash

# MySQL Health Check and Pre-Monitoring Diagnostic Script
# Проверка состояния MySQL перед настройкой мониторинга

echo "=========================================="
echo "MySQL Health Check & Diagnostic"
echo "=========================================="
echo ""

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# MySQL connection parameters
MYSQL_USER="root"
MYSQL_PASS=""

# Function to run MySQL query
run_query() {
    mysql -u${MYSQL_USER} -p${MYSQL_PASS} -ANe "$1" 2>/dev/null
}

# Check if MySQL is running
echo "1. MySQL Service Status"
echo "----------------------"
if systemctl is-active --quiet mysqld; then
    echo -e "${GREEN}✓ MySQL service is running${NC}"
else
    echo -e "${RED}✗ MySQL service is NOT running${NC}"
    exit 1
fi
echo ""

# MySQL Version
echo "2. MySQL Version"
echo "----------------"
VERSION=$(mysql -V)
echo "$VERSION"
echo ""

# Uptime
echo "3. MySQL Uptime"
echo "---------------"
UPTIME=$(run_query "SHOW STATUS LIKE 'Uptime';" | awk '{print $2}')
UPTIME_DAYS=$((UPTIME / 86400))
echo "Uptime: $UPTIME seconds ($UPTIME_DAYS days)"
echo ""

# Current Connections
echo "4. Current Connections"
echo "---------------------"
CURRENT_CONN=$(run_query "SHOW STATUS LIKE 'Threads_connected';" | awk '{print $2}')
MAX_CONN=$(run_query "SHOW VARIABLES LIKE 'max_connections';" | awk '{print $2}')
CONN_PERCENT=$((CURRENT_CONN * 100 / MAX_CONN))

echo "Current connections: $CURRENT_CONN"
echo "Max connections: $MAX_CONN"
echo "Usage: $CONN_PERCENT%"

if [ $CONN_PERCENT -gt 80 ]; then
    echo -e "${RED}⚠ WARNING: Connection usage is high!${NC}"
elif [ $CONN_PERCENT -gt 60 ]; then
    echo -e "${YELLOW}⚠ CAUTION: Connection usage is moderate${NC}"
else
    echo -e "${GREEN}✓ Connection usage is normal${NC}"
fi
echo ""

# Thread Statistics
echo "5. Thread Statistics"
echo "-------------------"
run_query "SHOW STATUS LIKE 'Threads%';" | column -t
echo ""

# Query Statistics
echo "6. Query Statistics"
echo "------------------"
QUERIES=$(run_query "SHOW STATUS LIKE 'Queries';" | awk '{print $2}')
QPS=$(echo "scale=2; $QUERIES / $UPTIME" | bc)
echo "Total queries: $QUERIES"
echo "Queries per second (average): $QPS"

SLOW_QUERIES=$(run_query "SHOW STATUS LIKE 'Slow_queries';" | awk '{print $2}')
echo "Slow queries: $SLOW_QUERIES"

if [ $SLOW_QUERIES -gt 100 ]; then
    echo -e "${YELLOW}⚠ Consider analyzing slow query log${NC}"
fi
echo ""

# InnoDB Buffer Pool
echo "7. InnoDB Buffer Pool Status"
echo "----------------------------"
BUFFER_POOL_SIZE=$(run_query "SHOW VARIABLES LIKE 'innodb_buffer_pool_size';" | awk '{print $2}')
BUFFER_POOL_SIZE_GB=$(echo "scale=2; $BUFFER_POOL_SIZE / 1024 / 1024 / 1024" | bc)
echo "Buffer pool size: $BUFFER_POOL_SIZE_GB GB"

BUFFER_READS=$(run_query "SHOW STATUS LIKE 'Innodb_buffer_pool_read_requests';" | awk '{print $2}')
DISK_READS=$(run_query "SHOW STATUS LIKE 'Innodb_buffer_pool_reads';" | awk '{print $2}')

if [ $BUFFER_READS -gt 0 ]; then
    HIT_RATIO=$(echo "scale=4; (1 - $DISK_READS / $BUFFER_READS) * 100" | bc)
    echo "Buffer pool hit ratio: $HIT_RATIO%"
    
    if (( $(echo "$HIT_RATIO < 95" | bc -l) )); then
        echo -e "${YELLOW}⚠ Buffer pool hit ratio is low, consider increasing innodb_buffer_pool_size${NC}"
    else
        echo -e "${GREEN}✓ Buffer pool hit ratio is good${NC}"
    fi
fi
echo ""

# Table Cache
echo "8. Table Cache"
echo "-------------"
run_query "SHOW STATUS LIKE 'Open_tables';" | column -t
run_query "SHOW STATUS LIKE 'Opened_tables';" | column -t
TABLE_CACHE=$(run_query "SHOW VARIABLES LIKE 'table_open_cache';" | awk '{print $2}')
echo "table_open_cache: $TABLE_CACHE"
echo ""

# Performance Schema
echo "9. Performance Schema Status"
echo "---------------------------"
PERF_SCHEMA=$(run_query "SHOW VARIABLES LIKE 'performance_schema';" | awk '{print $2}')
if [ "$PERF_SCHEMA" = "ON" ]; then
    echo -e "${GREEN}✓ Performance Schema is ENABLED${NC}"
else
    echo -e "${YELLOW}⚠ Performance Schema is DISABLED${NC}"
    echo "  Consider enabling for better monitoring:"
    echo "  Add to /etc/my.cnf: performance_schema = ON"
fi
echo ""

# Binary Logs
echo "10. Binary Log Status"
echo "--------------------"
LOG_BIN=$(run_query "SHOW VARIABLES LIKE 'log_bin';" | awk '{print $2}')
if [ "$LOG_BIN" = "ON" ]; then
    echo -e "${GREEN}✓ Binary logging is ENABLED${NC}"
    run_query "SHOW BINARY LOGS;" 2>/dev/null | head -5
else
    echo "Binary logging is DISABLED"
fi
echo ""

# Slow Query Log
echo "11. Slow Query Log Status"
echo "------------------------"
SLOW_LOG=$(run_query "SHOW VARIABLES LIKE 'slow_query_log';" | awk '{print $2}')
if [ "$SLOW_LOG" = "ON" ]; then
    echo -e "${GREEN}✓ Slow query log is ENABLED${NC}"
    SLOW_LOG_FILE=$(run_query "SHOW VARIABLES LIKE 'slow_query_log_file';" | awk '{print $2}')
    LONG_QUERY_TIME=$(run_query "SHOW VARIABLES LIKE 'long_query_time';" | awk '{print $2}')
    echo "Log file: $SLOW_LOG_FILE"
    echo "Threshold: $LONG_QUERY_TIME seconds"
else
    echo -e "${YELLOW}⚠ Slow query log is DISABLED${NC}"
    echo "  Consider enabling for performance analysis:"
    echo "  SET GLOBAL slow_query_log = 1;"
    echo "  SET GLOBAL long_query_time = 2;"
fi
echo ""

# Replication Status
echo "12. Replication Status"
echo "---------------------"
REPLICA_STATUS=$(run_query "SHOW REPLICA STATUS\G" 2>/dev/null)
if [ -n "$REPLICA_STATUS" ]; then
    echo "This server is a REPLICA"
    echo "$REPLICA_STATUS" | grep -E "Replica_IO_Running|Replica_SQL_Running|Seconds_Behind_Source"
else
    echo "This server is NOT configured as a replica"
fi
echo ""

# Database Sizes
echo "13. Database Sizes (Top 5)"
echo "-------------------------"
run_query "SELECT 
    table_schema AS 'Database',
    ROUND(SUM(data_length + index_length) / 1024 / 1024, 2) AS 'Size (MB)'
FROM information_schema.TABLES
GROUP BY table_schema
ORDER BY SUM(data_length + index_length) DESC
LIMIT 5;" | column -t
echo ""

# Storage Engines
echo "14. Storage Engines in Use"
echo "-------------------------"
run_query "SELECT 
    ENGINE,
    COUNT(*) AS 'Tables'
FROM information_schema.TABLES
WHERE table_schema NOT IN ('information_schema', 'mysql', 'performance_schema', 'sys')
GROUP BY ENGINE;" | column -t
echo ""

# System Resources
echo "15. System Resources"
echo "-------------------"
echo "CPU cores: $(nproc)"
echo "Total RAM: $(free -h | awk '/^Mem:/ {print $2}')"
echo "Available RAM: $(free -h | awk '/^Mem:/ {print $7}')"
echo ""

# MySQL Configuration File
echo "16. MySQL Configuration"
echo "----------------------"
MY_CNF=$(mysql --help | grep "Default options" -A 1 | tail -1 | awk '{print $1}')
echo "Config files checked: $MY_CNF"
if [ -f /etc/my.cnf ]; then
    echo "Main config: /etc/my.cnf"
fi
if [ -d /etc/my.cnf.d ]; then
    echo "Additional configs: /etc/my.cnf.d/"
fi
echo ""

# Monitoring Users Check
echo "17. Existing Monitoring Users"
echo "----------------------------"
MONITORING_USERS=$(run_query "SELECT User, Host FROM mysql.user WHERE User IN ('exporter', 'zbx_monitor', 'metricbeat_user', 'logstash_user');" 2>/dev/null)
if [ -n "$MONITORING_USERS" ]; then
    echo "$MONITORING_USERS" | column -t
else
    echo "No monitoring users found"
    echo "You'll need to create one for monitoring tools"
fi
echo ""

# Summary and Recommendations
echo "=========================================="
echo "SUMMARY & RECOMMENDATIONS"
echo "=========================================="
echo ""

# Check if Performance Schema should be enabled
if [ "$PERF_SCHEMA" != "ON" ]; then
    echo -e "${YELLOW}1. Enable Performance Schema for better monitoring${NC}"
    echo "   Add to /etc/my.cnf:"
    echo "   [mysqld]"
    echo "   performance_schema = ON"
    echo ""
fi

# Check if Slow Query Log should be enabled
if [ "$SLOW_LOG" != "ON" ]; then
    echo -e "${YELLOW}2. Enable Slow Query Log for query analysis${NC}"
    echo "   Add to /etc/my.cnf:"
    echo "   [mysqld]"
    echo "   slow_query_log = 1"
    echo "   slow_query_log_file = /var/log/mysql/mysql-slow.log"
    echo "   long_query_time = 2"
    echo ""
fi

# Check connection usage
if [ $CONN_PERCENT -gt 60 ]; then
    echo -e "${YELLOW}3. Monitor connection usage closely${NC}"
    echo "   Current: $CONN_PERCENT% of max_connections"
    echo ""
fi

# Final recommendation
echo -e "${GREEN}Ready to configure monitoring!${NC}"
echo ""
echo "Recommended next steps:"
echo "1. Choose monitoring solution (Prometheus+Grafana / Zabbix / ELK)"
echo "2. Create monitoring user with appropriate privileges"
echo "3. Configure monitoring tool"
echo "4. Set up alerting for critical metrics"
echo ""
echo "For detailed instructions, see: COMPARISON_AND_RECOMMENDATIONS.md"
echo ""
