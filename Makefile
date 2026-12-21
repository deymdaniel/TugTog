.DEFAULT_GOAL := help

.PHONY: help doctor setup format analyze test check dev dev-ios dev-android \
	run-staging-ios run-staging-android ios-clean \
	build-ios-dry build-ios-dev-dry build-ios-staging-dry build-ios-prod-dry \
	build-apk-dev-dry build-staging-ios build-staging-android \
	reset-db test-payments test-delivery test-lifecycle test-payments-live test-delivery-live \
	deploy-check deploy-db deploy-functions deploy-all

# Default dry-run defines (non-secret placeholders for CI/local compilation checks)
DRY_RUN_DEV_DEFINES := --dart-define=APP_ENV=dev --dart-define=SUPABASE_URL=http://127.0.0.1:54321 --dart-define=SUPABASE_ANON_KEY=dummy-dev-key
DRY_RUN_STAGING_DEFINES := --dart-define=APP_ENV=staging --dart-define=SUPABASE_URL=https://staging.example.supabase.co --dart-define=SUPABASE_ANON_KEY=dummy-staging-key
DRY_RUN_PROD_DEFINES := --dart-define=APP_ENV=prod --dart-define=SUPABASE_URL=https://prod.example.supabase.co --dart-define=SUPABASE_ANON_KEY=dummy-prod-key

# Resolve dev config file with backwards-compatible fallback to .env
define DEV_CONFIG_ARG
$(if $(wildcard config/dev.json),--dart-define-from-file=config/dev.json,--dart-define-from-file=.env)
endef

help: ## Show available make targets
	@grep -E '^[a-zA-Z0-9_-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-24s\033[0m %s\n", $$1, $$2}'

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

dev: ## Start local Supabase and launch dev flavor (config/dev.json)
	@if [ ! -f config/dev.json ] && [ ! -f .env ]; then \
		echo "Missing config/dev.json. Copy config/env.example.json to config/dev.json and fill in local values."; exit 1; \
	fi
	@if [ ! -f config/dev.json ] && [ -f .env ]; then \
		echo "Warning: using legacy .env. Migrate to config/dev.json (see config/env.example.json)."; \
	fi
	supabase start
	flutter run --flavor dev -t lib/main_dev.dart $(strip $(DEV_CONFIG_ARG))

IOS_DEVICE ?= Daniel iPhone

.PHONY: dev-iphone dev-sim check-ios-dev-config
dev-ios: dev-iphone ## Alias for dev-iphone (physical phone)

check-ios-dev-config:
	@if [ ! -f config/dev.json ] && [ ! -f .env ]; then \
		echo "Missing config/dev.json. Copy config/env.example.json to config/dev.json and fill in local values."; exit 1; \
	fi
	@if [ ! -f config/dev.json ] && [ -f .env ]; then \
		echo "Warning: using legacy .env. Migrate to config/dev.json (see config/env.example.json)."; \
	fi

IOS_DEV_ARGS = --flavor dev -t lib/main_dev.dart $(strip $(DEV_CONFIG_ARG))

dev-iphone: check-ios-dev-config ## Run dev on the physical iPhone (override IOS_DEVICE if needed)
	flutter run -d "$(IOS_DEVICE)" $(IOS_DEV_ARGS)

dev-sim: check-ios-dev-config ## Run dev on the booted iPhone simulator (select with SIM_ID if several are open)
	@devices=$$(xcrun simctl list devices booted | awk -F '[()]' '/^[[:space:]]+iPhone .*\(Booted\)/ {print $$(NF-3)}'); \
	set -- $$devices; \
	if [ "$$#" -eq 0 ]; then echo "Open an iPhone simulator first."; exit 1; fi; \
	if [ "$$#" -gt 1 ] && [ -z "$(SIM_ID)" ]; then \
		echo "Multiple iPhones open. Use make dev-sim SIM_ID=<UUID> with one of these IDs: $$*"; exit 1; \
	fi; \
	id="$(SIM_ID)"; id=$${id:-$$1}; \
	case " $$* " in *" $$id "*) ;; *) echo "SIM_ID must identify a booted iPhone simulator."; exit 1 ;; esac; \
	exec flutter run -d "$$id" $(IOS_DEV_ARGS)

