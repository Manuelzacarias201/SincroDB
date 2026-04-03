# SISTEMA DE SINCRONIZACIÓN PGINA
## Base de Datos Local → AWS (Automático con Resiliencia a Fallos de Red)

**Versión**: 1.0  
**Fecha**: 25 de marzo de 2026  
**Status**: ✓ Listo para Producción

---

## ⚡ INICIO RÁPIDO (5 minutos)

### 1️⃣ BD Local (MySQL 5.7 en Docker)

```bash
bash scripts/start_local_mysql57_docker.sh
```

El contenedor crea automáticamente la BD local ejecutando `sql/01_setup_local_mysql57.sql`.

### 2️⃣ BD Remota (AWS MySQL 8.0+)

```bash
# Conectar a tu EC2 AWS y ejecutar:
mysql -u root -p < sql/02_setup_aws_mysql8.sql
```

### 3️⃣ Instalar Script (Linux)

```bash
sudo mkdir -p /opt/pgina/sync
sudo cp scripts/sync_pgina.py /opt/pgina/sync/
sudo chmod +x /opt/pgina/sync/sync_pgina.py
pip3 install mysql-connector-python
sudo crontab -e  # Agregar: */5 * * * * /usr/bin/python3 /opt/pgina/sync/sync_pgina.py >> /var/log/pgina_sync.log 2>&1
```

### 4️⃣ Instalar Script (Windows)

```batch
mkdir C:\pgina\sync C:\pgina\logs
copy scripts\sync_pgina.py C:\pgina\sync\
pip install mysql-connector-python
# Ejecutar como Admin:
scripts\setup_task_scheduler_windows.bat
```

### 5️⃣ Probar

```bash
# Ejecutar manualmente (Linux)
python3 /opt/pgina/sync/sync_pgina.py

# O en Windows
python C:\pgina\sync\sync_pgina.py

# Ver resultado en log
tail -50 /var/log/pgina_sync.log

# Validar MySQL local 5.7 (Docker)
mysql -h 127.0.0.1 -P 3307 -u pgina -ppgina -e "SELECT VERSION();" pgina_auth
```

---

## 📋 CONTENIDO DEL PROYECTO

```
sistema_sincronizacion/
├── sql/
│   ├── 01_setup_local_mysql57.sql      ← Script para BD local
│   └── 02_setup_aws_mysql8.sql         ← Script para BD AWS
│
├── scripts/
│   ├── sync_pgina.py                   ← Script principal (CORE)
│   ├── start_local_mysql57_docker.sh   ← Levanta MySQL 5.7 local en Docker
│   ├── stop_local_mysql57_docker.sh    ← Detiene contenedor local
│   ├── reset_local_mysql57_docker.sh   ← Reinicia datos del contenedor
│   ├── setup_cron_linux.sh             ← Automatización Linux
│   └── setup_task_scheduler_windows.bat ← Automatización Windows
│
├── docker/
│   ├── docker-compose.mysql57.yml      ← Stack local MySQL 5.7
│   └── mysql57/init/00_docker_grants.sql ← Permisos Docker
│
├── config/
│   └── config.json                     ← Configuración centralizada
│
├── docs/
│   └── DOCUMENTACION_TECNICA.md        ← Guía completa (100+ págs)
│
└── README.md                           ← Este archivo
```

---

## 🎯 ¿QUÉ HACE EL SISTEMA?

### Problema Original
- BD local (MySQL 5.7) en laboratorio
- Jefe quiere ver estadísticas desde casa
- Internet puede fallar en cualquier momento
- No se puede usar replicación nativa (versiones distintas)

### Solución Implementada

1. **Copia automática cada 5 minutos**
   ```
   BD Local (MySQL 5.7) → AWS (MySQL 8.0+)
   ```

2. **Si internet falla:**
   - Datos se guardan localmente
   - Se sincronizan cuando vuelve conexión
   - ✓ CERO pérdida de datos

3. **Marca de sincronización**
   - Cada tabla tiene columna `sincronizado` (0=pendiente, 1=sincronizado)
   - Script solo copia registros con `sincronizado=0`
   - Después marca como `sincronizado=1`

4. **Ejecución automática**
   - Linux: Cron job cada 5 minutos
   - Windows: Task Scheduler cada 5 minutos
   - Sin intervención manual

---

## 🔄 FLUJO DE SINCRONIZACIÓN

```
CADA 5 MINUTOS (automático)
    ↓
[Script inicia]
    ↓
¿BD Local disponible? → SI → Continuar
                      ↘ NO → Abortar, reintentar en 5 min
    ↓
¿BD AWS disponible?    → SI → Proceder a sincronizar
                      ↘ NO → Esperar al próximo ciclo
    ↓
FOR EACH tabla (users, auth, access_logs, computers)
    ↓
    SELECT * WHERE sincronizado = 0
    ↓
    FOR EACH registro
        ↓
        INSERT en AWS
        ↓
        SI exitoso → UPDATE local: sincronizado = 1
        SI falla   → Dejar sincronizado = 0 (reintento próximo ciclo)
    ↓
[Log generado]
    ↓
[Esperar 5 minutos, repetir]
```

---

## 📊 TABLAS SINCRONIZADAS

| Tabla | Descripción | Registros Típicos |
|-------|-------------|------------------|
| `users` | Usuarios del sistema | ~100-500 |
| `auth` | Autenticación | ~100-500 |
| `access_logs` | Logins/logouts | Miles/día |
| `computers` | Equipos laboratorio | ~10-50 |

---

