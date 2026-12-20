## Context

TugTog currently consists of a Flutter mobile application and a Supabase backend. To introduce a waitlist website without disturbing existing Flutter tooling or repository setup, we establish a clean monorepo workspace under `web/waitlist`. See `proposal.md` for motivation.

## Goals / Non-Goals

**Goals:**
* Establish a standalone Next.js (App Router) + TypeScript + Tailwind CSS application structure in `web/waitlist`.
* Configure Tailwind CSS with TugTog brand design tokens (dark mode backgrounds, vibrant accents, typography) aligned with `DESIGN.md`.
* Ensure root `.gitignore` and developer scripts isolate web build outputs (`.next`, `node_modules`) from Flutter build pipelines.
* Provide clean scaffolding for subsequent waitlist UI components and Supabase signup integration.

**Non-Goals:**
* Building full waitlist UI landing page components (hero, feature grid, signup forms)—these will be implemented in subsequent change steps.
* Building the Web Admin Dashboard (`web/admin`) in this step.

## Decisions

### Decision 1: Workspace Placement (`web/waitlist`)
* **Choice**: Place Next.js application inside `web/waitlist/`.
* **Rationale**: Reserves `web/` as the parent namespace for all web-based applications (e.g. `web/waitlist` today, `web/admin` in the future for PRD §3.5).
* **Alternatives Considered**:
  * Root-level `waitlist/`: Less modular if multiple web applications are added later.
  * Separate Git repository: Causes code/schema/design context fragmentation (see `proposal.md`).

### Decision 2: Framework & Styling Stack
* **Choice**: Next.js 14+ App Router, TypeScript, Tailwind CSS v3/v4, and PostCSS.
* **Rationale**: Provides server-side rendering (SSR), high Lighthouse web performance, seamless Vercel deployment, and rapid UI development.
* **Alternatives Considered**:
  * Plain Vite + React: Lacks out-of-the-box SSR/SEO capabilities needed for a marketing waitlist.

### Decision 3: Root `.gitignore` Update
* **Choice**: Append `web/waitlist/node_modules/`, `web/waitlist/.next/`, and `web/waitlist/out/` to root `.gitignore`.
* **Rationale**: Prevents accidental commits of heavy Node modules and build artifacts while keeping Flutter git hygiene clean.

## Risks / Trade-offs

* **[Risk] IDE / Linter Confusion between Dart & Node**: Flutter extensions in VS Code/Android Studio might inspect `web/waitlist`.
  * *Mitigation*: Node dependencies and tsconfig.json are confined to `web/waitlist`. `analysis_options.yaml` can exclude `web/` if needed.
* **[Risk] Monorepo Build Configuration on Vercel**: Vercel might build from the repository root by default.
  * *Mitigation*: Document Vercel build settings: Root Directory set to `web/waitlist`.

## Migration Plan

1. Initialize `web/waitlist` with `package.json`, `tsconfig.json`, `next.config.js`, `tailwind.config.ts`, and `postcss.config.js`.
2. Create basic `app/layout.tsx` and `app/page.tsx` scaffold.
3. Update root `.gitignore`.
4. Verify local dev command (`npm run dev` in `web/waitlist`).
