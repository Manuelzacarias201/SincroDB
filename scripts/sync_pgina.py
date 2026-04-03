#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
============================================================================
SCRIPT DE SINCRONIZACIÓN: BD LOCAL -> BD AWS
============================================================================

Propósito: Sincronizar automáticamente registros desde MySQL local (5.7)
          hacia MySQL remoto en AWS (8.0+) con resiliencia a fallos de red.

Funcionamiento:
  1. Intenta conectar a BD local y remota
  2. Si hay conexión remota: Busca registros con sincronizado=0
  3. Copia esos registros a AWS
  4. Si la copia es exitosa: Marca como sincronizado=1 en local
  5. Si NO hay conexión remota: Los datos quedan almacenados localmente
     y se sincronizarán cuando vuelva internet (reintento automático)

Tablas sincronizadas:
  - users (usuarios locales)
  - auth (autenticación)
  - access_logs (estadísticas de acceso)
  - computers (equipos del laboratorio)

Dependencias: mysql-connector-python
Instalación: pip install mysql-connector-python

Autor: Sistema de Sincronización
Fecha: 2026-03-25
============================================================================
"""

import mysql.connector
from mysql.connector import Error
import logging
import sys
import os
from datetime import datetime
from pathlib import Path
from typing import Dict, List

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

# ============================================================================
# CONFIGURACIÓN DE LOGGING
# ============================================================================

logging.basicConfig(
    level=getattr(logging, os.getenv('LOG_LEVEL', 'INFO').upper(), logging.INFO),
    format='%(asctime)s - %(levelname)s - %(message)s',
    handlers=[
        logging.FileHandler(os.getenv('LOG_FILE', 'sync_pgina.log')),
        logging.StreamHandler()
    ]
)
logger = logging.getLogger(__name__)

# ============================================================================
# CONFIGURACIÓN DE CONEXIONES
# ============================================================================

# BD LOCAL (MySQL 5.7 - Laboratorio)
LOCAL_DB_CONFIG = {
    'host': os.getenv('DB_LOCAL_HOST', '127.0.0.1'),
    'user': os.getenv('DB_LOCAL_USER', 'pgina'),
    'password': os.getenv('DB_LOCAL_PASSWORD', 'pgina'),
    'database': os.getenv('DB_LOCAL_DATABASE', 'pgina_auth'),
    'port': _to_int(os.getenv('DB_LOCAL_PORT', '3307'), 3307),
    'autocommit': True
}

# BD REMOTA (MySQL 8.0+ - AWS)
# IMPORTANTE: Reemplaza los valores según tu instancia AWS
REMOTE_DB_CONFIG = {
    'host': os.getenv('DB_REMOTE_HOST', 'pgina-db-aws.c1234567890.us-east-1.rds.amazonaws.com'),
    'user': os.getenv('DB_REMOTE_USER', 'syncro_user'),
    'password': os.getenv('DB_REMOTE_PASSWORD', 'SyncroPassword2026!'),
    'database': os.getenv('DB_REMOTE_DATABASE', 'pgina_auth'),
    'port': _to_int(os.getenv('DB_REMOTE_PORT', '3306'), 3306),
    'autocommit': True
}

# Tablas a sincronizar (en orden de dependencias)
TABLES_TO_SYNC = [
    'users',
    'auth',
    'computers',
    'access_logs'
]

# ============================================================================
# CLASE PRINCIPAL DE SINCRONIZACIÓN
# ============================================================================

class SincronizadorPGina:
    """
    Manejador de sincronización entre BD local y remota.
    Implementa resiliencia a fallos de red y manejo de inconsistencias.
    """

    def __init__(self):
        """Inicializar el sincronizador."""
        self.conexion_local = None
        self.conexion_remota = None
        self.stats = {
            'registros_procesados': 0,
            'registros_sincronizados': 0,
            'registros_fallidos': 0,
            'tablas_procesadas': []
        }

    def conectar_local(self) -> bool:
        """
        Conectar a BD local.
        
        Retorna: True si la conexión es exitosa, False en caso contrario.
        """
        try:
            self.conexion_local = mysql.connector.connect(**LOCAL_DB_CONFIG)
            logger.info("✓ Conexión exitosa a BD local")
            return True
        except Error as e:
            logger.error(f"✗ Error conectando a BD local: {e}")
            return False

    def conectar_remota(self) -> bool:
        """
        Conectar a BD remota en AWS.
        
        Retorna: True si la conexión es exitosa, False en caso contrario.
        NOTA: Si falla, los datos se guardarán localmente hasta que vuelva internet.
        """
        try:
            self.conexion_remota = mysql.connector.connect(**REMOTE_DB_CONFIG)
            logger.info("✓ Conexión exitosa a BD remota (AWS)")
            return True
        except Error as e:
            logger.warning(f"⚠ No hay conexión a BD remota: {e}")
            logger.warning("  Los datos se mantendrán en BD local hasta reconectar.")
            return False

    def desconectar_todo(self):
        """Cerrar todas las conexiones de forma segura."""
        try:
            if self.conexion_local and self.conexion_local.is_connected():
                self.conexion_local.close()
                logger.info("Conexión local cerrada")
        except Error as e:
            logger.warning(f"Error cerrando conexión local: {e}")

        try:
            if self.conexion_remota and self.conexion_remota.is_connected():
                self.conexion_remota.close()
                logger.info("Conexión remota cerrada")
        except Error as e:
            logger.warning(f"Error cerrando conexión remota: {e}")

    def obtener_registros_pendientes(self, tabla: str) -> List[Dict]:
        """
        Obtener registros sin sincronizar de la BD local.
        
        Args:
            tabla: Nombre de la tabla
            
        Retorna: Lista de diccionarios con los registros
        """
        try:
            cursor = self.conexion_local.cursor(dictionary=True)
            query = f"SELECT * FROM {tabla} WHERE sincronizado = 0"
            cursor.execute(query)
            registros = cursor.fetchall()
            cursor.close()
            
            if registros:
                logger.info(f"  → {len(registros)} registros pendientes en tabla '{tabla}'")
            return registros
        except Error as e:
            logger.error(f"Error obteniendo registros de {tabla}: {e}")
            return []

    def insertar_registro_remoto(self, tabla: str, registro: Dict) -> bool:
        """
        Insertar un registro en la BD remota.
        Usa INSERT IGNORE para evitar duplicados.
        
        Args:
            tabla: Nombre de la tabla
            registro: Diccionario con los datos
            
        Retorna: True si la inserción fue exitosa
        """
        try:
            cursor = self.conexion_remota.cursor()
            
            # Construir dinámicamente la query INSERT
            columnas = ', '.join(registro.keys())
            placeholders = ', '.join(['%s'] * len(registro))
            valores = list(registro.values())
            
            # Usar INSERT IGNORE para no fallar con duplicados
            query = f"INSERT IGNORE INTO {tabla} ({columnas}) VALUES ({placeholders})"
            
            cursor.execute(query, valores)
            cursor.close()
            
            return True
        except Error as e:
            logger.error(f"Error insertando en {tabla} (remoto): {e}")
            logger.error(f"  Registro problemático: {registro}")
            return False

    def marcar_como_sincronizado(self, tabla: str, pk_value: any, 
                                 pk_column: str = 'id') -> bool:
        """
        Marcar un registro como sincronizado en BD local.
        
        Args:
            tabla: Nombre de la tabla
            pk_value: Valor de la clave primaria
            pk_column: Nombre de la columna de clave primaria
            
        Retorna: True si la actualización fue exitosa
        """
        try:
            cursor = self.conexion_local.cursor()
            query = f"""
                UPDATE {tabla} 
                SET sincronizado = 1 
                WHERE {pk_column} = %s
            """
            cursor.execute(query, (pk_value,))
            cursor.close()
            return True
        except Error as e:
            logger.error(f"Error marcando como sincronizado en {tabla}: {e}")
            return False

    def obtener_pk_column(self, tabla: str) -> str:
        """
        Obtener el nombre de la columna de clave primaria.
        
        Args:
            tabla: Nombre de la tabla
            
        Retorna: Nombre de la columna PK (por defecto 'id' o el sufijo '_id')
        """
        pk_map = {
            'users': 'user_id',
            'auth': 'id',
            'access_logs': 'log_id',
            'computers': 'computer_id',
            'sync_control': 'sync_id'
        }
        return pk_map.get(tabla, 'id')

    def sincronizar_tabla(self, tabla: str) -> bool:
        """
        Sincronizar completamente una tabla.
        Procesa todos los registros pendientes.
        
        Args:
            tabla: Nombre de la tabla
            
        Retorna: True si la sincronización fue exitosa
        """
        logger.info(f"\n--- Sincronizando tabla: {tabla} ---")
        
        # Obtener registros pendientes
        registros = self.obtener_registros_pendientes(tabla)
        
        if not registros:
            logger.info(f"  ✓ No hay registros pendientes en '{tabla}'")
            return True

        pk_column = self.obtener_pk_column(tabla)
        registros_exitosos = 0
        registros_fallidos = 0

        # Procesar cada registro
        for registro in registros:
            self.stats['registros_procesados'] += 1
            
            # Intentar insertar en remoto
            if self.insertar_registro_remoto(tabla, registro):
                # Si la inserción en remoto fue exitosa, marcar como sincronizado
                pk_value = registro.get(pk_column)
                if self.marcar_como_sincronizado(tabla, pk_value, pk_column):
                    registros_exitosos += 1
                    self.stats['registros_sincronizados'] += 1
                    logger.debug(f"  ✓ Sincronizado {tabla}.{pk_column}={pk_value}")
                else:
                    registros_fallidos += 1
                    self.stats['registros_fallidos'] += 1
                    logger.warning(f"  ⚠ No se pudo marcar como sincronizado {tabla}.{pk_value}")
            else:
                registros_fallidos += 1
                self.stats['registros_fallidos'] += 1

        # Resumen de tabla
        logger.info(f"✓ Tabla '{tabla}': {registros_exitosos} exitosos, {registros_fallidos} fallidos")
        self.stats['tablas_procesadas'].append({
            'tabla': tabla,
            'exitosos': registros_exitosos,
            'fallidos': registros_fallidos
        })
        
        return registros_fallidos == 0

    def ejecutar_sincronizacion(self):
        """
        Ejecutar el ciclo completo de sincronización.
        
        Flujo:
          1. Conectar a BD local
          2. Intentar conectar a BD remota
          3. Si hay conexión remota: Procesar cada tabla
          4. Si NO hay conexión: Esperar al próximo ciclo
        """
        logger.info("\n" + "="*70)
        logger.info("INICIANDO CICLO DE SINCRONIZACIÓN")
        logger.info(f"Fecha/Hora: {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}")
        logger.info("="*70)

        # Paso 1: Conectar a BD local
        if not self.conectar_local():
            logger.error("No se pudo conectar a BD local. Abortando.")
            return False

        # Paso 2: Intentar conectar a BD remota
        remote_disponible = self.conectar_remota()

        if not remote_disponible:
            logger.warning("\n⚠ BD REMOTA NO DISPONIBLE")
            logger.warning("Los datos pendientes se mantendrán en la BD local.")
            logger.warning("Se intentará nuevamente en el próximo ciclo.")
            logger.info("\nEstadísticas:")
            logger.info(f"  - Intentos de sincronización: 0")
            logger.info(f"  - Registros pendientes acumulados (esperando conexión)")
            
            # Mostrar cantidad de registros pendientes
            for tabla in TABLES_TO_SYNC:
                registros = self.obtener_registros_pendientes(tabla)
                logger.info(f"    • {tabla}: {len(registros)} registros")
            
            self.desconectar_todo()
            return False

        # Paso 3: Procesar cada tabla
        logger.info("\n✓ Conexión remota disponible. Iniciando sincronización...")
        
        todas_exitosas = True
        for tabla in TABLES_TO_SYNC:
            if not self.sincronizar_tabla(tabla):
                todas_exitosas = False

        # Paso 4: Generar reporte final
        self._generar_reporte_final(todas_exitosas)

        # Cerrar conexiones
        self.desconectar_todo()
        
        return todas_exitosas

    def _generar_reporte_final(self, exitoso: bool):
        """Generar y mostrar reporte final de sincronización."""
        logger.info("\n" + "="*70)
        logger.info("REPORTE FINAL DE SINCRONIZACIÓN")
        logger.info("="*70)
        
        total_procesados = self.stats['registros_procesados']
        total_exitosos = self.stats['registros_sincronizados']
        total_fallidos = self.stats['registros_fallidos']
        
        logger.info(f"\nResultados Generales:")
        logger.info(f"  - Registros procesados: {total_procesados}")
        logger.info(f"  - Registros sincronizados: {total_exitosos}")
        logger.info(f"  - Registros fallidos: {total_fallidos}")
        
        if total_procesados > 0:
            porcentaje_exito = (total_exitosos / total_procesados) * 100
            logger.info(f"  - Porcentaje de éxito: {porcentaje_exito:.1f}%")
        
        logger.info(f"\nDetalle por Tabla:")
        for item in self.stats['tablas_procesadas']:
            logger.info(f"  - {item['tabla']}: {item['exitosos']} exitosos, {item['fallidos']} fallidos")
        
        logger.info("\nEstado Final:")
        if exitoso and total_procesados > 0:
            logger.info("  ✓ SINCRONIZACIÓN COMPLETADA EXITOSAMENTE")
        elif total_procesados == 0:
            logger.info("  ℹ No había registros pendientes")
        else:
            logger.warning("  ⚠ SINCRONIZACIÓN CON ADVERTENCIAS - Verificar registros fallidos")
        
        logger.info("="*70 + "\n")

# ============================================================================
# FUNCIÓN PRINCIPAL
# ============================================================================

def main():
    """Punto de entrada del script."""
    try:
        sincronizador = SincronizadorPGina()
        exitoso = sincronizador.ejecutar_sincronizacion()
        
        # Retornar código de salida apropiado
        sys.exit(0 if exitoso else 1)
        
    except KeyboardInterrupt:
        logger.warning("Sincronización cancelada por el usuario")
        sys.exit(130)
    except Exception as e:
        logger.error(f"Error fatal en sincronización: {e}", exc_info=True)
        sys.exit(1)

if __name__ == '__main__':
    main()
