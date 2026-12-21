# Animation Improvement Plans

Generated from `/improve-animations` at commit `7b71980` on branch `animation-improvements`.

| # | Plan | Severity | Status |
| --- | --- | --- | --- |
| 001 | [Introduce shared AppMotion tokens](001-motion-tokens.md) | LOW | DONE |
| 002 | [Fix floating `+` CTA press feedback](002-nav-cta-press-feedback.md) | HIGH | DONE |
| 003 | [Add Reduce Motion support to SpringSheetRoute](003-spring-sheet-reduced-motion.md) | HIGH | DONE |
| 004 | [Fix pill selector easing, GPU slide, and Reduce Motion](004-pill-selectors-easing-gpu-a11y.md) | HIGH | DONE |
| 005 | [Unify modal bottom sheets onto showSpringBottomSheet](005-unify-spring-bottom-sheets.md) | MEDIUM | DONE |
| 006 | [Add Reduce Motion guards and explicit implicit curves](006-reduced-motion-and-implicit-curves.md) | MEDIUM | DONE |
| 007 | [Animate top notification banner enter/exit](007-top-notification-transition.md) | MEDIUM | DONE |
| 008 | [Add favorite heart confirmation pulse and auth step AnimatedSize](008-favorite-heart-and-auth-step-polish.md) | LOW | DONE |

## Execution Order & Dependencies

1. **001** first — creates `lib/core/theme/app_motion.dart` required by 002, 003, 004, 006, 007, 008.
2. **002, 003, 004** (HIGH) — independent once 001 exists.
3. **005** — depends on 003 so unified sheets inherit Reduce Motion support.
4. **006, 007, 008** — independent once 001 exists (008 touches `auth_bottom_sheet.dart` and `forgot_password_sheet.dart`, so run after 005 to avoid edit overlap).
