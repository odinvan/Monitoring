-- MySQL Monitoring User Setup
-- Создание пользователя для экспорта метрик

-- Создаем пользователя с ограничением количества соединений
CREATE USER IF NOT EXISTS 'exporter'@'localhost' 
  IDENTIFIED BY 'StrongPassword123!' 
  WITH MAX_USER_CONNECTIONS 3;

-- Предоставляем необходимые привилегии
GRANT PROCESS, REPLICATION CLIENT, SELECT ON *.* TO 'exporter'@'localhost';

-- Для сбора метрик из Performance Schema
GRANT SELECT ON performance_schema.* TO 'exporter'@'localhost';

-- Применяем изменения
FLUSH PRIVILEGES;

-- Проверяем созданного пользователя
SELECT User, Host, max_user_connections FROM mysql.user WHERE User = 'exporter';

-- Проверяем привилегии
SHOW GRANTS FOR 'exporter'@'localhost';
