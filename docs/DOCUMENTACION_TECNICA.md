# DOCUMENTACIÓN TÉCNICA: SISTEMA DE SINCRONIZACIÓN PGINA

**Versión**: 1.0  
**Fecha**: 25 de marzo de 2026  
**Autor**: Equipo de Desarrollo  
**Estado**: Producción

---

## TABLA DE CONTENIDOS

1. [Introducción](#introducción)
2. [Arquitectura del Sistema](#arquitectura-del-sistema)
3. [Guía de Instalación](#guía-de-instalación)
4. [Configuración](#configuración)
5. [Manual de Operación](#manual-de-operación)
6. [Manejo de Fallos de Red](#manejo-de-fallos-de-red)
7. [Seguridad](#seguridad)
8. [Troubleshooting](#troubleshooting)
9. [Referencias](#referencias)

---

## INTRODUCCIÓN

### Objetivo

Sincronizar automáticamente una base de datos MySQL 5.7 local (laboratorio) con una base de datos MySQL 8.0+ en la nube (AWS) para permitir que el administrador consulte estadísticas de acceso desde cualquier lugar sin necesidad de estar en el laboratorio.

### Problema Resuelto

- **Internet Intermitente**: Si la conexión falla, los datos se guardan localmente
- **Versiones MySQL Incompatibles**: No se usa replicación nativa (que falla con versiones distintas)
- **Automatización**: Se ejecuta cada 5 minutos sin intervención manual
- **Resiliencia**: Reintentos automáticos cuando vuelve internet

### Datos Sincronizados

| Tabla | Descripción | Sensibilidad |
|-------|-------------|--------------|
| `users` | Usuarios locales | Alta |
| `auth` | Autenticación | Alta |
| `access_logs` | Estadísticas de login/logout | Media |
| `computers` | Equipos del laboratorio | Baja |

---

## ARQUITECTURA DEL SISTEMA

### Diagrama de Red

```
┌─────────────────────────┐
│   LABORATORIO (Local)   │
│   ┌────────────────┐    │
│   │  Windows/Linux │    │
│   │  MySQL 5.7     │    │
│   │  BD: pgina_auth│    │
│   │  ┌──────────┐  │    │
│   │  │ Users    │  │    │
│   │  │ Auth     │  │    │
│   │  │ Logs     │  │    │
│   │  │ Computers│  │    │
│   │  └──────────┘  │    │
│   └────────────────┘    │
│          ▲               │
│          │               │
│  [Sincronización cada 5min]
│          │               │
│          ▼               │
│   /opt/pgina/sync/       │
│   sync_pgina.py (Python) │
└─────────────────────────┘
           │
           │ Internet (puede fallar)
           │
           ▼
┌─────────────────────────┐
│   AWS (Nube)            │
│   ┌────────────────┐    │
│   │  EC2 + RDS     │    │
│   │  MySQL 8.0+    │    │
│   │  BD: pgina_auth│    │
│   │  ┌──────────┐  │    │
│   │  │ Users    │  │    │
│   │  │ Auth     │  │    │
│   │  │ Logs     │  │    │
│   │  │ Computers│  │    │
│   │  └──────────┘  │    │
│   └────────────────┘    │
│   (Accesible remotamente)
└─────────────────────────┘
```

### Flujo de Sincronización

```
Inicio Script (cada 5 minutos)
    │
    ├─► Conectar BD Local ✓
    │
    ├─► Intentar Conectar BD Remota
    │
    ├─ SI HAY CONEXIÓN REMOTA:
    │  │
    │  ├─► Para cada tabla (users, auth, computers, access_logs)
    │  │   │
    │  │   ├─► SELECT * WHERE sincronizado = 0
    │  │   │
    │  │   ├─► Para cada registro pendiente
    │  │   │   │
    │  │   │   ├─► INSERT en BD Remota
    │  │   │   │
    │  │   │   ├─► SI INSERT exitoso
    │  │   │   │   └─► UPDATE local: sincronizado = 1
    │  │   │   │
    │  │   │   └─► SI INSERT falla
    │  │   │       └─► Mantener sincronizado = 0
    │  │   │
    │  │   └─► Siguiente registro
    │  │
    │  └─► Siguiente tabla
    │
    ├─ SI NO HAY CONEXIÓN REMOTA:
    │  │
    │  └─► Esperar al próximo ciclo
    │      (Datos permanecen guardados localmente)
    │
    └─► FIN (registros no sincronizados quedan para el próximo ciclo)
```

### Manejo de Estado

Cada registro tiene una columna `sincronizado`:

| Valor | Significado | Acción |
|-------|-------------|--------|
| `0` | Pendiente | Se intentará enviar a AWS |
| `1` | Sincronizado | No se toca |

---

## GUÍA DE INSTALACIÓN

### Fase 1: Preparar BD Local (MySQL 5.7)

#### En Windows o Linux:

```bash
# 1. Descargar MySQL 5.7 (del link que pasó el profesor)
# Link: https://dev.mysql.com/downloads/mysql/5.7.html

# 2. Instalar MySQL 5.7
# Seguir wizard de instalación

# 3. Ejecutar el script de inicialización
mysql -u root -p < 01_setup_local_mysql57.sql

# Cuando pida contraseña, ponerla
```

#### Script SQL Ejecutado

El archivo `01_setup_local_mysql57.sql` hace:

- ✓ Crea BD `pgina_auth`
- ✓ Crea usuario `pgina` (local)
- ✓ **Agrega columna `sincronizado`** a todas las tablas
- ✓ Crea tabla `sync_control` para auditoría
- ✓ Crea índices para optimizar búsquedas

---

### Fase 2: Preparar BD Remota (AWS)

#### Paso 1: Crear Instancia EC2 en AWS

```
1. Ir a AWS Console → EC2
2. Launch Instance → Amazon Linux 2 (o Ubuntu)
3. Instance Type: t3.micro (gratis con créditos)
4. Security Group: Crear nuevo
   - Inbound: Puerto 3306, Source: IP.DEL.LAB/32
   - Outbound: Permitir todo
5. Crear key pair (guardar .pem)
6. Launch
```

#### Paso 2: Conectar e Instalar MySQL 8.0

```bash
# Conectar a la instancia EC2
ssh -i "tu_key.pem" ec2-user@tu.ec2.public.ip

# Actualizar sistema
sudo yum update -y

# Instalar MySQL 8.0
sudo yum install mysql-server -y

# Iniciar servicio
sudo systemctl start mysqld
sudo systemctl enable mysqld

# Obtener contraseña temporal
sudo grep 'temporary password' /var/log/mysqld.log

# Entrar a MySQL
mysql -u root -p
# (pegar contraseña temporal)

# Cambiar contraseña
ALTER USER 'root'@'localhost' IDENTIFIED BY 'NewRootPassword2026!';
FLUSH PRIVILEGES;
EXIT;
```

#### Paso 3: Ejecutar Script SQL Remoto

```bash
# Copiar archivo SQL a EC2
scp -i "tu_key.pem" 02_setup_aws_mysql8.sql ec2-user@tu.ec2.public.ip:~/

# Conectar y ejecutar
ssh -i "tu_key.pem" ec2-user@tu.ec2.public.ip
mysql -u root -p < ~/02_setup_aws_mysql8.sql
```

**Importante**: En `02_setup_aws_mysql8.sql`, reemplazar:
- `pgina-db-aws.c1234567890.us-east-1.rds.amazonaws.com` → Tu endpoint AWS real
- `SyncroPassword2026!` → Contraseña segura real

---

### Fase 3: Instalar Script de Sincronización

#### En Linux (Recomendado)

```bash
# 1. Crear directorio
sudo mkdir -p /opt/pgina/sync
sudo mkdir -p /var/log/pgina

# 2. Copiar script
sudo cp scripts/sync_pgina.py /opt/pgina/sync/
sudo chmod +x /opt/pgina/sync/sync_pgina.py

# 3. Instalar dependencias
sudo pip3 install mysql-connector-python

# 4. Crear log
sudo touch /var/log/pgina_sync.log
sudo chmod 666 /var/log/pgina_sync.log

# 5. Agregar a crontab (ejecutar cada 5 minutos)
sudo crontab -e
# Pegar: */5 * * * * /usr/bin/python3 /opt/pgina/sync/sync_pgina.py >> /var/log/pgina_sync.log 2>&1

# 6. Verificar
sudo crontab -l
sudo systemctl restart cron
```

#### En Windows

```batch
# 1. Crear directorio
mkdir C:\pgina\sync
mkdir C:\pgina\logs

# 2. Copiar script
copy scripts\sync_pgina.py C:\pgina\sync\

# 3. Instalar Python (si no está)
# Descargar: https://www.python.org/downloads/
# Seleccionar: "Add Python to PATH"

# 4. Instalar dependencia
pip install mysql-connector-python

# 5. Crear tarea en Task Scheduler
# Ejecutar como Administrador:
scripts\setup_task_scheduler_windows.bat
```

---

## CONFIGURACIÓN

### Archivo config.json

```json
{
  "bd_local": {
    "host": "127.0.0.1",
    "usuario": "pgina",
    "contraseña": "pgina",
    "base_datos": "pgina_auth"
  },
  "bd_remota": {
    "host": "pgina-db-aws.c1234567890.us-east-1.rds.amazonaws.com",
    "usuario": "sincro_user",
    "contraseña": "SyncroPassword2026!",
    "base_datos": "pgina_auth"
  },
  "sincronizacion": {
    "intervalo_minutos": 5
  }
}
```

### Variables de Entorno (Alternativa Segura)

```bash
# En Linux, agregar a ~/.bashrc o ~/.bash_profile:

export DB_LOCAL_HOST=127.0.0.1
export DB_LOCAL_USER=pgina
export DB_LOCAL_PASS=pgina
export DB_REMOTE_HOST=pgina-db-aws.c1234567890.us-east-1.rds.amazonaws.com
export DB_REMOTE_USER=sincro_user
export DB_REMOTE_PASS=SyncroPassword2026!
```

---

## MANUAL DE OPERACIÓN

### Ejecutar Sincronización Manualmente

```bash
# En Linux
python3 /opt/pgina/sync/sync_pgina.py

# En Windows
python C:\pgina\sync\sync_pgina.py
```

### Ver Logs

```bash
# En Linux
tail -f /var/log/pgina_sync.log

# Ver últimas 100 líneas
tail -100 /var/log/pgina_sync.log

# Buscar errores
grep "ERROR" /var/log/pgina_sync.log

# En Windows
type C:\pgina\logs\pgina_sync.log
```

### Registros Pendientes

```bash
# Ver cuántos registros están pendientes
mysql -u pgina -p pgina_auth -e "SELECT tabla, COUNT(*) FROM sync_control WHERE estado='pendiente' GROUP BY tabla;"

# Ver específicamente en tabla
mysql -u pgina -p pgina_auth -e "SELECT COUNT(*) FROM users WHERE sincronizado=0;"
```

### Forzar Reset (Borrar Flag de Sincronización)

```bash
# SOLO si necesitas resincronizar TODO
mysql -u pgina -p pgina_auth -e "UPDATE users SET sincronizado=0 WHERE 1=1;"
```

---

## MANEJO DE FALLOS DE RED

### Escenario 1: Internet Cae Durante Sincronización

**Lo que pasa:**

```
[17:35] Script intenta conectar a AWS → FALLA
[17:35] Los datos siguen en BD local con sincronizado=0
[17:40] Script se ejecuta nuevamente → vuelve a intentar
[17:45] Si internet se recupera → sincroniza todo sin perder datos
```

**Garantía**: ✓ **CERO pérdida de datos**

### Escenario 2: BD Remota No Disponible

**Síntomas:**
- Log muestra: "⚠ No hay conexión a BD remota"
- Registros se mantienen locales

**Solución:**
```bash
# 1. Verificar BD remota
mysql -h pgina-db-aws.c1234567890.us-east-1.rds.amazonaws.com -u sincro_user -p

# 2. Verificar Security Group en AWS
# -> EC2 → Security Groups → Inbound Rules
# -> Verificar que puerto 3306 esté abierto

# 3. Verificar conectividad IP
ping tu.aws.ip
telnet tu.aws.ip 3306
```

### Escenario 3: Registro Duplicado en AWS

**Prevención:**
- Script usa `INSERT IGNORE`
- No genera duplicados por reintentos

**Si ya hay duplicados:**
```bash
# Limpiar tabla remota (CUIDADO)
mysql -h aws.endpoint -u sincro_user -p pgina_auth -e "DELETE FROM users WHERE user_id NOT IN (SELECT MAX(user_id) FROM users GROUP BY user_name);"
```

### Monitoreo de Sincronización Fallida

```bash
# Script que muestra qué está pendiente
mysql -u pgina -p pgina_auth << EOF
SELECT 'USUARIOS' as tabla, COUNT(*) as pendientes FROM users WHERE sincronizado=0
UNION ALL
SELECT 'AUTH' as tabla, COUNT(*) as pendientes FROM auth WHERE sincronizado=0
UNION ALL
SELECT 'LOGS' as tabla, COUNT(*) as pendientes FROM access_logs WHERE sincronizado=0
UNION ALL
SELECT 'EQUIPOS' as tabla, COUNT(*) as pendientes FROM computers WHERE sincronizado=0;
EOF
```

---

## SEGURIDAD

### 1. AWS Security Group

**Configuración recomendada:**

```
Inbound Rules:
- Type: MySQL/Aurora (3306)
- Protocol: TCP
- Port: 3306
- Source: IP.DEL.LABORATORIO/32
  Ejemplo: 203.45.67.89/32
          
Outbound Rules:
- Allow all (default)
```

**⚠️ CRÍTICO**: NO permitir `0.0.0.0/0` en puerto 3306

### 2. Credenciales

**Nunca guardar contraseñas en código:**

```python
# ❌ MALO
DB_PASS = "SyncroPassword2026!"

# ✓ BUENO
import os
DB_PASS = os.environ.get('DB_REMOTE_PASS')
```

**Guardar en .env:**

```bash
# .env file
DB_LOCAL_HOST=127.0.0.1
DB_LOCAL_USER=pgina
DB_LOCAL_PASS=pgina
DB_REMOTE_HOST=aws.endpoint
DB_REMOTE_USER=sincro_user
DB_REMOTE_PASS=StrongPassword!2026
```

### 3. SSL/TLS para Conexión Remota

```bash
# En MySQL 8.0, requerir SSL
ALTER USER 'sincro_user'@'%' REQUIRE SSL;
FLUSH PRIVILEGES;
```

### 4. Copias de Seguridad

```bash
# BD Local (cada noche a las 2 AM)
# Agregar al cron:
0 2 * * * mysqldump -u pgina -p pgina_auth > /backups/pgina_local_$(date +\%Y\%m\%d).sql

# BD Remota (en AWS, usar RDS backups automatizadas)
# -> RDS Console → Automated backups (7 días default)
```

---

## TROUBLESHOOTING

### Problema: "ERROR conectando a BD local"

```
Solución:
1. ¿Está MySQL local corriendo?
   Windows: Services (mysql80)
   Linux: sudo systemctl status mysql
   
2. ¿Credenciales correctas?
   mysql -u pgina -p pgina_auth
   
3. ¿Puerto 3306 abierto?
   Linux: sudo netstat -tlnp | grep 3306
```

### Problema: "No hay conexión a BD remota"

```
Solución:
1. ¿Endpoint AWS es correcto?
   mysql -h pgina-db-aws.xxx -u sincro_user -p
   
2. ¿Security Group permite conexión?
   AWS Console → EC2 → Security Groups
   
3. ¿IP del laboratorio está en whitelist?
   Verificar Inbound Rules
```

### Problema: "Script no se ejecuta automáticamente (Linux)"

```
Solución:
1. ¿Crontab está activo?
   sudo systemctl status cron
   
2. ¿Trabajo de cron existe?
   sudo crontab -l
   
3. ¿Python está en el PATH?
   which python3
   /usr/bin/which python3
   
4. ¿Log tiene permisos?
   ls -la /var/log/pgina_sync.log
   sudo chmod 666 /var/log/pgina_sync.log
```

### Problema: "Task Scheduler no ejecuta (Windows)"

```
Solución:
1. Abrir Task Scheduler
   Win+R → taskschd.msc
   
2. Buscar: Pgina_Sincronizacion
   
3. Ver "Last Run Result" (debe ser 0)
   
4. Ejecutar manualmente:
   Click derecho → Run
   
5. Ver log:
   type C:\pgina\logs\pgina_sync.log
```

### Problema: "INSERT en AWS falla (duplicados)"

```
Solución:
Script usa INSERT IGNORE, pero si hay conflictos:

1. Ver qué está duplicado:
   SELECT user_id, user_name, COUNT(*) FROM auth GROUP BY user_name HAVING COUNT(*) > 1;
   
2. Limpiar (CUIDADO):
   DELETE a1 FROM auth a1, auth a2 
   WHERE a1.user_id > a2.user_id AND a1.user_name = a2.user_name;
   
3. Reiniciar sincronización:
   UPDATE users SET sincronizado=0 WHERE sincronizado=1;
```

---

## REFERENCIAS

### Documentos Incluidos

```
├── sql/
│   ├── 01_setup_local_mysql57.sql      (BD local)
│   └── 02_setup_aws_mysql8.sql         (BD remota)
│
├── scripts/
│   ├── sync_pgina.py                   (Script principal Python)
│   ├── setup_cron_linux.sh             (Automatización Linux)
│   └── setup_task_scheduler_windows.bat (Automatización Windows)
│
├── config/
│   └── config.json                     (Configuración centralizada)
│
└── docs/
    └── DOCUMENTACION_TECNICA.md        (Este archivo)
```

### Enlaces Útiles

- **MySQL 5.7**: https://dev.mysql.com/doc/refman/5.7/en/
- **MySQL 8.0**: https://dev.mysql.com/doc/refman/8.0/en/
- **AWS RDS**: https://aws.amazon.com/rds/mysql/
- **Python mysql-connector**: https://dev.mysql.com/doc/connector-python/en/

### Soportes

- 📧 **Contactar soporte**: [tu_email@laboratorio.edu]
- 📋 **Reportar bugs**: Ver issue tracker del proyecto
- 💾 **Backups**: Verificar `/backups/` o AWS RDS Console

---

**Documento generado: 25 de marzo de 2026**  
**Última actualización**: 2026-03-25  
**Estado**: APROBADO PARA PRODUCCIÓN
