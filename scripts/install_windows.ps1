#!/usr/bin/env bash
# ============================================================================
# GUÍA RÁPIDA DE INSTALACIÓN - WINDOWS
# ============================================================================
#
# Este script es una guía visual paso a paso para instalar en Windows
# Requiere: PowerShell como Administrador
#
# Forma más fácil: Seguir los pasos manuales abajo
#
# ============================================================================

Write-Host "╔════════════════════════════════════════════════════╗" -ForegroundColor Green
Write-Host "║  INSTALACIÓN EN WINDOWS - SINCRONIZACIÓN PGINA    ║" -ForegroundColor Green
Write-Host "╚════════════════════════════════════════════════════╝" -ForegroundColor Green
Write-Host ""

# Verificar permisos de administrador
if (-NOT ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "✗ Este script debe ejecutarse como Administrador" -ForegroundColor Red
    Write-Host "Haz clic derecho en PowerShell → Ejecutar como Administrador" -ForegroundColor Yellow
    exit
}

Write-Host "✓ Ejecutando como Administrador" -ForegroundColor Green
Write-Host ""

# ============================================================================
# PASO 1: VERIFICAR REQUISITOS
# ============================================================================

Write-Host "═══════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host "PASO 1: VERIFICANDO REQUISITOS" -ForegroundColor Cyan
Write-Host "═══════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host ""

# Verificar Python
if (Get-Command python -ErrorAction SilentlyContinue) {
    $pythonVersion = python --version 2>&1
    Write-Host "✓ Python instalado: $pythonVersion" -ForegroundColor Green
} else {
    Write-Host "✗ Python no está instalado" -ForegroundColor Red
    Write-Host "Descárgalo desde: https://www.python.org/downloads/" -ForegroundColor Yellow
    Write-Host "IMPORTANTE: Marcar 'Add Python to PATH' durante instalación" -ForegroundColor Yellow
    exit
}

# Verificar MySQL
if (Get-Command mysql -ErrorAction SilentlyContinue) {
    $mysqlVersion = mysql --version
    Write-Host "✓ MySQL instalado: $mysqlVersion" -ForegroundColor Green
} else {
    Write-Host "✗ MySQL no está instalado" -ForegroundColor Red
    Write-Host "Descárgalo desde: https://dev.mysql.com/downloads/mysql/5.7.html" -ForegroundColor Yellow
    exit
}

# ============================================================================
# PASO 2: CREAR DIRECTORIOS
# ============================================================================

Write-Host ""
Write-Host "═══════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host "PASO 2: CREANDO DIRECTORIOS" -ForegroundColor Cyan
Write-Host "═══════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host ""

$directories = @(
    "C:\pgina\sync",
    "C:\pgina\logs",
    "C:\pgina\backups",
    "C:\pgina\config"
)

foreach ($dir in $directories) {
    if (-not (Test-Path $dir)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
        Write-Host "✓ Creado: $dir" -ForegroundColor Green
    } else {
        Write-Host "ℹ Ya existe: $dir" -ForegroundColor Yellow
    }
}

# ============================================================================
# PASO 3: COPIAR ARCHIVOS
# ============================================================================

Write-Host ""
Write-Host "═══════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host "PASO 3: COPIANDO ARCHIVOS" -ForegroundColor Cyan
Write-Host "═══════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host ""

