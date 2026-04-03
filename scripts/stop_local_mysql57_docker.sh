#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
COMPOSE_FILE="$PROJECT_ROOT/docker/docker-compose.mysql57.yml"

echo "[INFO] Deteniendo contenedor MySQL 5.7 local..."
docker compose -f "$COMPOSE_FILE" down

echo "[OK] Contenedor detenido."
