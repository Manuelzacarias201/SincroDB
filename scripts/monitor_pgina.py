#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
============================================================================
SCRIPT DE MONITOREO Y DIAGNOSTICO
============================================================================

Propósito: Verificar el estado del sistema de sincronización
          - Conectividad a BD local y remota
          - Registros pendientes
          - Últimas sincronizaciones
          - Salud general del sistema

Uso: python3 monitor_pgina.py

Requisitos: mysql-connector-python
"""

import mysql.connector
from mysql.connector import Error
from datetime import datetime
import sys
import os
from pathlib import Path

try:
    from dotenv import load_dotenv
except ImportError:
    load_dotenv = None


def _cargar_variables_entorno() -> None:
    """Cargar variables de entorno desde ubicaciones comunes de .env."""
    rutas_posibles = [
        Path(__file__).resolve().parent / '.env',
        Path(__file__).resolve().parent.parent / 'config' / '.env',
        Path.cwd() / '.env'
    ]

    if load_dotenv is None:
        return

    for ruta in rutas_posibles:
        if ruta.exists():
            load_dotenv(dotenv_path=ruta)
            break


def _to_int(valor: str, default: int) -> int:
    """Convertir string a int con fallback seguro."""
    try:
        return int(valor)
    except (TypeError, ValueError):
        return default


_cargar_variables_entorno()

# Configuración (igual que sync_pgina.py)
LOCAL_DB_CONFIG = {
    'host': os.getenv('DB_LOCAL_HOST', '127.0.0.1'),
    'user': os.getenv('DB_LOCAL_USER', 'pgina'),
    'password': os.getenv('DB_LOCAL_PASSWORD', 'pgina'),
    'database': os.getenv('DB_LOCAL_DATABASE', 'pgina_auth'),
    'port': _to_int(os.getenv('DB_LOCAL_PORT', '3307'), 3307)
}

REMOTE_DB_CONFIG = {
    'host': os.getenv('DB_REMOTE_HOST', 'pgina-db-aws.c1234567890.us-east-1.rds.amazonaws.com'),
    'user': os.getenv('DB_REMOTE_USER', 'sincro_user'),
    'password': os.getenv('DB_REMOTE_PASSWORD', 'SyncroPassword2026!'),
    'database': os.getenv('DB_REMOTE_DATABASE', 'pgina_auth'),
    'port': _to_int(os.getenv('DB_REMOTE_PORT', '3306'), 3306)
}

TABLES = ['users', 'auth', 'computers', 'access_logs']

def print_header(texto):
    """Imprimir encabezado formateado."""
    print("\n" + "="*60)
    print(f"  {texto}")
    print("="*60)

def print_success(texto):
    """Imprimir mensaje de éxito."""
    print(f"  ✓ {texto}")

def print_error(texto):
    """Imprimir mensaje de error."""
    print(f"  ✗ {texto}")

def print_warning(texto):
    """Imprimir mensaje de advertencia."""
    print(f"  ⚠ {texto}")

def print_info(texto):
    """Imprimir mensaje de información."""
    print(f"  ℹ {texto}")

def probar_conexion_local() -> bool:
    """Probar conexión a BD local."""
    print_header("1. PROBANDO CONEXIÓN BD LOCAL")
    try:
        conn = mysql.connector.connect(**LOCAL_DB_CONFIG)
        if conn.is_connected():
            db_info = conn.get_server_info()
            print_success(f"Conectado a MySQL {db_info}")
            conn.close()
            return True
    except Error as e:
        print_error(f"Error: {e}")
        return False

def probar_conexion_remota() -> bool:
    """Probar conexión a BD remota."""
    print_header("2. PROBANDO CONEXIÓN BD REMOTA (AWS)")
    try:
        conn = mysql.connector.connect(**REMOTE_DB_CONFIG)
        if conn.is_connected():
            db_info = conn.get_server_info()
            print_success(f"Conectado a MySQL {db_info}")
            conn.close()
            return True
    except Error as e:
        print_error(f"Error: {e}")
        print_warning("Verificar:")
        print("  - IP de AWS endpoint")
        print("  - Security Group en AWS (puerto 3306)")
        print("  - Conectividad a internet")
        return False

def contar_registros_pendientes():
    """Contar registros pendientes en BD local."""
    print_header("3. REGISTROS PENDIENTES DE SINCRONIZACIÓN")
    try:
        conn = mysql.connector.connect(**LOCAL_DB_CONFIG)
        cursor = conn.cursor(dictionary=True)
        
        total_pendientes = 0
        for tabla in TABLES:
            cursor.execute(f"SELECT COUNT(*) as cnt FROM {tabla} WHERE sincronizado=0")
            resultado = cursor.fetchone()
            cantidad = resultado['cnt']
            total_pendientes += cantidad
            
            if cantidad > 0:
                print_warning(f"{tabla}: {cantidad} registros")
            else:
                print_success(f"{tabla}: 0 registros (sincronizado ✓)")
        
        cursor.close()
        conn.close()
        
        print_info(f"Total pendiente: {total_pendientes} registros")
        return total_pendientes
    except Error as e:
        print_error(f"Error consultando: {e}")
        return -1

def ver_ultimas_sincronizaciones():
    """Ver últimas sincronizaciones (desde log)."""
    print_header("4. ÚLTIMAS SINCRONIZACIONES (DESDE LOG)")
    
    log_file = '/var/log/pgina_sync.log'
    
    # Verificar plataforma para rutas alternativas
    if sys.platform == 'win32':
        log_file = 'C:\\pgina\\logs\\pgina_sync.log'
    
    if os.path.exists(log_file):
        try:
            with open(log_file, 'r') as f:
                lineas = f.readlines()
                
            # Mostrar últimas 20 sincronizaciones
            sincronizaciones = [l for l in lineas if 'SINCRONIZACIÓN' in l]
            
            if sincronizaciones:
                print_success(f"Encontradas {len(sincronizaciones)} referencias")
                print("\nÚltimas 5 sincronizaciones:")
                for linea in sincronizaciones[-5:]:
                    print(f"  {linea.strip()}")
            else:
                print_warning("No se encontraron registros de sincronización")
                
        except Exception as e:
            print_error(f"Error leyendo log: {e}")
    else:
        print_error(f"Log no encontrado: {log_file}")

def verificar_integridad():
    """Verificar integridad de datos."""
    print_header("5. VERIFICACIÓN DE INTEGRIDAD")
    
    try:
        conn_local = mysql.connector.connect(**LOCAL_DB_CONFIG)
        conn_remota = mysql.connector.connect(**REMOTE_DB_CONFIG)
        
        cursor_local = conn_local.cursor(dictionary=True)
        cursor_remota = conn_remota.cursor(dictionary=True)
        
        print_info("Comparando cantidad de registros:\n")
        
        for tabla in TABLES:
            cursor_local.execute(f"SELECT COUNT(*) as cnt FROM {tabla}")
            local_count = cursor_local.fetchone()['cnt']
            
            cursor_remota.execute(f"SELECT COUNT(*) as cnt FROM {tabla}")
            remota_count = cursor_remota.fetchone()['cnt']
            
            diferencia = local_count - remota_count
            
            print(f"  {tabla}:")
            print(f"    Local: {local_count}")
            print(f"    Remota: {remota_count}")
            
            if diferencia == 0:
                print_success("Sincronizado ✓")
            elif diferencia > 0:
                print_warning(f"Pendientes: {diferencia} registros")
            else:
                print_warning(f"Más en remota: {abs(diferencia)} registros")
            print()
        
        cursor_local.close()
        cursor_remota.close()
        conn_local.close()
        conn_remota.close()
        
    except Error as e:
        print_error(f"Error en verificación: {e}")

def generar_reporte():
    """Generar reporte completo."""
    print("\n\n")
    print("╔" + "═"*58 + "╗")
    print("║" + " REPORTE DE MONITOREO - SINCRONIZACIÓN PGINA ".center(58) + "║")
    print("║" + f" {datetime.now().strftime('%Y-%m-%d %H:%M:%S')} ".ljust(58) + "║")
    print("╚" + "═"*58 + "╝")
    
    # Pruebas
    local_ok = probar_conexion_local()
    remota_ok = probar_conexion_remota()
    
    # Análisis
    pendientes = contar_registros_pendientes()
    ver_ultimas_sincronizaciones()
    verificar_integridad()
    
    # Resumen
    print_header("RESUMEN FINAL")
    
    print("\nEstado de Conectividad:")
    print(f"  BD Local: {'✓ OK' if local_ok else '✗ FALLA'}")
    print(f"  BD Remota: {'✓ OK' if remota_ok else '✗ FALLA'}")
    
    print("\nEstado de Sincronización:")
    if pendientes == 0:
        print_success("Todas las tablas sincronizadas")
    elif pendientes > 0:
        print_warning(f"{pendientes} registros esperando sincronización")
    
    print("\nAcciones Recomendadas:")
    if not local_ok:
        print("  1. Verificar que MySQL local esté corriendo")
    if not remota_ok:
        print("  2. Verificar Security Group en AWS")
    if pendientes > 5:
        print("  3. Ejecutar sync_pgina.py manualmente")
    if local_ok and remota_ok and pendientes == 0:
        print_success("  ✓ Sistema funcionando perfectamente")
    
    print("\n")

if __name__ == '__main__':
    generar_reporte()