.PHONY: attach-ios
attach-ios: ## Resume hot reload or attach to a running USB iPhone dev build
	@if screen -ls | grep -q '[.]tugtog-ios[[:space:]]'; then \
		exec screen -r tugtog-ios; \
	else \
		url=$$(python3 scripts/ios-dev-url.py) || exit 1; \
		exec flutter attach -d "$(IOS_DEVICE)" -t lib/main_dev.dart $(strip $(DEV_CONFIG_ARG)) --debug-url="$$url"; \
	fi

dev-android: ## Run dev flavor on connected Android device or emulator
	@if [ ! -f config/dev.json ] && [ ! -f .env ]; then \
		echo "Missing config/dev.json. Copy config/env.example.json to config/dev.json and fill in local values."; exit 1; \
	fi
	@if [ ! -f config/dev.json ] && [ -f .env ]; then \
		echo "Warning: using legacy .env. Migrate to config/dev.json (see config/env.example.json)."; \
	fi
	flutter run -d android --flavor dev -t lib/main_dev.dart $(strip $(DEV_CONFIG_ARG))

run-staging-ios: ## Run staging flavor on connected iOS device (config/staging.json required)
	@test -f config/staging.json || (echo "Missing config/staging.json. Copy config/env.example.json to config/staging.json." && exit 1)
	flutter run -d iphone --flavor staging -t lib/main_staging.dart --dart-define-from-file=config/staging.json

run-staging-android: ## Run staging flavor on connected Android device (config/staging.json required)
	@test -f config/staging.json || (echo "Missing config/staging.json. Copy config/env.example.json to config/staging.json." && exit 1)
	flutter run -d android --flavor staging -t lib/main_staging.dart --dart-define-from-file=config/staging.json

ios-clean: ## Clean Flutter build cache, DerivedData pods, and reinstall CocoaPods
	flutter clean
	rm -rf ios/Pods ios/Podfile.lock
	flutter pub get
	cd ios && pod install --repo-update

build-ios-dev-dry: ## Build unsigned iOS dev flavor with placeholder defines
	flutter build ios --debug --no-codesign --flavor dev -t lib/main_dev.dart $(DRY_RUN_DEV_DEFINES)

build-ios-staging-dry: ## Build unsigned iOS staging flavor with placeholder defines
	flutter build ios --debug --no-codesign --flavor staging -t lib/main_staging.dart $(DRY_RUN_STAGING_DEFINES)

build-ios-prod-dry: ## Build unsigned iOS prod flavor with placeholder defines
	flutter build ios --debug --no-codesign --flavor prod -t lib/main_prod.dart $(DRY_RUN_PROD_DEFINES)

build-ios-dry: build-ios-dev-dry ## Alias for build-ios-dev-dry

build-apk-dev-dry: ## Build Android debug APK for dev flavor with placeholder defines
	flutter build apk --debug --flavor dev -t lib/main_dev.dart $(DRY_RUN_DEV_DEFINES)

build-staging-ios: ## Build iOS staging release archive (config/staging.json required)
	@test -f config/staging.json || (echo "Missing config/staging.json." && exit 1)
	flutter build ipa --release --flavor staging -t lib/main_staging.dart --dart-define-from-file=config/staging.json --obfuscate --split-debug-info=build/symbols/ios-staging

build-staging-android: ## Build Android staging appbundle (config/staging.json required)
	@test -f config/staging.json || (echo "Missing config/staging.json." && exit 1)
	flutter build appbundle --release --flavor staging -t lib/main_staging.dart --dart-define-from-file=config/staging.json --obfuscate --split-debug-info=build/symbols/android-staging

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
