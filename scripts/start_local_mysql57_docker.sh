#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
COMPOSE_FILE="$PROJECT_ROOT/docker/docker-compose.mysql57.yml"

if ! command -v docker >/dev/null 2>&1; then
  echo "[ERROR] Docker no está instalado."
  exit 1
fi

if ! docker compose version >/dev/null 2>&1; then
  echo "[ERROR] Docker Compose plugin no está disponible (docker compose)."
  exit 1
fi

echo "[INFO] Levantando MySQL 5.7 local con Docker..."
docker compose -f "$COMPOSE_FILE" up -d

CONTAINER_NAME="${DOCKER_MYSQL57_CONTAINER_NAME:-pgina-mysql57-local}"

echo "[INFO] Esperando estado healthy del contenedor: $CONTAINER_NAME"
for intento in $(seq 1 30); do
  estado=$(docker inspect --format='{{.State.Health.Status}}' "$CONTAINER_NAME" 2>/dev/null || true)
  if [ "$estado" = "healthy" ]; then
    echo "[OK] MySQL 5.7 listo en 127.0.0.1:${DOCKER_MYSQL57_PORT:-3307}"
    exit 0
  fi
  sleep 2
done

echo "[ERROR] El contenedor no alcanzó estado healthy a tiempo."
docker logs "$CONTAINER_NAME" --tail 50
exit 1
