#!/usr/bin/env bash
################################################################################
# SCRIPT DE INSTALACIÓN RÁPIDA - LINUX
################################################################################
#
# Propósito: Automatizar la instalación del sistema completo en Linux
# 
# Uso: bash install_linux.sh
#
# Requisitos previos:
#   - Docker + Docker Compose plugin (para simular MySQL 5.7 local)
#   - Python 3.7+ instalado
#   - Acceso de sudo
#   - Internet para descargar la imagen mysql:5.7 (primer arranque)
#
# El script hará:
#   1. Crear directorios
#   2. Copiar archivos
#   3. Instalar dependencias Python
#   4. Configurar cron
#   5. Crear logs y permisos
#
################################################################################

set -e  # Salir si hay error

# Colores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Función para imprimir
print_success() {
    echo -e "${GREEN}✓ $1${NC}"
}

print_error() {
    echo -e "${RED}✗ $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠ $1${NC}"
}

print_info() {
    echo -e "${NC}ℹ $1${NC}"
}

print_header() {
    echo ""
    echo "╔════════════════════════════════════════════════════╗"
    echo "║ $1"
    echo "╚════════════════════════════════════════════════════╝"
    echo ""
}

# ============================================================================
# VERIFICACIONES PREVIAS
# ============================================================================

print_header "VERIFICACIONES PREVIAS"

# Verificar sudo
if [[ $EUID -ne 0 ]]; then
   print_error "Este script debe ejecutarse con sudo"
   echo "Intenta: sudo bash install_linux.sh"
   exit 1
fi

print_success "Ejecutando con permisos de administrador"

# Verificar Python 3
if ! command -v python3 &> /dev/null; then
    print_error "Python 3 no está instalado"
    echo "Instala con: sudo apt-get install python3 python3-pip"
    exit 1
fi

PYTHON_VERSION=$(python3 --version | cut -d' ' -f2)
print_success "Python 3 encontrado (versión $PYTHON_VERSION)"

# Verificar MySQL
if ! command -v mysql &> /dev/null; then
    print_warning "Cliente mysql no encontrado."
    print_warning "Se recomienda instalar mysql-client para pruebas locales."
else
    MYSQL_VERSION=$(mysql --version | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1)
    print_success "Cliente mysql encontrado (versión $MYSQL_VERSION)"
fi

# Verificar Docker
if ! command -v docker &> /dev/null; then
    print_error "Docker no está instalado"
    echo "Instala Docker y vuelve a ejecutar este script."
    exit 1
fi

if ! docker compose version &> /dev/null; then
    print_error "Docker Compose plugin no está disponible (docker compose)"
    echo "Instala Docker Compose plugin y vuelve a ejecutar este script."
    exit 1
fi

print_success "Docker y Docker Compose disponibles"

# ============================================================================
# CREAR ESTRUCTURA DE DIRECTORIOS
# ============================================================================

print_header "CREANDO DIRECTORIOS"

mkdir -p /opt/pgina/sync
mkdir -p /var/log/pgina
mkdir -p /backups/pgina

print_success "Directorios creados:"
echo "  - /opt/pgina/sync"
echo "  - /var/log/pgina"
echo "  - /backups/pgina"

# ============================================================================
# INSTALAR DEPENDENCIAS PYTHON
# ============================================================================

print_header "INSTALANDO DEPENDENCIAS PYTHON"

print_info "Instalando mysql-connector-python..."
pip3 install mysql-connector-python --quiet

if python3 -c "import mysql.connector" 2>/dev/null; then
    print_success "mysql-connector-python instalado"
else
    print_error "No se pudo instalar mysql-connector-python"
    exit 1
fi

pip3 install python-dotenv --quiet
print_success "python-dotenv instalado (para variables de entorno)"

# ============================================================================
# COPIAR ARCHIVOS
# ============================================================================

print_header "COPIANDO ARCHIVOS"

# Asumir que estamos en el directorio del proyecto
if [ ! -f "scripts/sync_pgina.py" ]; then
    print_error "No se encontró scripts/sync_pgina.py"
    echo "Asegúrate de ejecutar este script desde la raíz del proyecto"
    exit 1
fi

cp scripts/sync_pgina.py /opt/pgina/sync/
cp scripts/monitor_pgina.py /opt/pgina/sync/
cp scripts/start_local_mysql57_docker.sh /opt/pgina/sync/
cp scripts/stop_local_mysql57_docker.sh /opt/pgina/sync/
cp scripts/reset_local_mysql57_docker.sh /opt/pgina/sync/
cp config/.env.example /opt/pgina/sync/.env
cp -r docker /opt/pgina/

print_success "Archivos copiados a /opt/pgina/sync/"

# ============================================================================
# CONFIGURAR PERMISOS
# ============================================================================

print_header "CONFIGURANDO PERMISOS"

