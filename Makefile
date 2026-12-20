.DEFAULT_GOAL := help

.PHONY: help doctor setup format analyze test check dev dev-ios dev-android ios-clean build-ios-dry \
	reset-db test-payments test-delivery test-lifecycle test-payments-live test-delivery-live \
	deploy-check deploy-db deploy-functions deploy-all

# Default dry-run defines (non-secret placeholders for CI/local compilation checks)
DRY_RUN_DEFINES := --dart-define=SUPABASE_URL=http://127.0.0.1:54321 --dart-define=SUPABASE_ANON_KEY=dummy

help: ## Show available make targets
	@grep -E '^[a-zA-Z0-9_-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-20s\033[0m %s\n", $$1, $$2}'

doctor: ## Check local Flutter, Xcode, CocoaPods, and Supabase toolchain
	flutter doctor -v

setup: ## Fetch Dart deps and install iOS CocoaPods
	flutter pub get
	cd ios && pod install

format: ## Check Dart formatting without modifying files
	dart format --output=none --set-exit-if-changed lib test scripts

analyze: ## Run strict static analysis (warnings & infos fail)
	flutter analyze --fatal-infos

test: ## Run unit and widget test suite
	flutter test

check: format analyze test ## Run format check, strict analyze, and tests

dev: ## Start local Supabase and launch Flutter dev app (.env required)
	@test -f .env || (echo "Missing .env file. Copy .env.example to .env and fill in local values." && exit 1)
	supabase start
	flutter run --dart-define-from-file=.env

dev-ios: ## Run Flutter debug app on connected iOS device or simulator (.env required)
	@test -f .env || (echo "Missing .env file. Copy .env.example to .env and fill in local values." && exit 1)
	flutter run -d iphone --dart-define-from-file=.env

dev-android: ## Run Flutter debug app on connected Android device or emulator (.env required)
	@test -f .env || (echo "Missing .env file. Copy .env.example to .env and fill in local values." && exit 1)
	flutter run -d android --dart-define-from-file=.env

ios-clean: ## Clean Flutter build cache, DerivedData pods, and reinstall CocoaPods
	flutter clean
	rm -rf ios/Pods ios/Podfile.lock
	flutter pub get
	cd ios && pod install --repo-update

build-ios-dry: ## Build unsigned iOS debug app with placeholder defines
	flutter build ios --debug --no-codesign $(DRY_RUN_DEFINES)

reset-db: ## Reset local Supabase database to baseline migrations + seed
	supabase db reset

test-payments: ## Run local Xendit payment lifecycle tests
	./scripts/test-order-lifecycle.sh --payments-only

test-delivery: ## Run local Lalamove delivery lifecycle tests
	./scripts/test-order-lifecycle.sh --delivery-only

test-lifecycle: ## Run full local order lifecycle tests
	./scripts/test-order-lifecycle.sh

test-payments-live: ## Test sandbox Xendit webhooks
	./scripts/test-real-webhooks.sh --xendit

test-delivery-live: ## Test sandbox Lalamove webhooks
	./scripts/test-real-webhooks.sh --lalamove

deploy-check: ## Run pre-deployment safety checks
	./scripts/deploy-check.sh

deploy-db: deploy-check ## Push database migrations to production Supabase
	supabase db push

deploy-functions: deploy-check ## Deploy Edge Functions to production Supabase
	supabase functions deploy

deploy-all: deploy-check ## Push migrations and deploy all Edge Functions
	supabase db push
	supabase functions deploy
