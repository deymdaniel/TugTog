# TugTog Development Flow & Quality Standards

This document establishes the official development workflow, testing standards, and quality gates for the TugTog marketplace. Adhering to these standards ensures the codebase remains robust, regressions are avoided, and the application is production-ready for the App Store.

---

## 1. Core Principles

### 🧪 No Production Code Without Verification
Always verify code at the lowest possible layer before building high-level UI elements. 
* **Database & RLS**: Write and test SQL policies locally using Supabase CLI before writing Flutter fetch logic.
* **Business Logic**: Write unit/widget tests for parsing, validations, calculations, and queue managers.
* **UI State**: Avoid "vibe coding" UI screens. Every state change (loading, success, empty, error, popping/returning) must be handled explicitly.

### 🛡️ Defensive State Synchronization
In a multi-screen marketplace app, state changes (like favoriting a vinyl or following a seller) must sync seamlessly.
* **Await-Pop Pattern**: When pushing a screen where state can change, `await` the navigation pop and immediately trigger a state refresh on the parent screen:
  ```dart
  await Navigator.push(context, CupertinoPageRoute(builder: (_) => ProfileScreen(userId: id)));
  _refreshState(); // Sync local states
  ```
* **Conflict-Resilient Writes**: Handle Postgres unique constraints (like error `23505` duplicate key violations on favorites/follows) gracefully on the client. If a conflict occurs, silently resolve it by asserting the correct visual state rather than displaying an error snackbar to the user.

### 💻 Local-First Development
All database migrations, Edge Function writing, and payment webhooks must be developed and validated locally using the **Supabase CLI and Docker** before pushing to production (`supabase db push`).

---

## 2. Step-by-Step Feature Workflow

Follow this chronological process for every new feature or bug fix:

```mermaid
graph TD
    A[1. Design & Plan] --> B[2. DB Migrations & RLS]
    B --> C[3. Core Logic & Unit Tests]
    D[4. UI Layout & design.md Alignment] --> E[5. Verification Checklist]
    C --> D
    E --> F[6. AST Knowledge Sync]
    F --> G[7. Stage & Commit]
```

### Step 1: Design & Plan
* Analyze the requirements and verify design rules in [DESIGN.md](file:///Users/danielbiacan/Desktop/TugTog/DESIGN.md).
* Outline the API endpoints (Edge Functions) and schema changes needed.
* *Rule*: Contest and iterate on design ideas with your development partner to catch UX friction early.

### Step 2: Database Migrations & RLS
* Draft declarative Postgres migrations in `supabase/migrations/`.
* Enable Row-Level Security (RLS) on all new tables and write strict policies.
* Reset and seed the local database: `npx supabase db reset` to verify migrations execute flawlessly.

### Step 3: Core Logic & Unit Tests
* Implement core services, helper methods, or background queues.
* Write tests to verify calculations (e.g., shipping rates, payment splits) and data parsers.

### Step 4: UI Layout & `DESIGN.md` Alignment
* Build widgets using theme-conforming components (e.g., `BouncingButton`, `InteractiveCard`).
* Verify layout dimensions, concentric corner curves, glassmorphism overlays, and touch targets (minimum 44pt).

### Step 5: Edge-Case Verification
* Test the implementation against the Edge-Case Matrix (see below).
* Run `flutter analyze` to guarantee compilation is warnings-free.

### Step 6: AST Knowledge Sync
* Run `graphify update .` to keep the code relationship graph current.

### Step 7: Stage & Commit
* Stage changes: `git add .`
* Commit with a terse, imperative commit message following `caveman-commit` standards.

---

## 3. Edge-Case Verification Matrix

Before declaring any feature complete, manually or programmatically test these scenarios:

| Category | Scenario / Action | Expected Behavior |
| :--- | :--- | :--- |
| **Network** | Device goes offline / drops connection | App displays graceful connection failure widgets (no infinite loaders or crashes). |
| **Data States** | Profile has no avatar, bio, or listings | UI displays clean default placeholders/icons (e.g., `LucideIcons.user` or `EmptyStateView`). |
| **Race Conditions** | User double-clicks buttons quickly | Intercept multiple taps on buy, follow, and favorite buttons to prevent duplicate requests. |
| **Database Sync** | Item liked on Screen B, return to Screen A | Pop navigation triggers state re-checks to update Screen A's favorite icon immediately. |
| **Error Boundaries** | API returns a non-200 / Database error | Error caught cleanly. SnackBar shows user-friendly message rather than raw SQL details. |
| **Form Inputs** | Text field blank space / special characters | Clean and trim inputs before submissions (especially search boxes and profile info). |

---

## 4. App Store Quality Checklist

Use this checklist before creating a production release bundle:

- [ ] All sensitive keys (PayMongo secrets, Discogs tokens) are kept server-side in Edge Functions or injected native environment variables.
- [ ] Dispute unboxing continuity UI enforces the single-take video rules before unlocking attachments.
- [ ] Dispute videos are compressed client-side using `video_compress` to max 15 seconds at 480p resolution (~3MB max).
- [ ] Discogs API requests pass authorized headers and custom User-Agent strings.
- [ ] Cold API calls are throttled to 1 lookup per 1.5 seconds via background queue isolates.
- [ ] No hardcoded Wikipedia image links or unstable assets; all default assets point to stable local or secure streaming hosts.
