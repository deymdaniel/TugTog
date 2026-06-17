#!/bin/bash
# scripts/test-real-webhooks.sh
# Coordinated script for live webhook integration testing using ngrok.

set -euo pipefail

# Parse command line options
MODE=""
while [[ $# -gt 0 ]]; do
  case $1 in
    --xendit)
      MODE="xendit"
      shift
      ;;
    --lalamove)
      MODE="lalamove"
      shift
      ;;
    *)
      echo "Unknown option: $1"
      exit 1
      ;;
  esac
done


# Ensure we run from the project root
cd "$(dirname "$0")/.."

# Temporary files
NGROK_LOG=$(mktemp)
CALLBACK_RES=$(mktemp)
INV_RES_FILE=$(mktemp)

SPAWNED_NGROK=false
NGROK_PID=""

cleanup() {
  if [ "$SPAWNED_NGROK" = true ] && [ -n "$NGROK_PID" ]; then
    echo "Stopping background ngrok process..."
    kill "$NGROK_PID" 2>/dev/null || true
  fi
  # Clean up temporary files
  rm -f "$NGROK_LOG" "$CALLBACK_RES" "$INV_RES_FILE"
}
trap cleanup EXIT INT TERM

# Color variables for rich aesthetic output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
MAGENTA='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0;37m' # No Color
BOLD='\033[1m'

echo -e "${CYAN}========================================================================${NC}"
echo -e "${CYAN}${BOLD}                 TugTog Webhook Live Test Coordinator${NC}"
echo -e "${CYAN}========================================================================${NC}"
echo ""

