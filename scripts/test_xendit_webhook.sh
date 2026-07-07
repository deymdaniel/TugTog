#!/bin/bash

if [ -z "$1" ]; then
  echo "Usage: ./test_xendit_webhook.sh <order_id_from_database>"
  echo "Example: ./test_xendit_webhook.sh 123e4567-e89b-12d3-a456-426614174000"
  exit 1
fi

ORDER_ID=$1
INVOICE_ID="mock_inv_$(date +%s)"

PAYLOAD=$(cat <<EOF
{
  "id": "$INVOICE_ID",
  "external_id": "$ORDER_ID",
  "user_id": "5f8fdf2b3a042900223b2b93",
  "status": "PAID",
  "merchant_name": "TugTog",
  "amount": 1000,
  "paid_amount": 1000,
  "bank_code": "GCASH",
  "paid_at": "$(date -u +'%Y-%m-%dT%H:%M:%S.000Z')",
  "payer_email": "buyer@tugtog.com",
  "description": "Mock Xendit Payment",
  "created": "$(date -u +'%Y-%m-%dT%H:%M:%S.000Z')",
  "updated": "$(date -u +'%Y-%m-%dT%H:%M:%S.000Z')",
  "currency": "PHP",
  "payment_channel": "GCASH",
  "payment_destination": "09999999999"
}
EOF
)

echo "Sending Xendit Webhook (PAID) for Order ID: $ORDER_ID"

curl -i -X POST http://127.0.0.1:54321/functions/v1/checkout-webhook \
  -H "Content-Type: application/json" \
  -H "x-callback-token: mock_xendit_webhook_token" \
  -d "$PAYLOAD"
