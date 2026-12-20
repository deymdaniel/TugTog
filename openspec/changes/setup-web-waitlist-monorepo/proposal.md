## Why

TugTog needs a waitlist landing page to capture pre-launch user signups, gauge regional interest, and collect early collector preferences for second-hand CDs and vinyl. Setting up a dedicated Next.js and Tailwind CSS environment under a structured `web/waitlist` directory within the current repository establishes a clean monorepo architecture for all web properties (waitlist site and future web admin dashboard) without cluttering the Flutter mobile app.

## What Changes

- Create `web/waitlist` workspace for Next.js 14+ (App Router) + TypeScript + Tailwind CSS.
- Configure Tailwind CSS with TugTog brand colors, typography, and dark mode aesthetic tokens matching `DESIGN.md`.
- Set up project structure (`web/waitlist/app/`, `web/waitlist/components/`, `web/waitlist/lib/`, `web/waitlist/public/`).
- Configure root `.gitignore` to handle `web/waitlist/node_modules`, `.next`, and build outputs smoothly without interfering with Flutter.
- Add developer scripts in `web/waitlist/package.json` for development, building, linting, and type checking.

## Capabilities

### New Capabilities
- `web-waitlist`: Next.js + Tailwind CSS waitlist application setup in the monorepo workspace `web/waitlist`, including dev environment, build config, and brand design tokens.

### Modified Capabilities
*(None)*

## Impact

- **Directory Structure**: Adds `web/waitlist/` to the repository root.
- **Git & Build**: Updates root `.gitignore` to exclude Next.js build artifacts (`.next`, `node_modules`). Flutter app commands (`flutter run`, `flutter analyze`) remain completely unaffected.
- **Dependencies**: Node.js / npm dependencies contained entirely within `web/waitlist/package.json`.