$files = @(
    @{ Source = "scripts\sync_pgina.py"; Dest = "C:\pgina\sync\" },
    @{ Source = "scripts\monitor_pgina.py"; Dest = "C:\pgina\sync\" },
    @{ Source = "config\.env.example"; Dest = "C:\pgina\sync\.env" }
)

foreach ($file in $files) {
    if (Test-Path $file.Source) {
        Copy-Item $file.Source -Destination $file.Dest -Force
        Write-Host "✓ Copiado: $($file.Source) → $($file.Dest)" -ForegroundColor Green
    } else {
        Write-Host "✗ No encontrado: $($file.Source)" -ForegroundColor Red
    }
}

# ============================================================================
# PASO 4: INSTALAR DEPENDENCIAS PYTHON
# ============================================================================

Write-Host ""
Write-Host "═══════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host "PASO 4: INSTALANDO DEPENDENCIAS PYTHON" -ForegroundColor Cyan
Write-Host "═══════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host ""

Write-Host "Instalando mysql-connector-python..." -ForegroundColor Cyan
pip install mysql-connector-python -q
Write-Host "✓ mysql-connector-python instalado" -ForegroundColor Green

Write-Host "Instalando python-dotenv..." -ForegroundColor Cyan
pip install python-dotenv -q
Write-Host "✓ python-dotenv instalado" -ForegroundColor Green

# ============================================================================
# PASO 5: CONFIGURAR TASK SCHEDULER
# ============================================================================

Write-Host ""
Write-Host "═══════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host "PASO 5: CONFIGURANDO TASK SCHEDULER" -ForegroundColor Cyan
Write-Host "═══════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host ""

$taskName = "Pgina_Sincronizacion"
$taskPath = "C:\pgina\sync\sync_pgina.py"
$pythonExe = (Get-Command python).Source

# Eliminar tarea anterior si existe
Unregister-ScheduledTask -TaskName $taskName -Confirm:$false -ErrorAction SilentlyContinue

# Crear acción
$action = New-ScheduledTaskAction -Execute $pythonExe -Argument "`"$taskPath`" >> C:\pgina\logs\pgina_sync.log 2>&1"

# Crear trigger (cada 5 minutos)
$trigger = New-ScheduledTaskTrigger -RepetitionInterval (New-TimeSpan -Minutes 5) -Once -At (Get-Date)

# Crear tarea
$principal = New-ScheduledTaskPrincipal -UserId "SYSTEM" -LogonType ServiceAccount -RunLevel Highest
$settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries

Register-ScheduledTask -TaskName $taskName `
                      -Action $action `
                      -Trigger $trigger `
                      -Principal $principal `
                      -Settings $settings `
                      -Force | Out-Null

Write-Host "✓ Tarea creada en Task Scheduler" -ForegroundColor Green
Write-Host "  Nombre: $taskName" -ForegroundColor Cyan
Write-Host "  Frecuencia: Cada 5 minutos" -ForegroundColor Cyan
Write-Host "  Usuario: SYSTEM" -ForegroundColor Cyan

# ============================================================================
# RESUMEN FINAL
# ============================================================================

Write-Host ""
Write-Host "╔════════════════════════════════════════════════════╗" -ForegroundColor Green
Write-Host "║         INSTALACIÓN COMPLETADA ✓                  ║" -ForegroundColor Green
Write-Host "╚════════════════════════════════════════════════════╝" -ForegroundColor Green
Write-Host ""

Write-Host "Próximos pasos:" -ForegroundColor Yellow
Write-Host ""
Write-Host "1. EDITAR CONFIGURACIÓN:" -ForegroundColor Cyan
Write-Host "   Notepad C:\pgina\sync\.env" -ForegroundColor Gray
Write-Host "   → Reemplazar IP y contraseña de AWS" -ForegroundColor Gray
Write-Host ""
Write-Host "2. EJECUTAR MANUALMENTE (para probar):" -ForegroundColor Cyan
Write-Host "   python C:\pgina\sync\sync_pgina.py" -ForegroundColor Gray
Write-Host ""
Write-Host "3. VER LOGS:" -ForegroundColor Cyan
Write-Host "   type C:\pgina\logs\pgina_sync.log" -ForegroundColor Gray
Write-Host ""
Write-Host "4. MONITOREAR:" -ForegroundColor Cyan
Write-Host "   python C:\pgina\sync\monitor_pgina.py" -ForegroundColor Gray
Write-Host ""
Write-Host "5. VERIFICAR TASK SCHEDULER:" -ForegroundColor Cyan
Write-Host "   Win+R → taskschd.msc → Buscar 'Pgina_Sincronizacion'" -ForegroundColor Gray
Write-Host ""
