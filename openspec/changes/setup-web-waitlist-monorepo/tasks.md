## 1. Workspace Scaffolding & Git Hygiene

- [x] 1.1 Create `web/waitlist` directory structure (`app/`, `components/`, `lib/`, `public/`)
- [x] 1.2 Update root `.gitignore` to exclude `web/waitlist/node_modules/`, `web/waitlist/.next/`, and `web/waitlist/out/`

## 2. Package & TypeScript Configuration

- [x] 2.1 Create `web/waitlist/package.json` with Next.js 14+, React 18+, TypeScript, and Tailwind CSS dependencies
- [x] 2.2 Create `web/waitlist/tsconfig.json` configured for Next.js App Router and `@/*` path aliases
- [x] 2.3 Create `web/waitlist/next.config.js`

## 3. Tailwind CSS & Brand Design Tokens Setup

- [x] 3.1 Create `web/waitlist/postcss.config.js`
- [x] 3.2 Create `web/waitlist/tailwind.config.ts` containing TugTog brand color palette, fonts, and dark mode aesthetic tokens
- [x] 3.3 Create `web/waitlist/app/globals.css` importing Tailwind directives and base root styles

## 4. Initial App Router Scaffolding

- [x] 4.1 Create `web/waitlist/app/layout.tsx` with SEO metadata and font configuration
- [x] 4.2 Create `web/waitlist/app/page.tsx` with initial clean TugTog branded starter content
- [x] 4.3 Create `web/waitlist/.env.example` with Supabase environment variable placeholders

## 5. Verification & Installation

- [x] 5.1 Run `npm install` in `web/waitlist` to install Node dependencies
- [x] 5.2 Test local dev build using `npm run build` inside `web/waitlist` to confirm zero build errors
