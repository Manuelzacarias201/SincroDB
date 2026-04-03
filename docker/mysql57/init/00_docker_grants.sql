-- Ajustes para ejecución en contenedor Docker:
-- Permite que el usuario pgina pueda entrar desde el host hacia el contenedor.

USE pgina_auth;

CREATE USER IF NOT EXISTS 'pgina'@'%' IDENTIFIED BY 'pgina';
GRANT SELECT, INSERT, UPDATE, DELETE, CREATE, ALTER, INDEX ON pgina_auth.* TO 'pgina'@'%';
FLUSH PRIVILEGES;
