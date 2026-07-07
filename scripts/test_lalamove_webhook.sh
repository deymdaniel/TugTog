#!/bin/bash

# Ensure an order ID is provided
if [ -z "$1" ]; then
  echo "Usage: ./test_lalamove_webhook.sh <lalamove_order_id> <status_or_event>"
  echo "Example: ./test_lalamove_webhook.sh 123456 EXPIRED"
  echo "Example: ./test_lalamove_webhook.sh 123456 DRIVER_ASSIGNED"
  exit 1
fi

LALAMOVE_ORDER_ID=$1
EVENT=$2

if [ "$EVENT" = "DRIVER_ASSIGNED" ]; then
  PAYLOAD=$(cat <<EOF
{
  "eventType": "DRIVER_ASSIGNED",
  "data": {
    "order": {
      "orderId": "$LALAMOVE_ORDER_ID",
      "driverId": "DRV-999",
      "driver": {
        "name": "Juan Dela Cruz",
        "phone": "+639170000000",
        "plateNumber": "ABC-1234"
      }
    }
  }
}
EOF
)
else
  # Default to ORDER_STATUS_CHANGED for statuses like COMPLETED, EXPIRED, etc.
  PAYLOAD=$(cat <<EOF
{
  "eventType": "ORDER_STATUS_CHANGED",
  "data": {
    "order": {
      "orderId": "$LALAMOVE_ORDER_ID",
      "status": "$EVENT"
    }
  }
}
EOF
)
fi

echo "Sending webhook payload:"
echo "$PAYLOAD"
echo ""

curl -i -X POST http://127.0.0.1:54321/functions/v1/lalamove-webhook \
  -H "Content-Type: application/json" \
  -H "Signature: mock_signature_for_local_testing" \
  -d "$PAYLOAD"