chmod +x /opt/pgina/sync/sync_pgina.py
chmod +x /opt/pgina/sync/monitor_pgina.py
chmod +x /opt/pgina/sync/start_local_mysql57_docker.sh
chmod +x /opt/pgina/sync/stop_local_mysql57_docker.sh
chmod +x /opt/pgina/sync/reset_local_mysql57_docker.sh
chmod 600 /opt/pgina/sync/.env

chmod 777 /var/log/pgina
chmod 777 /backups/pgina

touch /var/log/pgina/pgina_sync.log
chmod 666 /var/log/pgina/pgina_sync.log

print_success "Permisos configurados"

# ============================================================================
# LEVANTAR MYSQL 5.7 LOCAL EN DOCKER
# ============================================================================

print_header "LEVANTANDO MYSQL 5.7 CON DOCKER"

if [ ! -f "scripts/start_local_mysql57_docker.sh" ]; then
    print_error "No se encontró scripts/start_local_mysql57_docker.sh"
    exit 1
fi

bash scripts/start_local_mysql57_docker.sh
print_success "Contenedor MySQL 5.7 levantado y saludable"

# ============================================================================
# CONFIGURAR CRON
# ============================================================================

print_header "CONFIGURANDO CRON"

CRON_JOB="*/5 * * * * /usr/bin/python3 /opt/pgina/sync/sync_pgina.py >> /var/log/pgina/pgina_sync.log 2>&1"

# Verificar si el cron job ya existe
if crontab -l 2>/dev/null | grep -q "sync_pgina.py"; then
    print_warning "Cron job ya existe, no se agregará duplicado"
else
    # Agregar al crontab
    (crontab -l 2>/dev/null; echo "$CRON_JOB") | crontab -
    print_success "Cron job agregado (ejecutar cada 5 minutos)"
fi

# ============================================================================
# CREAR SCRIPT DE BACKUP
# ============================================================================

print_header "CREANDO SCRIPT DE BACKUP"

cat > /opt/pgina/sync/backup_local.sh << 'EOF'
#!/bin/bash
# Script de backup automático de BD local

BACKUP_DIR="/backups/pgina"
DB_USER="pgina"
DB_PASS="pgina"
DB_NAME="pgina_auth"

FECHA=$(date +%Y%m%d_%H%M%S)
BACKUP_FILE="$BACKUP_DIR/pgina_auth_$FECHA.sql"

mysqldump -u "$DB_USER" -p"$DB_PASS" "$DB_NAME" > "$BACKUP_FILE"

# Comprimir
gzip "$BACKUP_FILE"

# Borrar backups más antiguos de 30 días
find "$BACKUP_DIR" -name "pgina_auth*.sql.gz" -mtime +30 -delete

echo "Backup creado: $BACKUP_FILE.gz"
EOF

chmod +x /opt/pgina/sync/backup_local.sh
print_success "Script de backup creado"

# ============================================================================
# PRUEBA INICIAL
# ============================================================================

print_header "PRUEBA INICIAL"

print_info "Probando conexión a BD local..."
if command -v mysql &>/dev/null && mysql -h 127.0.0.1 -P 3307 -u pgina -ppgina -e "SELECT 1" pgina_auth &>/dev/null; then
    print_success "Conexión a BD local OK"
else
    print_warning "No se pudo validar la conexión con mysql client."
    print_info "Verifica manualmente: mysql -h 127.0.0.1 -P 3307 -u pgina -ppgina pgina_auth"
fi

print_info "Ejecutando script de sincronización (prueba)..."
python3 /opt/pgina/sync/sync_pgina.py

# ============================================================================
# RESUMEN FINAL
# ============================================================================

print_header "INSTALACIÓN COMPLETADA"

echo "Próximos pasos:"
echo ""
echo "1. EDITAR CONFIGURACIÓN:"
echo "   sudo nano /opt/pgina/sync/.env"
echo "   → Reemplazar IP/credenciales de AWS y revisar DB_LOCAL_PORT=3307"
echo ""
echo "2. VERIFICAR CRON:"
echo "   crontab -l"
echo "   → Debe aparecer el job de sync_pgina.py"
echo ""
echo "3. MONITOREAR LOGS:"
echo "   tail -f /var/log/pgina/pgina_sync.log"
echo ""
echo "4. EJECUTAR MONITOR:"
echo "   python3 /opt/pgina/sync/monitor_pgina.py"
echo ""
echo "5. CONFIGURAR BACKUP AUTOMÁTICO:"
echo "   sudo crontab -e"
echo "   → Agregar: 0 2 * * * /opt/pgina/sync/backup_local.sh"
echo ""
echo "6. GESTIÓN DEL MYSQL 5.7 LOCAL (DOCKER):"
echo "   Iniciar:  bash scripts/start_local_mysql57_docker.sh"
echo "   Detener: bash scripts/stop_local_mysql57_docker.sh"
echo "   Reset:   bash scripts/reset_local_mysql57_docker.sh"
echo ""
echo "═══════════════════════════════════════════════════════════"
print_success "¡Instalación lista! La sincronización se ejecutará cada 5 minutos"
echo "═══════════════════════════════════════════════════════════"
echo ""
