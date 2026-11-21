#!/bin/sh
set -e

echo "============================================"
echo " NusaGizi Backend — Entrypoint"
echo " Environment: ${APP_ENV:-production}"
echo "============================================"

# Validate required environment variable
if [ -z "$DATABASE_URL" ]; then
  echo "[ERROR] DATABASE_URL is not set. Exiting."
  exit 1
fi

# Wait for PostgreSQL to be ready (secondary check after healthcheck)
# Uses a TCP connection check — no PostgreSQL client required
echo "[1/3] Waiting for database to be ready..."

# Extract host and port from DATABASE_URL (format: postgres://user:pass@host:port/db)
DB_HOST=$(echo "$DATABASE_URL" | sed -E 's|.*@([^:/]+).*|\1|')
DB_PORT=$(echo "$DATABASE_URL" | sed -E 's|.*@[^:]+:([0-9]+).*|\1|')
DB_PORT=${DB_PORT:-5432}

MAX_RETRIES=30
RETRY=0
until nc -z "$DB_HOST" "$DB_PORT" 2>/dev/null || [ $RETRY -ge $MAX_RETRIES ]; do
  RETRY=$((RETRY + 1))
  echo "  Attempt $RETRY/$MAX_RETRIES — retrying in 2s..."
  sleep 2
done

if [ $RETRY -ge $MAX_RETRIES ]; then
  echo "[ERROR] Database did not become ready in time. Exiting."
  exit 1
fi
echo "  Database is ready."

# Run database migrations
echo "[2/3] Running database migrations..."

# Temporarily disable exit on error for migration handling
set +e

# Check current migration version
CURRENT_VERSION=$(migrate -path /app/migrations -database "$DATABASE_URL" version 2>&1)
VERSION_CHECK_EXIT=$?

if [ $VERSION_CHECK_EXIT -eq 0 ]; then
  echo "  Current migration version: $CURRENT_VERSION"
else
  echo "  [WARNING] Could not read current version: $CURRENT_VERSION"
fi

# Run migrations
MIGRATION_OUTPUT=$(migrate -path /app/migrations -database "$DATABASE_URL" up 2>&1)
MIGRATION_EXIT_CODE=$?

# Re-enable exit on error
set -e

if [ $MIGRATION_EXIT_CODE -eq 0 ]; then
  echo "  Migrations applied successfully."
else
  echo "  [WARNING] Migration command exited with code $MIGRATION_EXIT_CODE"
  echo "  Output: $MIGRATION_OUTPUT"
  
  # Check final database version to verify state
  FINAL_VERSION=$(migrate -path /app/migrations -database "$DATABASE_URL" version 2>/dev/null || echo "unknown")
  
  if [ "$FINAL_VERSION" != "unknown" ] && [ "$FINAL_VERSION" != "error" ]; then
    echo "  Database is at version $FINAL_VERSION - proceeding anyway"
    echo "  [INFO] This warning may be due to migrate tool compatibility issues."
    echo "  [INFO] If you see this repeatedly, check migration files integrity."
  else
    echo "  [ERROR] Migration failed and database state is unclear."
    echo "  [ERROR] Cannot proceed safely. Please check database and migrations manually."
    exit 1
  fi
fi

# Start server
echo "[3/3] Starting server..."

if [ "${APP_ENV}" = "staging" ]; then
  echo "  Mode: STAGING"
else
  echo "  Mode: PRODUCTION"
fi

exec ./server
