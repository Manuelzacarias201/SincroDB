@echo off
REM ============================================================================
REM SCRIPT DE AUTOMATIZACIÓN - WINDOWS (TASK SCHEDULER)
REM ============================================================================
REM Propósito: Ejecutar la sincronización cada 5 minutos en Windows
REM
REM Instalación:
REM   1. Editar las rutas en la sección CONFIGURACIÓN
REM   2. Abrir PowerShell como Administrador
REM   3. Ejecutar este script
REM   4. O crear la tarea manualmente en Task Scheduler
REM ============================================================================

setlocal enabledelayedexpansion

REM ============================================================================
REM CONFIGURACIÓN
REM ============================================================================

REM Ruta donde está instalado Python
set PYTHON_PATH=C:\Python39\python.exe

REM Ruta del script de sincronización
set SCRIPT_PATH=C:\pgina\sync\sync_pgina.py

REM Ruta del archivo de log
set LOG_PATH=C:\pgina\logs\pgina_sync.log

REM Nombre de la tarea en Windows
set TASK_NAME=Pgina_Sincronizacion

REM ============================================================================
REM VERIFICAR PERMISOS DE ADMINISTRADOR
REM ============================================================================

echo Verificando permisos de administrador...
openfiles >nul 2>&1
if %errorlevel% neq 0 (
    echo [ERROR] Este script debe ejecutarse como Administrador
    echo [ERROR] Abre PowerShell/CMD como Administrador e intenta nuevamente
    pause
    exit /b 1
)

echo [OK] Permisos de administrador confirmados

REM ============================================================================
REM CREAR DIRECTORIOS SI NO EXISTEN
REM ============================================================================

if not exist "C:\pgina\sync" (
    echo [INFO] Creando directorios...
    mkdir C:\pgina\sync
    mkdir C:\pgina\logs
)

REM ============================================================================
REM COPIAR SCRIPT
REM ============================================================================

REM Asumir que el script ya está en el lugar, o copiarlo desde otra ubicación
echo [INFO] Script ubicado en: %SCRIPT_PATH%

REM ============================================================================
REM CREAR TAREA EN TASK SCHEDULER
REM ============================================================================

echo.
echo [INFO] Creando tarea en Task Scheduler...
echo [INFO] Nombre de tarea: %TASK_NAME%
echo.

REM Eliminar la tarea anterior si existe
schtasks /delete /tn "%TASK_NAME%" /f >nul 2>&1

REM Crear la tarea para ejecutarse cada 5 minutos
REM Opción 1: Ejecutar cada 5 minutos
schtasks /create /tn "%TASK_NAME%" ^
    /tr "\"%PYTHON_PATH%\" \"%SCRIPT_PATH%\" >> \"%LOG_PATH%\" 2>&1" ^
    /sc minute /mo 5 ^
    /ru "SYSTEM" ^
    /f

if %errorlevel% equ 0 (
    echo [OK] Tarea "%TASK_NAME%" creada exitosamente
    echo.
    echo Detalles de la tarea:
    echo   - Se ejecutará: cada 5 minutos
    echo   - Usuario: SYSTEM
    echo   - Script: %SCRIPT_PATH%
    echo   - Log: %LOG_PATH%
    echo.
    echo [INFO] Verificando tarea...
    schtasks /query /tn "%TASK_NAME%"
) else (
    echo [ERROR] No se pudo crear la tarea
    pause
    exit /b 1
)

REM ============================================================================
REM EJECUTAR TAREA INMEDIATAMENTE (OPCIONAL)
REM ============================================================================

echo.
echo [INFO] Ejecutando tarea ahora para verificação...
schtasks /run /tn "%TASK_NAME%"

timeout /t 2

echo.
echo [OK] Setup completado
echo.
echo Próximos pasos:
echo   1. Verificar logs: %LOG_PATH%
echo   2. Abrir Task Scheduler: Win+R, escribir "taskschd.msc"
echo   3. Buscar tarea "%TASK_NAME%"
echo.

pause
