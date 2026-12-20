# TugTog Production Deployment Safety Guide

> **This document is the single source of truth for deploying changes to a live TugTog instance.**
> Every AI agent working on this project MUST read and follow this guide before proposing or executing ANY change that touches database migrations, Edge Functions, or production-facing Flutter code.

---

## Table of Contents

1. [Architecture & Money Safety](#1-architecture--money-safety)
2. [The Three Deployment Layers](#2-the-three-deployment-layers)
3. [Migration Safety Rules (CRITICAL)](#3-migration-safety-rules-critical)
4. [Edge Function Safety Rules](#4-edge-function-safety-rules)
5. [Flutter App Safety Rules](#5-flutter-app-safety-rules)
6. [Deployment Order Protocol](#6-deployment-order-protocol)
7. [Rollback Procedures](#7-rollback-procedures)
8. [Pre-Deployment Checklist](#8-pre-deployment-checklist)
9. [Post-Deployment Monitoring](#9-post-deployment-monitoring)
10. [Emergency Playbook](#10-emergency-playbook)
11. [Supabase Free Tier Constraints](#11-supabase-free-tier-constraints)
12. [RPC & Stored Procedure Rules](#12-rpc--stored-procedure-rules)

---

## 1. Architecture & Money Safety

### Where the Money Lives

```
┌──────────────────────────────────────────────────────────────┐
│  XENDIT (Payment Gateway)                                     │
│  ├── Holds ALL buyer payments in escrow                       │
│  ├── PCI-DSS certified, bank-grade infrastructure             │
│  ├── Money is NEVER stored in our Supabase database           │
│  └── Even if our entire DB is deleted, money is safe here     │
├──────────────────────────────────────────────────────────────┤
│  SUPABASE (Our Database)                                      │
│  ├── Stores the LEDGER — a record of what happened            │
│  ├── order status, escrow_ledger entries, transaction IDs     │
│  └── If the ledger is temporarily wrong, money doesn't move   │
├──────────────────────────────────────────────────────────────┤
│  LALAMOVE (Delivery)                                          │
│  ├── Dispatch is triggered by Edge Function, paid from wallet │
│  ├── Once dispatched, delivery continues independently        │
│  └── Our app crashing does NOT stop an active delivery        │
└──────────────────────────────────────────────────────────────┘
```

### Financial Safety Guarantees

| Scenario | Money Impact |
|----------|-------------|
| Supabase database goes offline | **None.** Xendit holds the funds. |
| Edge Function crashes during webhook | **None.** Xendit retries webhooks for 24 hours. |
| Bad migration makes app unreadable | **None.** Data rows are intact; only schema is wrong. |
| Flutter app crashes on user's phone | **None.** Backend keeps processing webhooks normally. |
| Schema rollback executed | **None.** Schema rollbacks only undo structure, not data. |
| PITR rollback executed | **⚠️ Data loss.** Only use as absolute last resort. See [Section 7](#7-rollback-procedures). |

### Existing Safety Mechanisms in the Codebase

- **`check_order_status_transition` trigger** — Rejects invalid order state transitions at the database level. Even buggy RPCs can't skip states.
- **`FOR UPDATE` row locks** on all financial RPCs — Prevents race conditions and double-spending.
- **`auth.uid()` checks** in `rpc_release_escrow_to_seller` — Only the buyer can release funds.
- **Xendit webhook token verification** — `checkout-webhook` validates `x-callback-token` before processing.
- **Listing lock with 10-minute timeout** — Prevents checkout deadlocks without manual cleanup.

---

## 2. The Three Deployment Layers

```
┌─────────────────────────────────────────────────────────────┐
│  LAYER 1: DATABASE (PostgreSQL via Supabase)                 │
│  Deploy via:    supabase db push                             │
│  Speed:         ~5-30 seconds                                │
│  Effect:        Instant for all users                        │
│  Risk:          HIGH — schema changes affect everything      │
│  Rollback:      Reverse migration SQL (prepare BEFORE push)  │
├─────────────────────────────────────────────────────────────┤
│  LAYER 2: EDGE FUNCTIONS (Deno on Supabase)                  │
│  Deploy via:    supabase functions deploy <name>             │
│  Speed:         ~30 seconds                                  │
│  Effect:        Instant for all users                        │
│  Risk:          MEDIUM — webhooks auto-retry on failure       │
│  Rollback:      git checkout + redeploy (~30 seconds)        │
├─────────────────────────────────────────────────────────────┤
│  LAYER 3: FLUTTER APP (iOS / Android)                        │
│  Deploy via:    App Store Connect / Google Play Console       │
│  Speed:         24-48 hour review period                     │
│  Effect:        Gradual — users update at their own pace     │
│  Risk:          LOW — backend keeps running independently    │
│  Rollback:      Submit hotfix (24-48 hours)                  │
└─────────────────────────────────────────────────────────────┘
```

**Key insight:** At any given time, multiple Flutter app versions may be active (v1.0, v1.1, v1.2). The backend (database + Edge Functions) must ALWAYS support both old and new app versions.

---

## 3. Migration Safety Rules (CRITICAL)

### ✅ SAFE Operations — Always Allowed

| Operation | Example | Why Safe |
|-----------|---------|----------|
| `ADD COLUMN` with `DEFAULT` or `NULL` | `ALTER TABLE orders ADD COLUMN tracking_url TEXT;` | Existing rows get NULL/default; old code ignores it |
| `CREATE TABLE` | `CREATE TABLE order_notes (...);` | Nothing references it yet |
| `CREATE INDEX` | `CREATE INDEX idx_orders_status ON orders(status);` | Transparent to application code |
| `CREATE FUNCTION` (new RPC) | `CREATE FUNCTION rpc_new_feature(...)` | Nothing calls it yet |
| `CREATE TRIGGER` (new) | `CREATE TRIGGER ...` | Additive behavior |
| `INSERT` seed data | `INSERT INTO shipping_rates ...` | Additive data |
| `ADD` new RLS policy | `CREATE POLICY ...` | More restrictive = safer |

### ❌ DANGEROUS Operations — Never Do Without a Migration Plan

| Operation | Example | Why Dangerous |
|-----------|---------|---------------|
| `ADD COLUMN ... NOT NULL` (no default) | `ALTER TABLE orders ADD COLUMN x TEXT NOT NULL;` | Fails on tables with existing rows |
| `DROP COLUMN` | `ALTER TABLE orders DROP COLUMN checkout_url;` | Old app versions still SELECT it |
| `RENAME COLUMN` | `ALTER TABLE orders RENAME COLUMN x TO y;` | Old app versions reference old name |
| `ALTER COLUMN TYPE` | `ALTER TABLE orders ALTER COLUMN status TYPE int;` | Data cast can fail |
| `DROP TABLE` | `DROP TABLE old_table;` | Irreversible data loss |
| `DROP FUNCTION` | `DROP FUNCTION rpc_old(...)` | Old app versions may still call it |
| `CREATE OR REPLACE FUNCTION` (modify existing) | Changing RPC logic | Can introduce logic bugs on live financial flows |

### The Safe Migration Pattern for Dangerous Operations

When you MUST rename, change types, or drop something, use the **3-Phase Expand-Migrate-Contract** pattern:

```
Phase 1 (Migration): ADD the new column alongside the old one
  → ALTER TABLE orders ADD COLUMN grand_total_cents INTEGER;
  → UPDATE orders SET grand_total_cents = total_price_cents;
  → Deploy migration. Both columns exist. Old app reads old column. ✅

Phase 2 (App Update): Update Flutter app to read/write the NEW column
  → Submit app to App Store / Play Store
  → Wait until >95% of users have updated (weeks/months)

Phase 3 (Cleanup Migration): DROP the old column
  → ALTER TABLE orders DROP COLUMN total_price_cents;
  → Only safe after ALL active app versions use the new column
```

### Migration File Requirements

Every migration file pushed to production MUST:

1. **Have a corresponding rollback comment or file** — Document how to undo it at the top of the file:
   ```sql
   -- ROLLBACK: ALTER TABLE orders DROP COLUMN tracking_url;
   ALTER TABLE orders ADD COLUMN tracking_url TEXT;
   ```

2. **Be tested locally first** — Run `supabase db reset` to verify the full migration chain applies cleanly.

3. **Never modify existing RPC function signatures** — If you need to change an RPC, create a versioned copy (`rpc_release_escrow_v2`) and migrate callers gradually.

4. **Include `statement_timeout` on new RPCs that touch financial tables:**
   ```sql
   CREATE FUNCTION rpc_example(...)
   RETURNS void
   LANGUAGE plpgsql
   SECURITY DEFINER
   SET search_path = ''
   SET statement_timeout = '10s'   -- REQUIRED for financial RPCs
   AS $$ ... $$;
   ```

---

## 4. Edge Function Safety Rules

### Before Modifying an Edge Function

1. **Identify the input/output contract.** What JSON does the Flutter app send? What JSON does it expect back? What webhook payloads does Xendit/Lalamove send?
2. **Never change the response shape.** If the app expects `{ checkout_url, order_id }`, the function must always return those fields. Add new fields, never remove or rename existing ones.
3. **Test locally first.** Run `supabase functions serve` and use `curl` to send test payloads.

### Critical Edge Functions — Handle With Extra Care

| Function | Risk Level | Why |
|----------|-----------|-----|
| `checkout-session` | 🔴 Critical | Creates orders, locks listings, calls Xendit API |
| `checkout-webhook` | 🔴 Critical | Processes payment confirmations, transitions order to `paid_escrow` |
| `dispatch-lalamove` | 🔴 Critical | Spends real money from Lalamove corporate wallet |
| `cancel-order` | 🟡 High | Unlocks listings, transitions order state |
| `lalamove-webhook` | 🟡 High | Updates delivery status from Lalamove callbacks |
| `discogs-proxy` | 🟢 Low | Read-only proxy, no financial impact |
| `dispute-cleanup` | 🟢 Low | Scheduled cleanup, no user-facing impact |
| `lalamove-quote` | 🟢 Low | Read-only price quote, no state changes |

### Deployment Rules for Edge Functions

- **Deploy one function at a time.** Never `supabase functions deploy` without specifying the function name.
- **Deploy during low-traffic hours** (2-5 AM Philippine Time).
- **Monitor logs for 10 minutes after deployment:**
  ```bash
  supabase functions logs <function-name> --scroll
  ```
- **For webhook functions** (`checkout-webhook`, `lalamove-webhook`): Xendit and Lalamove automatically retry failed deliveries. A brief downtime during deployment (~1-2 seconds) will not cause data loss.

---

## 5. Flutter App Safety Rules

### Version Compatibility

The Flutter app must ALWAYS work with the current production database schema AND Edge Functions. When adding features:

1. **Use feature flags or null checks** for new database columns:
   ```dart
   // GOOD: Handles both old and new schema gracefully
   final trackingUrl = order['tracking_url'] as String?;
   if (trackingUrl != null) { ... }

   // BAD: Crashes if column doesn't exist yet
   final trackingUrl = order['tracking_url'] as String;
   ```

2. **Guard new Edge Function calls** with try/catch:
   ```dart
   try {
     await supabase.functions.invoke('new-function', body: {...});
   } catch (e) {
     // Function might not be deployed yet — handle gracefully
   }
   ```

3. **Never remove calls to existing Edge Functions** until the function has been confirmed unused for 30+ days.

### Minimum Version Enforcement

Implemented via `public.app_config` (read-only RLS for clients; `service_role`/admin-only writes) and enforced at app startup by `AppVersionService` + `ForceUpdateGate` (`lib/app/widgets/force_update_gate.dart`). It fails open on transient offline errors so users without connectivity are never locked out.

To enforce a minimum version or enable maintenance mode after a breaking fix:

```sql
UPDATE public.app_config
SET min_supported_version = '1.2.0',
    force_update_message = 'Please update TugTog to continue safely.',
    store_url = 'https://apps.apple.com/app/id<APP_ID>',
    updated_at = now()
WHERE platform = 'ios';
```

---

## 6. Deployment Order Protocol

### ALWAYS Deploy in This Order:

```
1. DATABASE MIGRATION  ───→  New schema/RPCs exist
                              ↓
2. EDGE FUNCTIONS      ───→  Functions can use new schema
                              ↓
3. FLUTTER APP         ───→  App can use new functions + schema
```

### NEVER Reverse This Order

| Wrong Order | What Breaks |
|-------------|-------------|
| Flutter first → DB last | App tries to read columns that don't exist yet |
| Edge Functions first → DB last | Functions try to query tables/columns that don't exist |
| Flutter first → Edge Functions last | App calls functions that aren't deployed yet |

### Multi-Feature Deployments

If deploying multiple features, deploy them **sequentially**, not in parallel:

```
Feature A: Migration → Edge Function → (verify) → ✅
Feature B: Migration → Edge Function → (verify) → ✅
Flutter App: Submit with both features → App Store review → ✅
```

---

## 7. Rollback Procedures

### Schema Rollback (SAFE — Use This)

Schema rollbacks only undo structural changes. **They do NOT rewind data.**

```
Before migration:    User 1: paid_escrow    User 2: paid_escrow
Migration runs:      (adds a broken column)
User 2's order transitions to shipped normally
After rollback:      User 1: paid_escrow ✅  User 2: shipped ✅ (preserved)
```

**How to execute:**
```bash
# 1. Connect to production DB
# 2. Run the rollback SQL you prepared before deployment
# Example:
psql -h <host> -U postgres -d postgres -c "ALTER TABLE orders DROP COLUMN broken_column;"
```

Or via Supabase Dashboard → SQL Editor → paste rollback SQL → Run.

### Edge Function Rollback (FAST — 30 Seconds)

```bash
# Revert to previous version from git
git checkout HEAD~1 -- supabase/functions/<function-name>/index.ts
supabase functions deploy <function-name>
```

### Point-in-Time Recovery (NUCLEAR — Last Resort Only)

> ⚠️ **WARNING:** PITR reverts ALL data changes after the restore point. Orders created, messages sent, and status transitions that occurred AFTER the restore point will be LOST. Only available on Supabase Pro.

**When to use PITR:**
- A migration corrupted existing data rows (not just schema)
- Multiple tables have inconsistent data that can't be fixed with targeted SQL
- Manual repair would take longer than the data loss window

**When NOT to use PITR:**
- A new column caused errors (use schema rollback instead)
- An Edge Function has a bug (redeploy the fix instead)
- The Flutter app crashes (fix and resubmit instead)

---

## 8. Pre-Deployment Checklist

### For Every Deployment

```
PREPARATION:
□ All changes tested locally with `supabase start` and iOS/Android simulator
□ `dart analyze` passes with no new errors
□ Database migration tested: `supabase db reset` applies cleanly
□ Rollback SQL written and saved for every migration
□ Edge Functions tested: `supabase functions serve` + manual curl tests
□ No breaking changes to column names, types, or RPC signatures
□ New columns have DEFAULT values or allow NULL
□ Edge Function response shapes are backwards-compatible
□ `project_crosscheck.md` is updated with what's being deployed

SAFETY VERIFICATION:
□ Financial RPCs have `SET statement_timeout = '10s'`
□ Financial RPCs have `SET search_path = ''`
□ Financial RPCs have `auth.uid()` checks where applicable
□ New RLS policies tested with both buyer and seller roles
□ No secrets or API keys in Flutter client code
□ Webhook functions validate authentication tokens
```

### Deployment Window

**Best time:** 2:00 AM - 5:00 AM Philippine Time (lowest user activity)

**Before deploying, check:**
```
□ Supabase Dashboard → Active Realtime connections count
□ Xendit Dashboard → Any pending/unpaid invoices
□ Lalamove Dashboard → Any active deliveries
□ If >5 active connections or pending transactions: WAIT
```

---

## 9. Post-Deployment Monitoring

### First 30 Minutes

```
□ Watch Supabase Edge Function logs for errors
□ Open the app and test the changed feature manually
□ Create a test order if checkout was modified
□ Verify Realtime streams still work (order status, chat)
□ Check Xendit Dashboard for webhook delivery status
```

### First 24 Hours

```
□ Monitor Supabase logs periodically (every few hours)
□ Watch for user-reported issues
□ Keep rollback SQL and git state ready
□ Do NOT deploy another change until this one is stable
```

### First 7 Days (After Flutter App Update)

```
□ Monitor App Store Connect / Google Play crash reports
□ Watch adoption rate of new version
□ Confirm old app versions still function correctly
□ Only after stability is confirmed: proceed with next feature
```

---

## 10. Emergency Playbook

### 🚨 Users Can't Complete Checkout

1. Check Edge Function logs: `supabase functions logs checkout-session --scroll`
2. Test function directly: `curl -X POST https://<project>.supabase.co/functions/v1/checkout-session`
3. If function is down → redeploy: `supabase functions deploy checkout-session`
4. If Xendit is down → check [status.xendit.co](https://status.xendit.co) — wait it out
5. **Money impact: None.** No checkout = no payment was captured.

### 🚨 Payment Succeeded but Order Status Didn't Update

1. Verify payment in Xendit Dashboard → Invoice → confirm PAID
2. Check Edge Function logs: `supabase functions logs checkout-webhook --scroll`
3. If webhook failed → Xendit auto-retries for 24 hours. Wait 15 minutes.
4. If webhook keeps failing → fix function and redeploy
5. If manual fix needed (last resort):
   ```sql
   -- Verify the order first:
   SELECT id, status, total_price_cents FROM orders WHERE id = '<order-id>';
   -- Then update (ONLY if Xendit confirms payment):
   UPDATE orders SET status = 'paid_escrow' WHERE id = '<order-id>' AND status = 'pending_payment';
   INSERT INTO escrow_ledger (order_id, action, amount_cents)
     VALUES ('<order-id>', 'buyer_deposit', <total_price_cents>);
   ```
6. **Money impact: None.** Money is safe in Xendit. We're updating our ledger.

### 🚨 Database Hit 500 MB — Read-Only Mode

1. Immediate cleanup:
   ```sql
   DELETE FROM in_app_notifications WHERE created_at < NOW() - INTERVAL '7 days';
   VACUUM FULL in_app_notifications;
   SELECT pg_database_size(current_database());
   ```
2. If still over limit → upgrade to Pro ($25/month, instant effect)
3. **Money impact: New orders can't be created. Existing escrow is safe in Xendit.**

### 🚨 Supabase Project Paused (7-Day Inactivity)

1. Go to Supabase Dashboard → click "Restore Project"
2. Wait ~2 minutes for compute to spin up
3. All data and schema are preserved
4. **Prevention:** Ensure the `dispute-cleanup` cron runs regularly, or add a keep-alive ping

### 🚨 Bad Migration Deployed

1. Run rollback SQL immediately (prepared before deployment)
2. If no rollback SQL → check git for the migration, write the inverse
3. If data is corrupted → use PITR (Pro tier only, last resort)
4. **Schema-only issues do NOT affect data rows. Money is safe.**

---

## 11. Supabase Free Tier Constraints

### Hard Limits (Shared Across Organization)

| Resource | Free Tier | Pro ($25/mo) | When to Upgrade |
|----------|-----------|-------------|-----------------|
| Database Size | 500 MB (shared!) | 8 GB | DB > 300 MB |
| Storage | 1 GB (shared!) | 100 GB | Storage > 700 MB |
| Egress | 5 GB/month | 250 GB | Egress > 3 GB/month |
| Realtime Connections | 200 concurrent | 500 | 50+ simultaneous users |
| Realtime Messages | 2M/month | 5M | Approaching 1.5M/month |
| Edge Function Invocations | 500K/month | 2M | Approaching 400K/month |
| Auth MAU | 50,000 | 100,000 | Not a concern for years |
| Inactivity Pause | 7 days | Never | Low-traffic periods |

### Realtime Connection Budget

Each `.stream()` subscription = 1 Realtime connection. Current streams:
- `order_status_screen.dart` → `orders` table (per order ID)
- `checkout_screen.dart` → `listings` table (per listing ID)
- `item_details_screen.dart` → `listings` table (per listing ID)
- `chat_room_screen.dart` → `listings` table (per listing ID)
- `supabase_service.dart` → `messages` table (per room ID)

A single user can hold 2-4 connections simultaneously. **200 connections ≈ 50-100 concurrent users.**

### Database Bloat Prevention

Frequent `UPDATE` operations (order status changes, listing locks, chat stats) create PostgreSQL dead tuples. Monitor with:
```sql
SELECT relname, n_dead_tup, last_autovacuum
FROM pg_stat_user_tables
ORDER BY n_dead_tup DESC
LIMIT 10;
```
If `n_dead_tup` is high and `last_autovacuum` is old, run `VACUUM ANALYZE <table>;`

---

## 12. RPC & Stored Procedure Rules

### Required Attributes for Financial RPCs

Every stored procedure that touches `orders`, `escrow_ledger`, or triggers money movement MUST have:

```sql
CREATE FUNCTION rpc_example(p_order_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER                    -- 1. Runs with elevated privileges
SET search_path = ''                -- 2. Prevents search_path injection
SET statement_timeout = '10s'       -- 3. Prevents infinite lock waits
AS $$
DECLARE
  v_order RECORD;
BEGIN
  -- 4. Row lock to prevent race conditions
  SELECT * INTO v_order FROM public.orders
    WHERE id = p_order_id FOR UPDATE;

  -- 5. Existence check
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Order not found: %', p_order_id;
  END IF;

  -- 6. Authorization check (where applicable)
  IF v_order.buyer_id != auth.uid() THEN
    RAISE EXCEPTION 'Unauthorized';
  END IF;

  -- 7. State validation
  IF v_order.status != 'expected_status' THEN
    RAISE EXCEPTION 'Invalid state transition from %', v_order.status;
  END IF;

  -- 8. Atomic updates (order + ledger in same transaction)
  UPDATE public.orders SET status = 'new_status' WHERE id = p_order_id;
  INSERT INTO public.escrow_ledger (order_id, action, amount_cents)
    VALUES (p_order_id, 'action_name', v_order.total_price_cents);
END;
$$;
```

### Modifying Existing RPCs

**NEVER use `CREATE OR REPLACE FUNCTION` on a live financial RPC.**

Instead:
1. Create a new versioned function: `rpc_release_escrow_to_seller_v2`
2. Deploy the migration (new function exists alongside old one)
3. Update Edge Functions / Flutter app to call the new version
4. After all callers are migrated (30+ days), drop the old function

---

## Appendix: Quick Reference Card

### Safe to Do Anytime
- `ADD COLUMN ... DEFAULT NULL`
- `CREATE TABLE`
- `CREATE INDEX`
- `CREATE FUNCTION` (new)
- `ADD` RLS policy
- Deploy a new Edge Function
- Submit Flutter app update

### Requires Migration Plan
- Rename a column → use expand-migrate-contract
- Change column type → use expand-migrate-contract
- Drop a column → only after all app versions stop using it
- Modify existing RPC → version it (`_v2`)

### Never Do in Production
- `DROP TABLE` on active tables
- `ALTER COLUMN ... NOT NULL` without default on tables with data
- `DROP FUNCTION` that active app versions call
- Deploy all 3 layers simultaneously
- Deploy during peak hours (6 PM - 11 PM PHT)
- Deploy without a rollback plan
