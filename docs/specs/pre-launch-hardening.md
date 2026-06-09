# Spec: Pre-Launch Hardening — Vulnerabilities, Missing Indexes & Search Scalability

## Objective

Remediate all known security vulnerabilities, performance bottlenecks, and scalability gaps identified in the [scalability audit](file:///Users/danielbiacan/.gemini/antigravity/brain/89017e0c-83a6-4eb5-ae46-ffd818ebff97/tugtog-scalability-audit.md) and [PRODUCTION_DEPLOYMENT.md](file:///Users/danielbiacan/Desktop/TugTog/PRODUCTION_DEPLOYMENT.md) before shipping TugTog to real users.

**Who is this for:** Every future user whose money flows through escrow, and every seller whose livelihood depends on the app not going down at 10,000 listings.

**What does success look like:**
- All financial RPCs have mandatory safety attributes (`statement_timeout`, `search_path`, auth checks)
- Critical query paths have database indexes (orders, messages, favorites, chat_rooms, listings, escrow_ledger, notifications)
- The search system is paginated and won't OOM at scale
- Connection pooling is enabled
- All Edge Functions are declared in `config.toml`
- Zero new Dart analysis errors introduced

---

## Assumptions

```
1. We are NOT in production yet — these are pre-launch fixes
2. There are no real users or real data — we can safely use CREATE OR REPLACE
   on RPCs for this ONE final remediation pass (after launch, we version them)
3. The database can be fully reset locally via `supabase db reset`
4. All changes will be additive-only (new columns, new indexes, new functions)
   except for the RPC fixes which replace existing functions
5. We target the local Supabase dev environment, NOT production
→ Correct me now or I'll proceed with these.
```

---

## Tech Stack

- **Database:** PostgreSQL 17 via Supabase CLI + Docker
- **Edge Functions:** Deno (Supabase Edge Runtime v1.73.13)
- **Client:** Flutter (Dart SDK ^3.11.5)
- **Migrations:** SQL files in `supabase/migrations/`
- **Config:** `supabase/config.toml`

## Commands

```
Build:     flutter build ios / flutter build appbundle
Test:      supabase db reset  (verifies full migration chain)
Analyze:   dart analyze
Dev:       supabase start && flutter run
Serve:     supabase functions serve
```

## Project Structure

```
supabase/migrations/     → New migration file(s) go here
supabase/config.toml     → Edge Function declarations + pooler config
lib/screens/             → Flutter screen modifications (search pagination)
```

---

## Vulnerabilities & Fixes

### Category A: Financial RPC Security (CRITICAL)

#### A1. `rpc_abandon_escrow_payment` — Missing `search_path`, auth check, timeout

**Current state** ([20260605153000_high_velocity_checkout.sql](file:///Users/danielbiacan/Desktop/TugTog/supabase/migrations/20260605153000_high_velocity_checkout.sql) L56-83):
- ❌ No `SET search_path = ''` (vulnerable to search_path injection)
- ❌ No `SET statement_timeout = '10s'` (can lock rows forever)
- ❌ No `auth.uid()` check (ANY authenticated user can abandon ANY order)
- ❌ No `escrow_ledger` entry for the abandonment

**Fix:** Recreate with all mandatory attributes. Add auth check: only the buyer OR the system (via `checkout-webhook` using service_role) should be able to abandon.

#### A2. `rpc_complete_escrow_payment` — Missing `statement_timeout`

**Current state** ([20260605055328_migrate_paymongo_to_xendit.sql](file:///Users/danielbiacan/Desktop/TugTog/supabase/migrations/20260605055328_migrate_paymongo_to_xendit.sql) L14-67):
- ✅ Has `SECURITY DEFINER`, `SET search_path = ''`, `FOR UPDATE`
- ❌ No `SET statement_timeout = '10s'`

**Fix:** Add `SET statement_timeout = '10s'`.

#### A3. `rpc_release_escrow_to_seller` — Missing `statement_timeout`

**Current state** ([20260605020000_release_escrow_rpc.sql](file:///Users/danielbiacan/Desktop/TugTog/supabase/migrations/20260605020000_release_escrow_rpc.sql) L3-39):
- ✅ Has `SECURITY DEFINER`, `SET search_path = ''`, `FOR UPDATE`, `auth.uid()`
- ❌ No `SET statement_timeout = '10s'`

**Fix:** Add `SET statement_timeout = '10s'`.

---

### Category B: Missing Database Indexes (HIGH — Performance)

**Current state:** Only 1 custom index exists (`listings_search_text_trgm_idx`). All other tables do full sequential scans on every query.

**Indexes to add:**

| Table | Columns | Rationale |
|-------|---------|-----------|
| `orders` | `buyer_id` | Buyer's order history, inbox filtering |
| `orders` | `seller_id` | Seller's sales history, inbox filtering |
| `orders` | `status` | Order tracker filtering, admin queries |
| `messages` | `room_id, created_at DESC` | Chat room message loading (most frequent query) |
| `favorites` | `user_id` | User's favorites list |
| `favorites` | `listing_id` | Counting favorites on a listing |
| `chat_rooms` | `buyer_id` | Inbox screen (buying tab) |
| `chat_rooms` | `seller_id` | Inbox screen (selling tab) |
| `chat_rooms` | `listing_id` | Looking up chat room for a listing |
| `listings` | `seller_id` | Profile screen, seller's active listings |
| `listings` | `order_id` | Order → listing join (used in webhooks, order summary) |
| `listings` | `is_sold, created_at DESC` | Homepage feeds (Just Dropped, Staff Picks) |
| `escrow_ledger` | `order_id` | Financial audit trail lookups |
| `in_app_notifications` | `user_id, created_at DESC` | Notification bell queries |
| `listing_waitlists` | `listing_id` | Waitlist lookups when order is abandoned |

**All indexes are additive-only. They don't change data, don't break any queries, and are completely transparent to the Flutter app.**

---

### Category C: Search System Scalability (HIGH)

**Current state:**
- `search_listings` RPC returns `SETOF public.listings` with **no LIMIT** — unbounded results
- Flutter's `_fetchListings()` calls `.rpc(...)` with **no `.limit()` or `.range()`** — loads ALL matches into memory
- At 10,000+ listings, a broad search could return thousands of rows, causing OOM on low-end phones and massive egress
- No rate limiting beyond 500ms debounce on text input
- Filter changes (media type, genre, condition) trigger immediate re-fetch with no throttle

**Fixes:**
1. **Add pagination to the RPC:** Add `p_limit INTEGER DEFAULT 20` and `p_offset INTEGER DEFAULT 0` parameters with `LIMIT p_limit OFFSET p_offset`
2. **Add `.limit(20)` to the Flutter search call** as a safety net
3. **Implement load-more / infinite scroll** in the explore screen so users can fetch the next page

**Security note:** The search system is NOT vulnerable to SQL injection. The RPC uses parameterized function arguments (not `EXECUTE` or dynamic SQL). The `ILIKE '%' || search_query || '%'` pattern uses PostgreSQL's `||` operator on bound parameters. `SECURITY INVOKER` ensures RLS policies are enforced.

---

### Category D: Infrastructure Config (MEDIUM)

#### D1. Connection Pooler Disabled

**Current state** (`config.toml` L38): `enabled = false`

**Fix:** Set `enabled = true`. The pooler is already configured for `transaction` mode with pool_size 20 and max 100 clients — it just needs to be turned on.

> **Note:** This only affects the LOCAL dev environment config. Production Supabase projects on Pro tier have Supavisor (their managed pooler) enabled by default. But enabling it locally ensures we test with the same connection model as production.

#### D2. 3 Edge Functions Missing from `config.toml`

**Current state:** `checkout-session`, `discogs-proxy`, and `dispute-cleanup` exist on disk but are NOT declared in `config.toml`. Only 5 of 8 functions are declared.

**Fix:** Add `[functions.checkout-session]`, `[functions.discogs-proxy]`, and `[functions.dispute-cleanup]` blocks.

---

## Code Style

Migration SQL follows existing project conventions:
```sql
-- ROLLBACK: <reverse SQL here>
-- Description of what this migration does

CREATE INDEX IF NOT EXISTS idx_table_column ON public.table(column);

CREATE OR REPLACE FUNCTION public.rpc_name(p_arg UUID)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
SET statement_timeout = '10s'
AS $$
DECLARE
  v_record RECORD;
BEGIN
  SELECT * INTO v_record FROM public.table WHERE id = p_arg FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Not found: %', p_arg; END IF;
  -- logic
END;
$$;
```

---

## Testing Strategy

| What | How |
|------|-----|
| Migration chain integrity | `supabase db reset` — must complete with zero errors |
| RPC correctness | Manual SQL tests via Supabase SQL Editor against local DB |
| Dart analysis | `dart analyze` — no new errors or warnings from our changes |
| Search pagination | Manual test: search with broad query, verify only 20 results returned, verify "load more" works |
| Index verification | `\di` in psql or `SELECT indexname FROM pg_indexes WHERE schemaname = 'public';` |

---

## Boundaries

### Always Do
- Include rollback SQL as a comment at the top of every migration
- Use `IF NOT EXISTS` / `IF EXISTS` for idempotent migrations
- Test with `supabase db reset` before considering the migration done
- Run `dart analyze` after Flutter changes

### Ask First
- Before modifying any existing RPC function signature (adding/removing parameters)
- Before changing search ranking algorithm or similarity thresholds
- Before adding any new Supabase packages or Flutter dependencies

### Never Do
- `DROP TABLE` on any active table
- Remove or rename existing columns
- Remove fields from Edge Function JSON responses
- Deploy to production without the user's explicit approval

---

## Success Criteria

- [ ] All 3 financial RPCs have `SET statement_timeout = '10s'`
- [ ] `rpc_abandon_escrow_payment` has `SET search_path = ''` and an auth check
- [ ] 15+ database indexes created on critical query paths
- [ ] `search_listings` RPC accepts `p_limit` and `p_offset` parameters
- [ ] Flutter `_fetchListings()` uses `.limit(20)` and supports pagination
- [ ] Connection pooler enabled in `config.toml`
- [ ] All 8 Edge Functions declared in `config.toml`
- [ ] `supabase db reset` completes with zero errors
- [ ] `dart analyze` shows no new errors from our changes
- [ ] `project_crosscheck.md` updated with completed items

---

## Open Questions

1. **Search page size:** Is 20 results per page the right number, or would you prefer 10, 15, or 30?
2. **`rpc_abandon_escrow_payment` auth policy:** Currently any user can call it. Should ONLY the buyer be allowed to cancel their own pending order, or should the webhook (service_role) also be able to call it for expired invoices? (I believe both — the buyer via `auth.uid()` and the webhook via service_role bypassing RLS.)
3. **Load-more UX:** Should the explore screen use infinite scroll (auto-load on scroll to bottom) or a manual "Load More" button?
