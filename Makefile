.PHONY: dev reset-db test-payments test-delivery test-lifecycle test-payments-live test-delivery-live deploy-check deploy-db deploy-functions deploy-all

dev:
	supabase start
	flutter run --dart-define-from-file=.env

reset-db:
	supabase db reset

test-payments:
	./scripts/test-order-lifecycle.sh --payments-only

test-delivery:
	./scripts/test-order-lifecycle.sh --delivery-only

test-lifecycle:
	./scripts/test-order-lifecycle.sh

test-payments-live:
	./scripts/test-real-webhooks.sh --xendit

test-delivery-live:
	./scripts/test-real-webhooks.sh --lalamove

deploy-check:
	./scripts/deploy-check.sh

deploy-db: deploy-check
	supabase db push

deploy-functions: deploy-check
	supabase functions deploy

deploy-all: deploy-check
	supabase db push
	supabase functions deploy
