# Navigation and Marketplace Feed Design Document

## 1. Goal Description
The objective is to implement a unified navigation container and a rich marketplace feed screen in the TugTog application. The app currently opens directly into the scanner. We will add a floating bottom navigation bar utilizing a frosted glass (BackdropFilter blur) design. The navigation will hold three tabs: Browse (Marketplace Feed), Scan/List, and Profile. The design will be platform-adaptive (feeling native on both iOS and Android) and use unified Lucide Icons for high-quality, modern stroke visuals.

## 2. Architecture & Component Breakdown

We will introduce the following components:
1. **`MainNavigationScreen`:** The root widget container holding a bottom floating frosted glass navigation bar and a stack of tabs using `IndexedStack` to preserve the camera/scanner state.
2. **`MarketplaceFeedScreen`:** Allows users to search and browse listings. Queries active, unsold listings from Supabase, joining with the `profiles` table to render seller details.
3. **`ListingDetailScreen`:** Displays detailed item information (genres, year, condition grade, play-test details) and a checkout CTA.
4. **`ProfileScreen` / Onboarding Screen:** If the user is unauthenticated, renders a sleek email/password authentication screen. If authenticated, renders user profile, role details, listing metrics, and active orders.

## 3. UI/UX Specifications

### A. Floating Frosted Glass Navigation Bar
* **Pill Container:** Sits floating above the active tab view, offset from the bottom edges (`bottom: 24`, `left: 16`, `right: 16`).
* **Visual Styling:** Frosted glass using `BackdropFilter` with `ImageFilter.blur(sigmaX: 10, sigmaY: 10)`. Translucent background (`Colors.white.withOpacity(0.7)` for Light Mode, `Colors.black.withOpacity(0.7)` for Dark Mode).
* **Border:** Thin border matching the theme (`AppTheme.borderWidth` with theme colors) to lock in the frosted card aesthetic.
* **Unified Icons:** Use Lucide Icons for tabs:
  * Browse Tab: `LucideIcons.music` or `LucideIcons.disc`
  * Scan/List Tab: `LucideIcons.scanLine` or `LucideIcons.camera`
  * Profile Tab: `LucideIcons.user`

### B. Platform Adaptation
* **iOS Navigation & Views:**
  * Uses `CupertinoPageScaffold` or matching design for profile forms and headers.
  * Cupertino-sliding segmented control for filtering media types (`All` / `CD` / `Vinyl`).
  * iOS-native slide-over route transitions for detail screens.
* **Android Navigation & Views:**
  * Uses standard Material 3 Scaffolds.
  * Material Filter Chips with scale animations.
  * Zoom/Fade transitions.

### C. Marketplace Feed Grid
* **Search Header:** Sleek search text field with frosted card background.
* **Listing Card Layout:**
  * Rounded container with thin border and clean elevation.
  * Large cover art (network image with authenticated Discogs header).
  * Bold price text (₱ 350.00) in rose color.
  * Condition pills (MINT, VG+, GOOD) with color-coded borders.
  * Micro-animations: Scale-up feedback on card taps.

### D. Authentication Screen (Profile Tab)
* Sleek Email, Password, and Username form with a smooth login/register state toggle.
* Handles login and signup directly with Supabase auth.
* Auto-creates user profiles via database triggers when signing up.

## 4. Verification and Testing Plan
1. **Adaptive Rendering Test:** Verify that on iOS emulator/device, the app utilizes iOS segmented control styling and sliding page transitions. On Android, it renders Material chips and standard Material transitions.
2. **Scanner State Preservation Test:** Open the Scan tab, let the camera turn on. Switch to Browse tab. Switch back to Scan tab. Verify that the camera session is *not* re-initialized and remains active instantly without lag.
3. **Authentication & Profile Flow:** Register a new user, check that it inserts into Supabase `profiles` table. Log out and log in again to confirm the session persists.
