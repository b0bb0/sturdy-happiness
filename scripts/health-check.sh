#!/bin/bash
# ── SpectraPRO Health Check Script ──────────────────────────────────
# Monitors application health and sends alerts if issues detected
# Usage: ./scripts/health-check.sh [--verbose]
# Can be run via cron: */5 * * * * /path/to/health-check.sh
# ────────────────────────────────────────────────────────────────────

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
VERBOSE="${1:-false}"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

# Counters
CHECKS_PASSED=0
CHECKS_FAILED=0
WARNINGS=0

check_pass() {
    ((CHECKS_PASSED++))
    echo -e "${GREEN}✓${NC} $1"
}

check_fail() {
    ((CHECKS_FAILED++))
    echo -e "${RED}✗${NC} $1"
}

check_warn() {
    ((WARNINGS++))
    echo -e "${YELLOW}⚠${NC} $1"
}

echo "Starting SpectraPRO health checks..."
echo ""

# Check Docker
if docker info > /dev/null 2>&1; then
    check_pass "Docker daemon running"
else
    check_fail "Docker daemon not running"
    exit 1
fi

# Check containers
for container in postgres backend frontend caddy; do
    if docker-compose -f "$PROJECT_ROOT/docker-compose.yml" ps 2>/dev/null | grep -q "$container.*Up"; then
        check_pass "Container '$container' running"
    else
        check_fail "Container '$container' not running"
    fi
done

# Backend API health
if curl -sf http://localhost/api/health > /dev/null 2>&1; then
    check_pass "Backend API responding"
else
    check_fail "Backend API not responding"
fi

# Frontend availability
HTTP_CODE=$(curl -sf -o /dev/null -w "%{http_code}" http://localhost 2>/dev/null || echo "000")
if [ "$HTTP_CODE" = "200" ] || [ "$HTTP_CODE" = "301" ]; then
    check_pass "Frontend accessible (HTTP $HTTP_CODE)"
else
    check_fail "Frontend returned HTTP $HTTP_CODE"
fi

# Summary
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo -e "Passed: ${GREEN}$CHECKS_PASSED${NC} | Warnings: ${YELLOW}$WARNINGS${NC} | Failed: ${RED}$CHECKS_FAILED${NC}"

if [ $CHECKS_FAILED -gt 0 ]; then
    echo -e "${RED}❌ Health check FAILED${NC}"
    exit 1
else
    echo -e "${GREEN}✅ All checks passed${NC}"
    exit 0
fi
