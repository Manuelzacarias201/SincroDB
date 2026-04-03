#!/bin/bash
# ============================================================================
# SCRIPT DE AUTOMATIZACIÓN - LINUX (CRON)
# ============================================================================
# Propósito: Ejecutar la sincronización cada 5 minutos en Linux
#
# Instalación:
#   1. Copiar sync_pgina.py a /opt/pgina/sync/
#   2. Hacer ejecutable: chmod +x sync_pgina.py
#   3. Editar crontab: crontab -e
#   4. Pegar las líneas de este script en el crontab
#   5. Guardar y salir
#
# Para ver si está registrado:
#   crontab -l
#
# Para ver logs:
#   tail -f /var/log/pgina_sync.log
# ============================================================================

# Línea para crontab (ejecutar cada 5 minutos)
# # El símbolo # al inicio indica que es un comentario
# # Copiar SIN el símbolo # al inicio cuando se agregue al crontab real

# Opción 1: Ejecutar cada 5 minutos (Recomendado)
*/5 * * * * /usr/bin/python3 /opt/pgina/sync/sync_pgina.py >> /var/log/pgina_sync.log 2>&1

# Opción 2: Ejecutar cada 10 minutos
# */10 * * * * /usr/bin/python3 /opt/pgina/sync/sync_pgina.py >> /var/log/pgina_sync.log 2>&1

# Opción 3: Ejecutar cada minuto (Para testing, NO recomendado en producción)
# * * * * * /usr/bin/python3 /opt/pgina/sync/sync_pgina.py >> /var/log/pgina_sync.log 2>&1

# ============================================================================
# INSTRUCCIONES DE INSTALACIÓN
# ============================================================================

# 1. Crear directorios
# sudo mkdir -p /opt/pgina/sync /var/log/pgina

# 2. Copiar script
# sudo cp sync_pgina.py /opt/pgina/sync/
# sudo chmod +x /opt/pgina/sync/sync_pgina.py

# 3. Crear archivo de log con permisos
# sudo touch /var/log/pgina_sync.log
# sudo chmod 666 /var/log/pgina_sync.log

# 4. Editar crontab
# sudo crontab -e
# (Agregar la línea: */5 * * * * /usr/bin/python3 /opt/pgina/sync/sync_pgina.py >> /var/log/pgina_sync.log 2>&1)

# 5. Verificar que se agregó
# sudo crontab -l

# 6. Reiniciar el servicio de cron (si es necesario)
# sudo systemctl restart cron

# ============================================================================
# MONITOREO
# ============================================================================

# Ver el log en tiempo real:
# tail -f /var/log/pgina_sync.log

# Ver últimas 50 líneas:
# tail -50 /var/log/pgina_sync.log

# Buscar errores:
# grep "ERROR" /var/log/pgina_sync.log

# Contar sincronizaciones exitosas:
# grep "COMPLETADA EXITOSAMENTE" /var/log/pgina_sync.log | wc -l

# Ver sincronizaciones fallidas:
# grep "ADVERTENCIAS" /var/log/pgina_sync.log