# Helper function to load environment variables safely
load_env() {
  local env_file="$1"
  if [ -f "$env_file" ]; then
    echo -e "  ${BLUE}i${NC} Loading variables from $env_file..."
    while IFS= read -r line || [ -n "$line" ]; do
      # Trim leading/trailing whitespace
      line=$(echo "$line" | xargs 2>/dev/null || echo "$line")
      # Skip comments and empty lines
      [[ "$line" =~ ^# ]] && continue
      [[ -z "$line" ]] && continue
      # Parse key and value
      if [[ "$line" =~ ^([^=]+)=(.*)$ ]]; then
        local key="${BASH_REMATCH[1]}"
        local val="${BASH_REMATCH[2]}"
        # Strip outer quotes if present
        val="${val#\"}"
        val="${val%\"}"
        val="${val#\'}"
        val="${val%\'}"
        export "$key"="$val"
      fi
    done < "$env_file"
  fi
}

# 1. Environment & Dependency Checks
echo -e "${BOLD}[1/5] Checking environment and dependencies...${NC}"

# Check Supabase status
if ! supabase status >/dev/null 2>&1; then
  echo -e "${RED}Error: Local Supabase environment is not running.${NC}"
  echo -e "Please start it using ${YELLOW}supabase start${NC} in your terminal."
  exit 1
fi
echo -e "  ${GREEN}✓${NC} Local Supabase environment is running."

# Load environment variables
load_env ".env"
load_env "supabase/.env"

# Ensure XENDIT_SECRET_KEY is loaded
XENDIT_SECRET_KEY=${XENDIT_SECRET_KEY:-""}
if [ -z "$XENDIT_SECRET_KEY" ]; then
  echo -e "${YELLOW}Warning: XENDIT_SECRET_KEY not found in env files.${NC}"
  read -sp "Please enter your Xendit Secret Key (starts with xnd_): " XENDIT_SECRET_KEY
  echo ""
  export XENDIT_SECRET_KEY
fi

# Ensure XENDIT_WEBHOOK_TOKEN is loaded
XENDIT_WEBHOOK_TOKEN=${XENDIT_WEBHOOK_TOKEN:-""}
if [ -z "$XENDIT_WEBHOOK_TOKEN" ]; then
  echo -e "${YELLOW}Warning: XENDIT_WEBHOOK_TOKEN not found in env files.${NC}"
  read -sp "Please enter your Xendit Webhook Callback Token: " XENDIT_WEBHOOK_TOKEN
  echo ""
  export XENDIT_WEBHOOK_TOKEN
fi

# Check for ngrok
if ! command -v ngrok >/dev/null 2>&1; then
  echo -e "${RED}Error: 'ngrok' is not installed.${NC}"
  echo -e "Please install it (e.g., ${YELLOW}brew install ngrok${NC}) and configure your auth token."
  exit 1
fi
echo -e "  ${GREEN}✓${NC} ngrok command found."

echo ""

# 2. Ngrok Tunnel Management
echo -e "${BOLD}[2/5] Setting up ngrok tunnel...${NC}"

# Check if ngrok is already running and expose a tunnel
NGROK_URL=""
if curl -s http://127.0.0.1:4040/api/tunnels >/dev/null 2>&1; then
  echo -e "  ${BLUE}i${NC} Active ngrok agent detected on local API port 4040."
  if command -v jq >/dev/null 2>&1; then
    NGROK_URL=$(curl -s http://127.0.0.1:4040/api/tunnels | jq -r '.tunnels[0].public_url // empty')
  else
    NGROK_URL=$(curl -s http://127.0.0.1:4040/api/tunnels | grep -o '"public_url":"[^"]*' | head -n1 | sed 's/"public_url":"//' || true)
  fi
  if [ -n "$NGROK_URL" ] && [ "$NGROK_URL" != "null" ]; then
    echo -e "  ${GREEN}✓${NC} Reused existing tunnel URL: ${CYAN}${NGROK_URL}${NC}"
  fi
fi

SPAWNED_NGROK=false
if [ -z "$NGROK_URL" ] || [ "$NGROK_URL" = "null" ]; then
  echo -e "Do you want this script to spin up a background ngrok tunnel on port 54321?"
  echo -e "  1) Yes, spin up a background tunnel automatically (requires ngrok auth token configured)"
  echo -e "  2) No, I will run ngrok myself and input the URL"
  read -p "Choose an option (1-2): " NGROK_OPT

  if [ "$NGROK_OPT" = "1" ]; then
    echo -e "Starting ngrok on port 54321 in the background..."
    # Spin up ngrok in background redirecting output
    ngrok http 54321 > "$NGROK_LOG" 2>&1 &
    NGROK_PID=$!
    SPAWNED_NGROK=true
    
    echo -e "Waiting for tunnel initialization..."
    sleep 3
    
    if command -v jq >/dev/null 2>&1; then
      NGROK_URL=$(curl -s http://127.0.0.1:4040/api/tunnels | jq -r '.tunnels[0].public_url // empty')
    else
      NGROK_URL=$(curl -s http://127.0.0.1:4040/api/tunnels | grep -o '"public_url":"[^"]*' | head -n1 | sed 's/"public_url":"//' || true)
    fi
    
    if [ -z "$NGROK_URL" ] || [ "$NGROK_URL" = "null" ]; then
      echo -e "${RED}Error: Failed to retrieve ngrok public URL from local API.${NC}"
      echo -e "Check the log file: ${YELLOW}$NGROK_LOG${NC}"
      if [ "$SPAWNED_NGROK" = true ]; then kill "$NGROK_PID" 2>/dev/null || true; fi
      exit 1
    fi
    echo -e "  ${GREEN}✓${NC} ngrok tunnel running at: ${CYAN}${NGROK_URL}${NC}"
  else
    read -p "Please enter your running ngrok public URL (e.g., https://xxxx.ngrok-free.app): " USER_URL
    NGROK_URL=$USER_URL
  fi
fi

# Strip trailing slash from NGROK_URL if present
NGROK_URL="${NGROK_URL%/}"

echo ""

# 3. Webhook Registration Instructions & Actions
echo -e "${BOLD}[3/5] Webhook Registration Settings${NC}"
XENDIT_WEBHOOK_URL="${NGROK_URL}/functions/v1/checkout-webhook"
LALAMOVE_WEBHOOK_URL="${NGROK_URL}/functions/v1/lalamove-webhook"

echo -e "Your local Supabase webhook endpoints are exposed via:"
echo -e "  • ${BOLD}Xendit Callback:${NC} ${GREEN}${XENDIT_WEBHOOK_URL}${NC}"
echo -e "  • ${BOLD}Lalamove Webhook:${NC} ${GREEN}${LALAMOVE_WEBHOOK_URL}${NC}"
echo ""

echo -e "Would you like to programmatically register this checkout webhook URL in your Xendit Sandbox account?"
echo -e "  (This calls the Xendit /callback_urls/invoice endpoint using your test secret key)"
echo -e "  1) Yes, update Xendit sandbox callback URL automatically"
echo -e "  2) No, I will register callback URLs manually in my developer dashboards"
if [ -n "$MODE" ]; then
  if [ "$MODE" = "xendit" ]; then
    CALLBACK_OPT="1"
    echo -e "Mode --xendit specified: automatically registering Xendit callback."
  else
    CALLBACK_OPT="2"
    echo -e "Mode --lalamove specified: skipping Xendit callback registration."
  fi
else
  read -p "Choose an option (1-2): " CALLBACK_OPT
fi

if [ "$CALLBACK_OPT" = "1" ]; then
  echo -e "Updating Xendit Invoice Callback URL..."
  HTTP_RES=$(curl -s -w "%{http_code}" -o "$CALLBACK_RES" -X POST "https://api.xendit.co/callback_urls/invoice" \
    -u "$XENDIT_SECRET_KEY:" \
    -H "Content-Type: application/json" \
    -d "{\"url\": \"$XENDIT_WEBHOOK_URL\"}")
  
  if [ "$HTTP_RES" = "200" ] || [ "$HTTP_RES" = "201" ]; then
    echo -e "  ${GREEN}✓${NC} Programmatically updated Xendit Invoice Callback URL to: ${XENDIT_WEBHOOK_URL}"
  else
    echo -e "  ${RED}✗${NC} Xendit API failed with HTTP status: $HTTP_RES"
    echo -e "  Response: $(cat "$CALLBACK_RES" 2>/dev/null || echo 'Unknown')"
    echo -e "  Please configure it manually in the Xendit Developer Dashboard."
  fi
else
  echo -e "Please configure them manually:"
  echo -e "  - ${BOLD}Xendit Dashboard:${NC} Go to Settings > Developers > Webhooks."
  echo -e "    Set ${YELLOW}Invoice Paid / Expired URL${NC} to ${CYAN}${XENDIT_WEBHOOK_URL}${NC}"
  echo -e "    Ensure the Callback Token matches: ${MAGENTA}${XENDIT_WEBHOOK_TOKEN}${NC}"
  echo -e "  - ${BOLD}Lalamove Partner Portal:${NC} Go to Developer Settings > Webhooks."
  echo -e "    Set ${YELLOW}Delivery Status Updates URL${NC} to ${CYAN}${LALAMOVE_WEBHOOK_URL}${NC}"
fi

echo ""

# 4. Local Server Warning
echo -e "${BOLD}[4/5] Check local functions server status${NC}"
echo -e "Ensure your local Supabase edge functions are running by executing this in another terminal:"
echo -e "  ${CYAN}supabase functions serve --env-file supabase/.env${NC}"
echo ""

# 5. Trigger Sandbox Checkout / Webhook Verification
echo -e "${BOLD}[5/5] Verify and Test Webhook Flows${NC}"
echo -e "Select how you would like to test the live webhook connection:"
echo -e "  1) Run a full end-to-end checkout flow from the Flutter Mobile App"
echo -e "  2) Programmatically trigger a sandbox checkout invoice from this script"
echo -e "  3) Bypassing: Exit script and leave ngrok running"
if [ -n "$MODE" ]; then
  if [ "$MODE" = "xendit" ]; then
    TEST_OPT="2"
    echo -e "Mode --xendit specified: automatically choosing Option 2 (Trigger sandbox checkout invoice)."
  else
    TEST_OPT="1"
    echo -e "Mode --lalamove specified: automatically choosing Option 1 (Manual mobile app checkout testing)."
  fi
else
  read -p "Choose an option (1-3): " TEST_OPT
fi

if [ "$TEST_OPT" = "1" ]; then
  echo -e "========================================================================"
  echo -e "  ${BLUE}Instructions for Mobile App testing:${NC}"
  echo -e "  1. Run the Flutter mobile app locally."
  echo -e "  2. Complete a checkout process for a listing (make sure local server is running)."
  echo -e "  3. When redirected to the Xendit payment screen, pay it via Sandbox payment method."
  echo -e "  4. Xendit sandbox will dispatch a webhook to: ${CYAN}${XENDIT_WEBHOOK_URL}${NC}"
  echo -e "  5. Watch the local console of your ${YELLOW}supabase functions serve${NC}."
  echo -e "========================================================================"
elif [ "$TEST_OPT" = "2" ]; then
  # Try to find a real pending order ID from local DB
  ORDER_ID=""
  echo -e "Checking local database for recent orders in 'pending_payment' status..."
  
  if DB_RES=$(supabase db query "SELECT id::text FROM public.orders WHERE status = 'pending_payment' ORDER BY created_at DESC LIMIT 1;" 2>/dev/null); then
    # Parse UUID out of SQL JSON result
    if command -v jq >/dev/null 2>&1; then
      ORDER_ID=$(echo "$DB_RES" | jq -r '.rows[0].id // empty' 2>/dev/null || true)
    else
      ORDER_ID=$(echo "$DB_RES" | grep -oE '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}' | head -n1 || true)
    fi
  fi
  
  USE_DUMMY=false
  if [ -n "$ORDER_ID" ] && [ "$ORDER_ID" != "null" ]; then
    echo -e "  Found pending Order ID: ${GREEN}${ORDER_ID}${NC}"
    echo -e "  Use this order ID for testing?"
    echo -e "    1) Yes"
    echo -e "    2) No, use a dummy UUID"
    read -p "Select (1-2): " ORDER_OPT
    if [ "$ORDER_OPT" = "2" ]; then
      USE_DUMMY=true
    fi
  else
    echo -e "  No pending payment orders found in local database."
    USE_DUMMY=true
  fi
  
  if [ "$USE_DUMMY" = true ]; then
    # Generate a dummy UUID
    if command -v uuidgen >/dev/null 2>&1; then
      ORDER_ID=$(uuidgen | tr '[:upper:]' '[:lower:]')
    else
      ORDER_ID="e414c810-bb22-491b-b78f-bf2a99d98e72"
    fi
    echo -e "  Using dummy/mock Order UUID: ${YELLOW}${ORDER_ID}${NC}"
    echo -e "  ${YELLOW}Note:${NC} The webhook will succeed network-wise and pass signature validation,"
    echo -e "        but will print an 'ignored' status because this ID is not in the database."
  fi
  
  # Trigger invoice creation in Xendit sandbox
  echo -e "Creating Xendit Sandbox Invoice..."
  INV_PAYLOAD=$(cat <<EOF
{
  "external_id": "$ORDER_ID",
  "amount": 1250.00,
  "payer_email": "tester_buyer@tugtog.com",
  "description": "TugTog Sandbox Webhook Test Invoice",
  "currency": "PHP",
  "invoice_duration": 600
}
EOF
)

  HTTP_RES=$(curl -s -w "%{http_code}" -o "$INV_RES_FILE" -X POST "https://api.xendit.co/v2/invoices" \
    -u "$XENDIT_SECRET_KEY:" \
    -H "Content-Type: application/json" \
    -d "$INV_PAYLOAD")

  if [ "$HTTP_RES" = "200" ] || [ "$HTTP_RES" = "201" ]; then
    if command -v jq >/dev/null 2>&1; then
      INVOICE_URL=$(jq -r '.invoice_url' "$INV_RES_FILE")
      INVOICE_ID=$(jq -r '.id' "$INV_RES_FILE")
    else
      INVOICE_URL=$(grep -o '"invoice_url":"[^"]*' "$INV_RES_FILE" | head -n1 | sed 's/"invoice_url":"//' || true)
      INVOICE_ID=$(grep -o '"id":"[^"]*' "$INV_RES_FILE" | head -n1 | sed 's/"id":"//' || true)
    fi
    
    echo -e "\n${GREEN}✓ Xendit Sandbox Invoice Created Successfully!${NC}"
    echo -e "  • Invoice ID: ${CYAN}${INVOICE_ID}${NC}"
    echo -e "  • Pay Link:   ${GREEN}${INVOICE_URL}${NC}"
    echo ""
    echo -e "========================================================================"
    echo -e "  ${BOLD}INSTRUCTIONS:${NC}"
    echo -e "  1. Copy the Pay Link above and open it in your browser."
    echo -e "  2. Choose a payment method (e.g., GCash/Maya) and complete payment."
    echo -e "  3. Xendit will send a real webhook request via ngrok to:"
    echo -e "     ${CYAN}${XENDIT_WEBHOOK_URL}${NC}"
    echo -e "  4. Check the logs of your local ${YELLOW}supabase functions serve${NC}."
    
    if [ "$USE_DUMMY" = false ]; then
      echo -e "  5. Press ENTER once paid to verify the database state update."
      read -p "Press ENTER to verify order status..."
      
      DB_VERIFY=$(supabase db query "SELECT id::text, status, updated_at FROM public.orders WHERE id = '$ORDER_ID';" 2>/dev/null || true)
      echo -e "\nDatabase order record status:"
      echo -e "$DB_VERIFY"
    else
      echo -e "  5. Note: Since a dummy Order ID was used, the local webhook logs will show:"
      echo -e "     ${YELLOW}Ignoring webhook event: Order e414c... not found${NC} or similar."
    fi
    echo -e "========================================================================"
  else
    echo -e "  ${RED}✗ Failed to create invoice in Xendit Sandbox API. Status: $HTTP_RES${NC}"
    echo -e "  Response: $(cat "$INV_RES_FILE" 2>/dev/null || echo 'Unknown')"
  fi
fi

# Clean up ngrok if spawned
if [ "$SPAWNED_NGROK" = true ]; then
  echo ""
  echo -e "The background ngrok process is running with PID: ${NGROK_PID}"
  read -p "Would you like to kill the background ngrok process now? (y/n): " KILL_NGROK
  if [ "$KILL_NGROK" = "y" ] || [ "$KILL_NGROK" = "Y" ]; then
    kill "$NGROK_PID" 2>/dev/null || true
    echo -e "${GREEN}✓ ngrok tunnel terminated.${NC}"
  else
    echo -e "${YELLOW}i ngrok tunnel left running at: ${NGROK_URL}${NC}"
    echo -e "  You can stop it manually by running: ${YELLOW}kill $NGROK_PID${NC}"
    SPAWNED_NGROK=false
  fi
fi

echo -e "\n${CYAN}Webhook testing helper completed.${NC}"