## 🔐 SEGURIDAD

### Credenciales

```
BD Local Docker: 127.0.0.1:3307, usuario=pgina, contraseña=pgina
BD AWS:    usuario=syncro_user, contraseña=SyncroPassword2026!
```

### AWS Security Group (CRÍTICO)

Permitir puerto 3306 SOLO desde:
```
Protocol: TCP
Port: 3306
Source: IP.DEL.LABORATORIO/32
```

**❌ NUNCA**: `0.0.0.0/0` en puerto 3306

### Recomendaciones

- ✓ Cambiar contraseñas default
- ✓ Usar variables de entorno (no en código)
- ✓ Implementar SSL/TLS en MySQL 8.0+
- ✓ Hacer backups automáticos

---

## 🚨 MANEJO DE FALLOS

### Escenario: Internet Cae

```
[17:35] ⚠ Connection timeout a AWS
        → Registros quedan con sincronizado=0
[17:40] Script se ejecuta de nuevo
        → Intenta conectar... aún falla
[17:45] Internet vuelve ✓
[17:50] Script ejecuta → TODO SE SINCRONIZA
        → Cero pérdida de datos

✓ GARANTIZADO
```

### Escenario: BD AWS No Responde

```
[Script intenta conectar a AWS]
└─ TIMEOUT → No conecta
└─ Registros se mantienen locales
└─ Script espera siguiente ciclo (5 min)
└─ Cuando AWS vuelva, todo se sincroniza

✓ SIN PÉRDIDA
```

### Escenario: Duplicados en AWS

```
Script usa INSERT IGNORE
└─ Si hay duplicado → Se ignora
└─ No hay error
└─ Sincronización avanza

✓ SIN BLOQUEOS
```

---

## 📈 MONITOREO

### Ver Estado de Sincronización

```bash
# Linux
tail -f /var/log/pgina_sync.log

# Windows
type C:\pgina\logs\pgina_sync.log

# Registros pendientes
mysql -u pgina -p pgina_auth -e \
  "SELECT COUNT(*) FROM users WHERE sincronizado=0;"
```

### Logs Típicos

```
2026-03-25 17:35:00 - INFO - Iniciando ciclo de sincronización
2026-03-25 17:35:01 - INFO - ✓ Conexión exitosa a BD local
2026-03-25 17:35:02 - INFO - ✓ Conexión exitosa a BD remota
2026-03-25 17:35:03 - INFO - Sincronizando tabla: users
2026-03-25 17:35:03 - INFO - → 5 registros pendientes
2026-03-25 17:35:04 - INFO - ✓ Tabla 'users': 5 exitosos, 0 fallidos
...
2026-03-25 17:35:10 - INFO - ✓ SINCRONIZACIÓN COMPLETADA EXITOSAMENTE
```

---

## 🐛 TROUBLESHOOTING RÁPIDO

| Problema | Verificación | Solución |
|----------|--------------|----------|
| Script no se ejecuta | `crontab -l` | Ver setup_cron_linux.sh |
| BD local no conecta | `mysql -u pgina -p pgina_auth` | Verificar MySQL está corriendo |
| BD AWS no conecta | `telnet aws.endpoint 3306` | Verificar Security Group |
| Registros no se sincronizan | `tail -30 /var/log/pgina_sync.log` | Ver error específico |
| Duplicados en AWS | Ver script | INSERT IGNORE lo previene |

---

## 📚 DOCUMENTACIÓN COMPLETA

Para detalles profundos, ver: **`docs/DOCUMENTACION_TECNICA.md`**

Para operación local con MySQL 5.7 en contenedor: **`docs/GUIA_DOCKER_LOCAL.md`**

Incluye:
- ✓ Instalación paso a paso (40 págs)
- ✓ Arquitectura y diagramas (15 págs)
- ✓ Manejo de fallos de red (10 págs)
- ✓ Seguridad AWS (8 págs)
- ✓ Troubleshooting completo (10 págs)
- ✓ Referencias y respaldo

---

## ✅ CHECKLIST DE IMPLEMENTACIÓN

- [ ] Descargar MySQL 5.7 (link del profesor)
- [ ] Ejecutar `01_setup_local_mysql57.sql`
- [ ] Crear instancia AWS EC2
- [ ] Instalar MySQL 8.0 en AWS
- [ ] Ejecutar `02_setup_aws_mysql8.sql`
- [ ] Editar config con IP de AWS
- [ ] Instalar Python 3 + mysql-connector
- [ ] Instalar script (Linux o Windows)
- [ ] Probar ejecución manual
- [ ] Verificar logs
- [ ] Programar automatización (cron/Task Scheduler)
- [ ] Monitoreo: Ver logs cada día
- [ ] Backup: BD local cada noche
- [ ] Documentación: Entregar a profesor

---

## 📞 SOPORTE Y MANTENIMIENTO

### Diario
- Revisar log (`tail -10 /var/log/pgina_sync.log`)
- Registros pendientes: 0 después de cada ciclo

### Semanal
- Contar sincronizaciones: `grep "COMPLETADA" /var/log/pgina_sync.log | wc -l`
- Backups: Verificar que se crean

### Mensual
- Limpiar logs antiguos
- Revisar estadísticas en AWS
- Actualizar contraseñas si es necesario

---

## 📄 LICENCIA Y AUTOR

**Creado**: 25 de marzo de 2026  
**Propósito**: Educativo - Proyecto de Sincronización de BD  
**Mantener actualizado**: SÍ  

---

**¡Listo para usar!** 🚀
