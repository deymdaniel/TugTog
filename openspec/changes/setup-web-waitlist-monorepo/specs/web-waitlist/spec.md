## Purpose

Provides a standalone Next.js and Tailwind CSS web application workspace in the monorepo for the TugTog waitlist landing site while maintaining clean separation from the Flutter mobile app and shared backend.

## ADDED Requirements

### Requirement: Workspace isolation for Next.js waitlist
The repository SHALL house the Next.js waitlist web application within a dedicated `web/waitlist` directory, keeping Node.js dependencies, package manifests, build scripts, and static assets fully isolated from the Flutter mobile application root directory.

#### Scenario: Running Next.js workspace commands
- **WHEN** developer runs Node/Next.js commands inside `web/waitlist`
- **THEN** the execution context, `node_modules`, and `.next` build outputs remain scoped strictly within `web/waitlist`

#### Scenario: Running Flutter mobile commands
- **WHEN** developer runs `flutter analyze` or `flutter test` from the repository root
- **THEN** Flutter tools evaluate only the mobile client codebase and ignore files inside `web/waitlist`

### Requirement: Brand-aligned design token configuration
The Next.js waitlist workspace SHALL configure Tailwind CSS to incorporate TugTog brand color palettes, typography, responsive breakpoints, and dark mode aesthetic tokens as specified in `DESIGN.md`.

#### Scenario: Tailwind CSS utility usage
- **WHEN** components use Tailwind class names in the waitlist app
- **THEN** styles resolve to TugTog's defined design system theme variables (dark mode backgrounds, primary accent colors, custom font families)

### Requirement: Developer scripts and linting setup
The waitlist workspace `package.json` SHALL define standard NPM scripts for local development (`dev`), production building (`build`), production serving (`start`), and code quality checking (`lint`).

#### Scenario: Executing local development server
- **WHEN** developer executes `npm run dev` in `web/waitlist`
- **THEN** Next.js launches the local development server at `http://localhost:3000` with hot module replacement enabled
