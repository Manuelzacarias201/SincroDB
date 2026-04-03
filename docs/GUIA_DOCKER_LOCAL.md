# Guía Docker Local MySQL 5.7

## Objetivo
Levantar una base local MySQL 5.7 en contenedor para cumplir el requisito del profesor, aunque el host tenga MySQL 8.

## Requisitos
- Docker
- Docker Compose plugin (`docker compose`)

## Arranque automático
Desde la raíz del proyecto:

```bash
bash scripts/start_local_mysql57_docker.sh
```

Esto crea y levanta el contenedor, espera estado `healthy` e inicializa automáticamente el esquema local con:
- `sql/01_setup_local_mysql57.sql`
- `docker/mysql57/init/00_docker_grants.sql`

## Datos de conexión local
- Host: `127.0.0.1`
- Puerto: `3307`
- Usuario: `pgina`
- Password: `pgina`
- DB: `pgina_auth`

## Verificación
```bash
mysql -h 127.0.0.1 -P 3307 -u pgina -ppgina -e "SELECT VERSION();" pgina_auth
```

## Apagar contenedor
```bash
bash scripts/stop_local_mysql57_docker.sh
```

## Reset completo (borra datos locales)
```bash
bash scripts/reset_local_mysql57_docker.sh
```

## Integración con sincronización
El script `scripts/sync_pgina.py` toma variables de entorno y usa por defecto:
- `DB_LOCAL_HOST=127.0.0.1`
- `DB_LOCAL_PORT=3307`

Puedes ajustar valores en `config/.env`.
