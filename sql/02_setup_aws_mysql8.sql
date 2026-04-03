-- ============================================================================
-- SCRIPT DE CONFIGURACIÓN - SERVIDOR EN LA NUBE (AWS MySQL 8.0+)
-- ============================================================================
-- Propósito: Crear la base de datos remota con la misma estructura
-- Nota: Este script está optimizado para MySQL 8.0 o superior
-- ============================================================================

-- 1) Crear base de datos
CREATE DATABASE IF NOT EXISTS pgina_auth
  DEFAULT CHARACTER SET utf8mb4
  DEFAULT COLLATE utf8mb4_general_ci;

USE pgina_auth;

-- 2) Crear usuario remoto especial para sincronización
-- IMPORTANTE: Reemplaza 'IP_DEL_LABORATORIO' con la IP real o rango CIDR
CREATE USER IF NOT EXISTS 'sincro_user'@'%' 
  IDENTIFIED WITH mysql_native_password BY 'SyncroPassword2026!';

-- Otorgar permisos remotos al usuario de sincronización
GRANT SELECT, INSERT, UPDATE, DELETE ON pgina_auth.* TO 'sincro_user'@'%';
FLUSH PRIVILEGES;

-- ============================================================================
-- TABLA DE USUARIOS (Mirror del local)
-- ============================================================================
CREATE TABLE IF NOT EXISTS users (
  user_id INT AUTO_INCREMENT PRIMARY KEY,
  user_name VARCHAR(100) NOT NULL UNIQUE,
  password VARCHAR(255) NOT NULL,
  hash_method VARCHAR(20) NOT NULL,
  email VARCHAR(255) NULL UNIQUE,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  sincronizado TINYINT(1) DEFAULT 1,
  -- Metadatos de sincronización
  remote_sync_timestamp TIMESTAMP NULL,
  INDEX idx_user_name (user_name),
  INDEX idx_sincronizado (sincronizado)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ============================================================================
-- TABLA DE AUTENTICACIÓN (Mirror del local)
-- ============================================================================
CREATE TABLE IF NOT EXISTS auth (
  id CHAR(36) NOT NULL PRIMARY KEY,
  username VARCHAR(100) NOT NULL UNIQUE,
  email VARCHAR(255) DEFAULT NULL UNIQUE,
  password_hash VARCHAR(255) NOT NULL,
  full_name VARCHAR(255) NOT NULL,
  is_admin TINYINT(1) NOT NULL DEFAULT 0,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  sincronizado TINYINT(1) DEFAULT 1,
  remote_sync_timestamp TIMESTAMP NULL,
  INDEX idx_username (username),
  INDEX idx_sincronizado (sincronizado)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ============================================================================
-- TABLA DE LOGS DE ACCESO (Mirror del local)
-- ============================================================================
CREATE TABLE IF NOT EXISTS access_logs (
  log_id INT AUTO_INCREMENT PRIMARY KEY,
  user_id INT,
  username VARCHAR(100),
  event_type ENUM('login', 'logout', 'failed_login') NOT NULL,
  event_timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  ip_address VARCHAR(45),
  computer_name VARCHAR(100),
  sincronizado TINYINT(1) DEFAULT 1,
  remote_sync_timestamp TIMESTAMP NULL,
  INDEX idx_event_timestamp (event_timestamp),
  INDEX idx_username (username),
  INDEX idx_sincronizado (sincronizado)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ============================================================================
-- TABLA DE EQUIPOS/COMPUTADORAS (Mirror del local)
-- ============================================================================
CREATE TABLE IF NOT EXISTS computers (
  computer_id INT AUTO_INCREMENT PRIMARY KEY,
  computer_name VARCHAR(100) NOT NULL UNIQUE,
  ip_address VARCHAR(45),
  mac_address VARCHAR(17),
  lab_location VARCHAR(100),
  status ENUM('active', 'inactive', 'maintenance') DEFAULT 'active',
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  sincronizado TINYINT(1) DEFAULT 1,
  remote_sync_timestamp TIMESTAMP NULL,
  INDEX idx_computer_name (computer_name),
  INDEX idx_sincronizado (sincronizado)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ============================================================================
-- TABLA DE AUDITORÍA DE SINCRONIZACIÓN
-- ============================================================================
CREATE TABLE IF NOT EXISTS sync_audit (
  audit_id INT AUTO_INCREMENT PRIMARY KEY,
  sync_timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  tabla_origen VARCHAR(100) NOT NULL,
  cantidad_registros INT,
  ip_origen VARCHAR(45),
  estado ENUM('exito', 'error', 'parcial') DEFAULT 'exito',
  detalles TEXT,
  INDEX idx_sync_timestamp (sync_timestamp),
  INDEX idx_tabla_origen (tabla_origen)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ============================================================================
-- VISTAS ÚTILES PARA ESTADÍSTICAS
-- ============================================================================

-- Vista de últimos logins
CREATE OR REPLACE VIEW v_recent_logins AS
SELECT 
  al.log_id,
  al.username,
  al.event_type,
  al.event_timestamp,
  al.computer_name,
  al.ip_address,
  c.lab_location
FROM access_logs al
LEFT JOIN computers c ON al.computer_name = c.computer_name
WHERE al.event_type = 'login'
ORDER BY al.event_timestamp DESC
LIMIT 100;

-- Vista de estadísticas por usuario
CREATE OR REPLACE VIEW v_user_stats AS
SELECT 
  username,
  COUNT(*) as total_logins,
  COUNT(CASE WHEN event_type = 'failed_login' THEN 1 END) as failed_attempts,
  MAX(event_timestamp) as ultimo_acceso
FROM access_logs
GROUP BY username;

-- Vista de equipos activos
CREATE OR REPLACE VIEW v_active_devices AS
SELECT 
  computer_name,
  ip_address,
  lab_location,
  status,
  COUNT(al.log_id) as total_accesos
FROM computers c
LEFT JOIN access_logs al ON c.computer_name = al.computer_name
WHERE c.status = 'active'
GROUP BY c.computer_id;

-- ============================================================================
-- VERIFICACIÓN FINAL
-- ============================================================================
SHOW TABLES;
SHOW GRANTS FOR 'syncro_user'@'%';
