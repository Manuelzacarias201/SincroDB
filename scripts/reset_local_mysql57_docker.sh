#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
COMPOSE_FILE="$PROJECT_ROOT/docker/docker-compose.mysql57.yml"

read -r -p "Esto borrará el volumen de datos local de MySQL 5.7. Continuar? [y/N] " respuesta
if [[ ! "$respuesta" =~ ^[Yy]$ ]]; then
  echo "[INFO] Operación cancelada."
  exit 0
fi

echo "[INFO] Eliminando contenedor y volumen..."
docker compose -f "$COMPOSE_FILE" down -v

echo "[OK] Reset completado."
