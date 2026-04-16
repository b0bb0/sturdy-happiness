#!/bin/bash
# ── SpectraPRO Backup Script ────────────────────────────────────────
# Automated backup script for production databases and volumes
# Usage: ./scripts/backup.sh [--retention-days 7]
# ────────────────────────────────────────────────────────────────────

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
BACKUP_DIR="${BACKUP_DIR:-$PROJECT_ROOT/backups}"
RETENTION_DAYS="${1:-7}"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "🔄 SpectraPRO Backup Script"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

# Check if Docker is running
if ! docker info > /dev/null 2>&1; then
    echo -e "${RED}❌ Docker is not running${NC}"
    exit 1
fi

# Check if services are running
if ! docker-compose -f "$PROJECT_ROOT/docker-compose.yml" ps | grep -q "Up"; then
    echo -e "${YELLOW}⚠️  Warning: Services may not be running${NC}"
fi

# Create backup directory
mkdir -p "$BACKUP_DIR"
echo "📁 Backup directory: $BACKUP_DIR"

# ── Backup PostgreSQL Database ──────────────────────────────────────
echo ""
echo "🗄️  Backing up PostgreSQL database..."

DB_BACKUP="$BACKUP_DIR/postgres_${TIMESTAMP}.sql"
if docker-compose -f "$PROJECT_ROOT/docker-compose.yml" exec -T postgres pg_dump -U spectra spectra_platform > "$DB_BACKUP" 2>/dev/null; then
    DB_SIZE=$(du -h "$DB_BACKUP" | cut -f1)
    echo -e "${GREEN}✓${NC} Database backup created: $(basename "$DB_BACKUP") (${DB_SIZE})"

    # Compress the backup
    gzip "$DB_BACKUP"
    COMPRESSED_SIZE=$(du -h "${DB_BACKUP}.gz" | cut -f1)
    echo -e "${GREEN}✓${NC} Compressed: ${COMPRESSED_SIZE}"
else
    echo -e "${RED}❌ Database backup failed${NC}"
    exit 1
fi

# ── Backup Docker Volumes ───────────────────────────────────────────
echo ""
echo "💾 Backing up Docker volumes..."

# Backup caddy_data (TLS certificates)
CADDY_BACKUP="$BACKUP_DIR/caddy_data_${TIMESTAMP}.tar.gz"
if docker run --rm -v spectrapro_caddy_data:/data -v "$BACKUP_DIR":/backup alpine tar czf /backup/$(basename "$CADDY_BACKUP") -C /data . 2>/dev/null; then
    CADDY_SIZE=$(du -h "$CADDY_BACKUP" | cut -f1)
    echo -e "${GREEN}✓${NC} Caddy data backup: $(basename "$CADDY_BACKUP") (${CADDY_SIZE})"
else
    echo -e "${YELLOW}⚠️  Caddy data backup failed (may not exist yet)${NC}"
fi

# Backup scanner_data
SCANNER_BACKUP="$BACKUP_DIR/scanner_data_${TIMESTAMP}.tar.gz"
if docker run --rm -v spectrapro_scanner_data:/data -v "$BACKUP_DIR":/backup alpine tar czf /backup/$(basename "$SCANNER_BACKUP") -C /data . 2>/dev/null; then
    SCANNER_SIZE=$(du -h "$SCANNER_BACKUP" | cut -f1)
    echo -e "${GREEN}✓${NC} Scanner data backup: $(basename "$SCANNER_BACKUP") (${SCANNER_SIZE})"
else
    echo -e "${YELLOW}⚠️  Scanner data backup skipped (volume may be empty)${NC}"
fi

# ── Backup Configuration Files ─────────────────────────────────────
echo ""
echo "⚙️  Backing up configuration files..."

CONFIG_BACKUP="$BACKUP_DIR/config_${TIMESTAMP}.tar.gz"
tar czf "$CONFIG_BACKUP" -C "$PROJECT_ROOT" \
    docker-compose.yml \
    Caddyfile \
    .env.production \
    platform/backend/prisma/schema.prisma \
    2>/dev/null || true

if [ -f "$CONFIG_BACKUP" ]; then
    CONFIG_SIZE=$(du -h "$CONFIG_BACKUP" | cut -f1)
    echo -e "${GREEN}✓${NC} Configuration backup: $(basename "$CONFIG_BACKUP") (${CONFIG_SIZE})"
fi

# ── Cleanup Old Backups ─────────────────────────────────────────────
echo ""
echo "🧹 Cleaning up old backups (retention: $RETENTION_DAYS days)..."

DELETED_COUNT=0
while IFS= read -r -d '' backup; do
    rm -f "$backup"
    ((DELETED_COUNT++))
done < <(find "$BACKUP_DIR" -name "*.sql.gz" -o -name "*.tar.gz" -type f -mtime +$RETENTION_DAYS -print0)

if [ $DELETED_COUNT -gt 0 ]; then
    echo -e "${GREEN}✓${NC} Deleted $DELETED_COUNT old backup(s)"
else
    echo "No old backups to delete"
fi

# ── Backup Summary ──────────────────────────────────────────────────
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "✅ Backup completed successfully"
echo ""
echo "📊 Backup Summary:"
ls -lh "$BACKUP_DIR" | grep "$TIMESTAMP" | awk '{print "   " $9 " (" $5 ")"}'
echo ""
TOTAL_SIZE=$(du -sh "$BACKUP_DIR" | cut -f1)
echo "   Total backup size: $TOTAL_SIZE"
echo "   Retention policy: $RETENTION_DAYS days"
echo ""
echo "📝 To restore from backup:"
echo "   Database: gunzip -c $BACKUP_DIR/postgres_${TIMESTAMP}.sql.gz | docker-compose exec -T postgres psql -U spectra spectra_platform"
echo "   Volumes: docker run --rm -v spectrapro_caddy_data:/data -v $BACKUP_DIR:/backup alpine tar xzf /backup/caddy_data_${TIMESTAMP}.tar.gz -C /data"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
