-- ============================================================================
-- SCRIPT DE CONFIGURACIÓN - SERVIDOR LOCAL (MySQL 5.7)
-- ============================================================================
-- Propósito: Crear la base de datos local con tablas de sincronización
-- Nota: Este script es para MySQL 5.7 (versión antigua del laboratorio)
-- ============================================================================

-- 1) Crear base dedicada
CREATE DATABASE IF NOT EXISTS pgina_auth
  DEFAULT CHARACTER SET utf8mb4
  DEFAULT COLLATE utf8mb4_general_ci;

USE pgina_auth;

-- 2) Crear usuario de aplicación (solo local)
CREATE USER IF NOT EXISTS 'pgina'@'127.0.0.1' IDENTIFIED BY 'pgina';
CREATE USER IF NOT EXISTS 'pgina'@'localhost' IDENTIFIED BY 'pgina';

-- 3) Dar permisos necesarios
GRANT SELECT, INSERT, UPDATE, DELETE, CREATE, ALTER, INDEX ON pgina_auth.* TO 'pgina'@'127.0.0.1';
GRANT SELECT, INSERT, UPDATE, DELETE, CREATE, ALTER, INDEX ON pgina_auth.* TO 'pgina'@'localhost';
FLUSH PRIVILEGES;

-- ============================================================================
-- TABLA DE USUARIOS
-- ============================================================================
CREATE TABLE IF NOT EXISTS users (
  user_id INT AUTO_INCREMENT PRIMARY KEY,
  user_name VARCHAR(100) NOT NULL UNIQUE,
  password VARCHAR(255) NOT NULL,
  hash_method VARCHAR(20) NOT NULL,
  email VARCHAR(255) NULL UNIQUE,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  -- COLUMNA DE SINCRONIZACIÓN (Importante para el sync)
  sincronizado TINYINT(1) DEFAULT 0 COMMENT '0=pendiente, 1=sincronizado',
  INDEX idx_sincronizado (sincronizado)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ============================================================================
-- TABLA DE AUTENTICACIÓN (alternativa/complementaria)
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
  -- COLUMNA DE SINCRONIZACIÓN
  sincronizado TINYINT(1) DEFAULT 0 COMMENT '0=pendiente, 1=sincronizado',
  INDEX idx_sincronizado (sincronizado)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ============================================================================
-- TABLA DE LOGS DE ACCESO (Estadísticas de Login/Logout)
-- ============================================================================
CREATE TABLE IF NOT EXISTS access_logs (
  log_id INT AUTO_INCREMENT PRIMARY KEY,
  user_id INT NOT NULL,
  username VARCHAR(100),
  event_type ENUM('login', 'logout', 'failed_login') NOT NULL,
  event_timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  ip_address VARCHAR(45),
  computer_name VARCHAR(100),
  -- COLUMNA DE SINCRONIZACIÓN
  sincronizado TINYINT(1) DEFAULT 0 COMMENT '0=pendiente, 1=sincronizado',
  FOREIGN KEY (user_id) REFERENCES users(user_id),
  INDEX idx_sincronizado (sincronizado),
  INDEX idx_event_timestamp (event_timestamp)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ============================================================================
-- TABLA DE EQUIPOS/COMPUTADORAS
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
  -- COLUMNA DE SINCRONIZACIÓN
  sincronizado TINYINT(1) DEFAULT 0 COMMENT '0=pendiente, 1=sincronizado',
  INDEX idx_sincronizado (sincronizado)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ============================================================================
-- TABLA DE CONTROL DE SINCRONIZACIÓN (Auditoría)
-- ============================================================================
CREATE TABLE IF NOT EXISTS sync_control (
  sync_id INT AUTO_INCREMENT PRIMARY KEY,
  tabla_origen VARCHAR(100) NOT NULL,
  registro_id VARCHAR(50) NOT NULL,
  fecha_sync_local TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  fecha_sync_remota DATETIME,
  estado ENUM('pendiente', 'enviado', 'confirmado', 'error') DEFAULT 'pendiente',
  error_message TEXT,
  intentos INT DEFAULT 0,
  INDEX idx_estado (estado),
  INDEX idx_tabla_origen (tabla_origen)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ============================================================================
-- DATOS DE PRUEBA (Opcional)
-- ============================================================================

-- Insertar usuario de prueba en tabla users
INSERT INTO users (user_name, password, hash_method, email)
VALUES ('testuser', SHA1('1234'), 'SHA1', 'testuser@gmail.com');

-- Insertar usuario de prueba en tabla auth
INSERT INTO auth (id, username, email, password_hash, full_name, is_admin)
VALUES (
  UUID(),
  'angel',
  'angel@gmail.com',
  '$2b$10$G.0KpnU3mADPaffHuqH41ezUmfzhjkTDWrUcD0mOjUmfqwsw4pooq',
  'Ángel Admin',
  1
);

-- Insertar equipo de prueba
INSERT INTO computers (computer_name, ip_address, mac_address, lab_location)
VALUES ('PC-Lab-001', '192.168.1.100', '00:11:22:33:44:55', 'Laboratorio A');

-- Insertar log de acceso de prueba
INSERT INTO access_logs (user_id, username, event_type, ip_address, computer_name)
VALUES (1, 'testuser', 'login', '192.168.1.100', 'PC-Lab-001');

-- ============================================================================
-- VERIFICACIÓN FINAL
-- ============================================================================
SHOW TABLES;
SHOW GRANTS FOR 'pgina'@'localhost';
