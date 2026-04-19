# GUÍA DE INSTALACIÓN EN AWS
## Crear y Configurar BD en la Nube

**Versión**: 1.0  
**Fecha**: 25 de marzo de 2026  

---

## ÍNDICE

1. [Crear Instancia EC2](#crear-instancia-ec2)
2. [Instalar MySQL 8.0](#instalar-mysql-80)
3. [Configurar Security Group](#configurar-security-group)
4. [Ejecutar Script SQL](#ejecutar-script-sql)
5. [Verificar Instalación](#verificar-instalación)
6. [Costos Estimados](#costos-estimados)

---

## CREAR INSTANCIA EC2

### Paso 1: Ir a AWS Console

```
1. Abrir: https://console.aws.amazon.com
2. Login con credenciales del lab
3. Buscar: EC2 (en services)
4. Hacer clic en "EC2"
```

### Paso 2: Launch Instance

```
EC2 Dashboard
  ↓
Instances (en el menú izquierdo)
  ↓
"Launch Instances" (botón naranja)
```

### Paso 3: Seleccionar Tipo de Instancia

```
Nombre de la instancia:
  pgina-db-prod

AMI (Sistema Operativo):
  ✓ Amazon Linux 2 AMI (HVM)
  o Ubuntu Server 22.04 LTS

Instance Type:
  ✓ t3.micro (Gratis con créditos)
  └─ 1 GB RAM, suficiente para BD pequeña
```

### Paso 4: Key Pair (IMPORTANTE)

```
Key Pair:
  □ Crear nuevo
    Nombre: pgina-key
    Tipo: RSA
    Formato: .pem
    
  ✓ Descargar: pgina-key.pem
    (Guardar en lugar seguro)
```

### Paso 5: Network Settings

```
VPC: 
  ✓ default

Subnet:
  ✓ default

Auto-assign IP:
  ✓ Enable

Security Group:
  □ Crear nuevo
    Nombre: pgina-db-sg
```

### Paso 6: Security Group Rules

```
INBOUND RULES:

1. SSH (para acceso remoto)
   ├─ Type: SSH (22)
   ├─ Protocol: TCP
   ├─ Port: 22
   └─ Source: 0.0.0.0/0 (o tu IP específica)

2. MySQL (para BD)
   ├─ Type: MySQL/Aurora (3306)
   ├─ Protocol: TCP
   ├─ Port: 3306
   └─ Source: IP.DEL.LAB/32 (REEMPLAZAR CO NTUIP)
   
EJEMPLO:
  Si la IP del lab es 203.45.67.89:
  Source: 203.45.67.89/32
  
  Si quieres desde casa también:
  Agregar otra regla con tu IP personal

OUTBOUND RULES:
  ✓ Permitir todo (default)
```

### Paso 7: Storage

```
Root Volume:
  ├─ Type: gp3 (SSD general purpose)
  ├─ Size: 20 GB (suficiente)
  ├─ Delete on Termination: ✓
  └─ Encrypted: No (para lab)
```

### Paso 8: Tags (Opcional pero Recomendado)

```
Key: Name
Value: pgina-db-prod

Key: Project
Value: Sincronizacion

Key: Owner
Value: [Tu Nombre]
```

### Paso 9: Review and Launch

```
Revisar tutto
  ↓
"Launch Instance"
  ↓
✓ Instancia creada!
```

### Paso 10: Copiar Dirección IP

Una vez que la instancia está en estado "running":

```
EC2 Dashboard → Instances
  ↓
Clic en tu instancia (pgina-db-prod)
  ↓
Copiar: Public IPv4 address
Ejemplo: 54.234.123.456
```

---

## INSTALAR MYSQL 8.0

### Paso 1: Conectar por SSH

**En Linux/Mac:**
```bash
chmod 400 pgina-key.pem
ssh -i pgina-key.pem ec2-user@54.234.123.456
```

**En Windows (PowerShell):**
```powershell
Set-ItemProperty -Path pgina-key.pem -Name Attributes -Value ReadOnly
ssh -i pgina-key.pem ec2-user@54.234.123.456
```

O usar PuTTY con la clave convertida.

### Paso 2: Actualizar Sistema

```bash
sudo yum update -y
```

### Paso 3: Instalar MySQL 8.0

**Amazon Linux 2:**
```bash
sudo yum install mysql-server -y
```

**Ubuntu:**
```bash
sudo apt-get update
sudo apt-get install mysql-server -y
```

### Paso 4: Iniciar MySQL

```bash
# Iniciar servicio
sudo systemctl start mysqld

# Que inicie automáticamente cada vez
sudo systemctl enable mysqld

# Verificar que está corriendo
sudo systemctl status mysqld
```

### Paso 5: Conseguir Contraseña Temporal

```bash
# Amazon Linux 2
sudo grep 'temporary password' /var/log/mysqld.log

# Ubuntu
sudo mysql_secure_installation
```

Salida esperada:
```
2026-03-25T10:30:45.123456Z 1 [Note] A temporary password is generated for root@localhost: Ab#34567890
                                                                           ↑
                                                                    COPIAR ESTO
```

### Paso 6: Entrar a MySQL y Cambiar Contraseña

```bash
# Entrar con contraseña temporal
mysql -u root -p
# (Pegar la contraseña temporal)
```

Una vez dentro de MySQL:

```sql
-- Cambiar contraseña de root
ALTER USER 'root'@'localhost' IDENTIFIED BY 'NewRootPassword2026!';
FLUSH PRIVILEGES;

-- O usar la herramienta segura
EXIT;
```

```bash
sudo mysql_secure_installation
```

Responder:
```
Enter password for user root: [la temporal]
Perform Password Validation Plugin setup: y
Please set the password level (0=LOW, 1=MEDIUM, 2=STRONG): 1
Change the password for root?: y
New password: [Tu contraseña segura]
Remove anonymous users?: y
Disable remote login for root?: y
Remove test database?: y
Reload privilege tables?: y
```

### Paso 7: Verificar Instalación

```bash
mysql -u root -p -e "SELECT VERSION();"
# Salida: 8.0.x
```

---

## CONFIGURAR SECURITY GROUP

Desde AWS Console, después de instancia creada:

### En EC2 Dashboard

```
EC2 Dashboard
  ↓
Security Groups (menú izquierdo)
  ↓
Seleccionar: pgina-db-sg
  ↓
Inbound Rules
```

### Agregar Regla para MySQL

```
Clic: Edit inbound rules
  ↓
Add rule
  ├─ Type: MySQL/Aurora
  ├─ Protocol: TCP
  ├─ Port range: 3306
  ├─ Source type: CIDR
  └─ Source: IP.DEL.LAB/32
          Ejemplo: 203.45.67.89/32
  
Clic: Save rules
```

### Verificar Conectividad (Opcional)

Desde tu máquina local:

```bash
# Linux/Mac
telnet 54.234.123.456 3306

# Windows PowerShell
Test-NetConnection -ComputerName 54.234.123.456 -Port 3306
```

Esperado: Conexión exitosa (no timeout)

---

## EJECUTAR SCRIPT SQL

### Paso 1: Descargar Archivo

En tu máquina local:
```bash
wget https://[URL]/02_setup_aws_mysql8.sql
# o copiar manualmente desde el proyecto
```

### Paso 2: Subir a EC2

```bash
scp -i pgina-key.pem 02_setup_aws_mysql8.sql ec2-user@54.234.123.456:~/
```

### Paso 3: Ejecutar en EC2

```bash
ssh -i pgina-key.pem ec2-user@54.234.123.456

# Una vez conectado:
mysql -u root -p < ~/02_setup_aws_mysql8.sql
# (Pegar contraseña de root)
```

### Paso 4: Verificar (en MySQL)

```bash
mysql -u root -p
```

Dentro de MySQL:

```sql
-- Verificar BD creada
SHOW DATABASES;
-- Debe aparecer: pgina_auth

-- Verificar tablas
USE pgina_auth;
SHOW TABLES;
-- Debe aparecer:
-- - users
-- - auth
-- - access_logs
-- - computers
-- - sync_audit

-- Verificar usuario remoto
SELECT user, host FROM mysql.user WHERE user='sincro_user';
-- Debe aparecer: sincro_user | %

-- Verificar permisos
SHOW GRANTS FOR 'sincro_user'@'%';

EXIT;
```

---

## VERIFICAR INSTALACIÓN

### Desde Local (Lab)

#### Paso 1: Instalar Cliente MySQL

```bash
# Si no lo tienes
mysql --version

# Si no está, instalar
sudo apt-get install mysql-client  # Linux
brew install mysql-client           # Mac
# Windows: ya tienes con MySQL 5.7 instalado
```

#### Paso 2: Conectar a AWS

```bash
mysql -h 54.234.123.456 -u sincro_user -p pgina_auth

# Cuando pida password:
SyncroPassword2026!

# Si ve el prompt mysql>, conexión exitosa
```

#### Paso 3: Ver BD Remota

```sql
USE pgina_auth;
SHOW TABLES;
SELECT COUNT(*) FROM users;
EXIT;
```

### Desde AWS EC2

Conectar por SSH:

```bash
ssh -i pgina-key.pem ec2-user@54.234.123.456

mysql -u root -p

USE pgina_auth;
SHOW GRANTS FOR 'sincro_user'@'%';
SHOW VARIABLES LIKE 'port';
EXIT;

exit  # Salir de SSH
```

---

## ENDPOINTS DE AWS

### Para el Script Python

Una vez que tengas la instancia, necesitas el **endpoint**:

```
Tipo 1: IP Pública (para conexiones externas)
  Ejemplo: 54.234.123.456
  Usar en: connect desde lab

Tipo 2: DNS Name
  Ejemplo: ec2-54-234-123-456.compute-1.amazonaws.com
  Usar en: config.json o .env
```

### En config.json

```json
{
  "bd_remota": {
    "host": "54.234.123.456",  // o el DNS name
    "usuario": "sincro_user",
    "contraseña": "SyncroPassword2026!",
    "base_datos": "pgina_auth"
  }
}
```

---

## COSTOS ESTIMADOS

### Por Mes (con créditos de $50)

| Servicio | Costo | Notas |
|----------|-------|-------|
| EC2 t3.micro | $7.00 | 730 horas/mes (On-Demand) |
| Data Transfer Out | $2.50 | ~25 GB/mes |
| Otros | $0.50 | Impuestos, redondeos |
| **SUBTOTAL** | **~$10/mes** | |
| **CRÉDITOS AWS** | **-$50** | Duran 5 meses |

### Ahorro con Instancia Reservada

Si quieres ahorrar, usa:
```
EC2 t3.micro Reserved (1 año)
Aproximadamente $50-60 USD/año
```

Pero para este proyecto, los créditos son suficientes.

---

## CHECKLIST DE IMPLEMENTACIÓN

### ✓ Preparación
- [ ] Crear cuenta AWS con lab account
- [ ] Descargar pgina-key.pem
- [ ] Copiar región (us-east-1, etc.)

### ✓ Instancia EC2
- [ ] EC2 creada y corriendo
- [ ] Security Group: SSH abierto
- [ ] Security Group: MySQL 3306 desde lab
- [ ] IP Pública obtenida

### ✓ MySQL 8.0
- [ ] SSH: Conectado a EC2
- [ ] MySQL: Instalado y corriendo
- [ ] Contraseña root: Cambiada
- [ ] Contraseña temporal: Eliminada

### ✓ BD Pgina
- [ ] Script 02 ejecutado
- [ ] BD pgina_auth: Creada
- [ ] Tablas: Creadas
- [ ] Usuario sincro_user: Creado
- [ ] Permisos: Asignados

### ✓ Conectividad
- [ ] Conectar desde lab: Exitoso
- [ ] MySQL 8.0: Accesible
- [ ] Version check: 8.0.x

### ✓ Listo
- [ ] Copiar endpoint a config.json
- [ ] Script Python: Prueba
- [ ] Logs: Verificar sincronización

---

## SOLUCIÓN DE PROBLEMAS

### "Connection refused" desde Lab

```bash
# Verificar Security Group
# EC2 → Security Groups → pgina-db-sg
# Inbound: Port 3306 desde IP del lab

# Verificar MySQL escuchando en 0.0.0.0
mysql -u root -p -e "SHOW VARIABLES LIKE 'bind_address';"
# Debe ser: * (todas las interfaces)

# Si dice 127.0.0.1, editar:
sudo nano /etc/mysql/mysql.conf.d/mysqld.cnf
# Cambiar: bind-address = 0.0.0.0
sudo systemctl restart mysqld
```

### "too many connections"

```sql
-- Aumentar connections
SET GLOBAL max_connections = 200;

-- Ver conexiones activas
SHOW PROCESSLIST;
```

### "Out of Disk Space"

```bash
# Aumentar volumen en AWS Console
# EBS → Volumes → Modify Volume

# Dentro de EC2:
lsblk
sudo growpart /dev/nvme0n1 1
sudo resize2fs /dev/nvme0n1p1
```

---

## REFERENCIAS

- **AWS EC2**: https://docs.aws.amazon.com/ec2/
- **MySQL 8.0**: https://dev.mysql.com/doc/refman/8.0/
- **Security Groups**: https://docs.aws.amazon.com/vpc/latest/userguide/VPC_SecurityGroups.html

---

**Documento completado**: 25 de marzo de 2026
