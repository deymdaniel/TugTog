#!/bin/bash
# scripts/deploy-check.sh
# Pre-flight validator script to ensure production readiness.

set -euo pipefail

# Work from project root
cd "$(dirname "$0")/.."

# Color variables for rich aesthetics
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0;37m' # No Color
BOLD='\033[1m'

echo -e "${CYAN}========================================================================${NC}"
echo -e "${CYAN}${BOLD}                     TugTog Production Pre-flight Check${NC}"
echo -e "${CYAN}========================================================================${NC}"
echo ""

# 1. Check Git status for uncommitted database migrations or Edge functions
echo -e "${BOLD}[1/5] Checking Git Status for uncommitted migration/function files...${NC}"
UNCOMMITTED_MIGRATIONS=$(git status --porcelain supabase/migrations/ 2>/dev/null || true)
UNCOMMITTED_FUNCTIONS=$(git status --porcelain supabase/functions/ 2>/dev/null || true)

if [ -n "$UNCOMMITTED_MIGRATIONS" ]; then
  echo -e "  ${RED}✗ Error: You have uncommitted files in supabase/migrations/:${NC}"
  echo "$UNCOMMITTED_MIGRATIONS"
  exit 1
fi

if [ -n "$UNCOMMITTED_FUNCTIONS" ]; then
  echo -e "  ${RED}✗ Error: You have uncommitted files in supabase/functions/:${NC}"
  echo "$UNCOMMITTED_FUNCTIONS"
  exit 1
fi
echo -e "  ${GREEN}✓ No uncommitted migrations or Edge functions found.${NC}\n"

# 2. Check Environment production files and search for placeholders
echo -e "${BOLD}[2/5] Validating Production Environment configs...${NC}"
if [ ! -f .env.production ]; then
  echo -e "  ${RED}✗ Error: .env.production is missing at root.${NC}"
  exit 1
fi

if [ ! -f supabase/.env.production ]; then
  echo -e "  ${RED}✗ Error: supabase/.env.production is missing.${NC}"
  exit 1
fi

# Search for placeholder values
PLACEHOLDERS_ROOT=$(grep -i "_PLACEHOLDER" .env.production || true)
PLACEHOLDERS_DB=$(grep -i "your-production-ref" .env.production || true)
PLACEHOLDERS_SUB=$(grep -i "_PLACEHOLDER" supabase/.env.production || true)

if [ -n "$PLACEHOLDERS_ROOT" ] || [ -n "$PLACEHOLDERS_DB" ] || [ -n "$PLACEHOLDERS_SUB" ]; then
  echo -e "  ${RED}✗ Error: Found production config placeholders! Please configure real values before deploying.${NC}"
  [ -n "$PLACEHOLDERS_ROOT" ] && echo -e "  In .env.production:\n${YELLOW}$PLACEHOLDERS_ROOT${NC}"
  [ -n "$PLACEHOLDERS_DB" ] && echo -e "  In .env.production:\n${YELLOW}$PLACEHOLDERS_DB${NC}"
  [ -n "$PLACEHOLDERS_SUB" ] && echo -e "  In supabase/.env.production:\n${YELLOW}$PLACEHOLDERS_SUB${NC}"
  exit 1
fi
echo -e "  ${GREEN}✓ Production environment files validated with no placeholders.${NC}\n"

# 3. Run Deno compile check on Edge functions
echo -e "${BOLD}[3/5] Running Deno type checks on Edge Functions...${NC}"
if command -v deno >/dev/null 2>&1; then
  for func in cancel-order checkout-session checkout-webhook discogs-fallback dispatch-lalamove dispute-cleanup lalamove-quote lalamove-webhook; do
    echo "    Checking $func..."
    if ! deno cache "supabase/functions/$func/index.ts" 2>/dev/null; then
      echo -e "  ${RED}✗ Error: Deno compilation/type check failed for $func.${NC}"
      exit 1
    fi
  done
  echo -e "  ${GREEN}✓ All Edge Functions passed Deno compile checks.${NC}\n"
else
  echo -e "  ${YELLOW}i Deno CLI not found. Skipping Deno compilation checks.${NC}\n"
fi

# 4. Run full webhook Tier 1 simulated lifecycle tests
echo -e "${BOLD}[4/5] Executing Webhook Tier 1 Simulation Test Harness...${NC}"
if ! ./scripts/test-order-lifecycle.sh; then
  echo -e "  ${RED}✗ Error: Webhook Tier 1 simulation tests failed.${NC}"
  exit 1
fi
echo -e "  ${GREEN}✓ All webhook simulation tests passed.${NC}\n"

# 5. Run Flutter client unit tests
echo -e "${BOLD}[5/5] Running Flutter Client Unit Tests...${NC}"
if ! flutter test; then
  echo -e "  ${RED}✗ Error: Flutter client unit tests failed.${NC}"
  exit 1
fi
echo -e "  ${GREEN}✓ All Flutter tests passed.${NC}\n"

echo -e "${CYAN}========================================================================${NC}"
echo -e "${GREEN}${BOLD}             ✓ SUCCESS: All pre-flight deployment checks passed!${NC}"
echo -e "${CYAN}========================================================================${NC}"
exit 0
