# TugTog Flutter Design System Guidelines

This document outlines the standardized design principles, layout patterns, and component styling rules for the TugTog Flutter mobile client. Future agents and developer tools **must** consult and adhere to these guidelines to ensure visual consistency and a premium user experience across all screens and widgets.

---

## 1. Visual Aesthetics & Philosophy

TugTog adopts a sleek, modern dark/light hybrid design focused on physical music media. The visual design system prioritizes:
- **Depth & Dimension**: Subtle layering of cards, overlay shadows, and smooth micro-animations.
- **Visual Harmony**: Concentric corner radii where nested child elements align perfectly with parent outlines.
- **Haptic & Visual Feedback**: Touch actions must provide instant, delightful responses (scale changes, haptic feedback).
- **Theme Parity**: Complete, high-contrast support for both Light and Dark modes.

---

## 2. Color System

Primary theme definitions reside in [app_theme.dart](file:///Users/danielbiacan/Desktop/TugTog/lib/theme/app_theme.dart).

### Theme Colors

| Role | Light Theme (Hex / Value) | Dark Theme (Hex / Value) | Usage / Notes |
| :--- | :--- | :--- | :--- |
| **Primary** | `Color(0xFF8B5CF6)` (Purple) | `Color(0xFF8B5CF6)` (Purple) | Brand identity, primary buttons, accents. |
| **Secondary** | `Color(0xFFA78BFA)` | `Color(0xFFA78BFA)` | Active indicators, secondary text/borders. |
| **Accent** | `Color(0xFF6D28D9)` | `Color(0xFFC4B5FD)` | Interactive highlights, links, badges. |
| **Background** | `Color(0xFFFAFAFA)` (Off-white) | `Color(0xFF18181B)` (Dark Grey) | Scaffold background. |
| **Surface** | `Colors.white` | `Color(0xFF27272A)` (Charcoal) | Cards, sheets, floating container surfaces. |
| **Foreground / Text** | `Color(0xFF18181B)` | `Color(0xFFFAFAFA)` | High-contrast body and heading text. |
| **Secondary Text** | `Color(0xFF52525B)` | `Color(0xFFA1A1AA)` | Descriptions, dates, counts. |
| **Muted** | `Color(0xFFE4E4E7)` | `Color(0xFF3F3F46)` | Inactive widgets, structural borders. |
| **Error** | `Color(0xFFEF4444)` (Red) | `Color(0xFFEF4444)` (Red) | Validation states, destructive items. |

---

## 3. Concentric Corner Radii (Corner Radius Rule)

To prevent visual distortions (where inner corners appear awkwardly sharp or overlap improperly), TugTog implements **concentric corner scaling**:

$$\text{Inner Corner Radius} = \text{Outer Corner Radius} - \text{Padding/Margin}$$

### Standard Values

- **Outer Containers** (e.g. `Card`, modals, Bottom Sheets, major layout borders):
  - **Border Radius**: `16.0` or `20.0`
- **Input Fields & Text Fields**:
  - **Border Radius**: `16.0`
- **Inner Child Elements** (e.g. media thumbnails, badges, tag chips, button containers nested within a Card):
  - **Border Radius**: `8.0` or `10.0`

### Flutter Code Pattern (Concentric Card & Image)
```dart
Card(
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(16.0), // Outer Corner Radius
  ),
  child: Padding(
    padding: const EdgeInsets.all(8.0), // Padding/Margin = 8.0
    child: ClipRRect(
      borderRadius: BorderRadius.circular(8.0), // Inner Corner Radius (16.0 - 8.0 = 8.0)
      child: Image.network(...),
    ),
  ),
)
```

---

## 4. Input Fields & Form Styling

Input fields in TugTog are optimized to be compact, clear, and spacious. Do not use borderless styles that lack structural boundary boxes in standard forms.

### Design Specifications

1. **Floating Label (Save Space)**:
   - Labels must float **on top of the border** when focused or containing values. Set `labelText` (rather than separate header text widgets) so that Flutter handles the animation naturally, avoiding extra vertical space.
   - Set `alignLabelWithHint: true` for multiline fields.
2. **Padding Guidelines**:
   - `contentPadding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0)` to keep components slim.
3. **Borders & Focus States**:
   - **Idle Border**: Subtle line border (`BorderSide(color: isDark ? Colors.white24 : Colors.black12)`) with border radius `16.0`.
   - **Focused Border**: Distinct colored border (`BorderSide(color: isDark ? AppColors.darkPrimary : AppColors.primary, width: 1.5)`) with border radius `16.0`.
   - **Filled style**: Fill inputs with a slight background tint (`AppColors.surface` or `AppColors.darkSurface`) to indicate interactivity.

### Flutter Code Pattern
```dart
TextFormField(
  controller: controller,
  decoration: InputDecoration(
    labelText: 'FIELD LABEL',
    labelStyle: TextStyle(
      fontWeight: FontWeight.bold,
      color: isDark ? Colors.white70 : Colors.black87,
      fontSize: 13,
    ),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: isDark ? Colors.white30 : Colors.black26),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: isDark ? Colors.white24 : Colors.black12),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(
        color: isDark ? AppColors.darkPrimary : AppColors.primary,
        width: 1.5,
      ),
    ),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
  ),
)
```

---

## 5. Glassmorphism & Overlay Styles

To make interfaces feel premium (such as popups, status indicators, and headers), use glassmorphism elements featuring background blurs and fine semi-transparent outlines.

### Overlay Parameters

- **Background opacity**: `Colors.black.withValues(alpha: 0.65)` (or similar dark tint).
- **Backdrop blur**: Use `BackdropFilter` with `ImageFilter.blur(sigmaX: 5.0, sigmaY: 5.0)`.
- **Border outline**: Fine border highlight `Border.all(color: Colors.white24, width: 0.5)`.

### Flutter Code Pattern
```dart
ClipRRect(
  borderRadius: BorderRadius.circular(20),
  child: BackdropFilter(
    filter: ImageFilter.blur(sigmaX: 5.0, sigmaY: 5.0),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white24, width: 0.5),
      ),
      child: Row(...),
    ),
  ),
)
```

---

## 6. Micro-animations & Tactile Feedback

Static components feel dead. Any user interaction must respond with tactile scale transitions and swift timing.

### Interactive Components

1. **Haptic Feedback**:
   - Every tap start (`onTapDown` / `onPressed`) must invoke `HapticFeedback.lightImpact()`.
2. **Interactive Cards (`InteractiveCard`)**:
   - Wrapping card interactions in `GestureDetector` that scales down on press.
   - **Scale range**: Scale down to `0.96` (for general cards) or `0.85` (for tiny floating components).
   - **Duration**: `100ms` using `Curves.easeOutCubic`.
3. **Interactive Buttons (`BouncingButton`)**:
   - Scales down to `0.95` on tap over `120ms` (`Curves.easeOutCubic`).
   - Opacity dims to `0.5` with `200ms` transition when disabled (`onPressed == null`).
   - Shadows shrink slightly on press (e.g. blur radius transitions from `12` down to `4`, offset from `(0, 6)` to `(0, 2)`).
   - **Translucent Background Rule (Prevent Blurry Smudges)**: Never apply shadows (`boxShadow`) directly under buttons, cards, or containers that use translucent/semi-transparent background colors (e.g. `Colors.black.withValues(alpha: 0.04)`). If a background has transparency, the shadow underneath will bleed through, creating a muddy, blurry smudge. To maintain design crispness, either use a solid background (e.g., `Color(0xFFE4E4E7)` or `Color(0xFFF4F4F5)` in light mode, and `Color(0xFF27272A)` in dark mode) or set the shadow color to transparent.

---

## 7. Typography Hierarchy

Consistent type scales ensure high readability:

- **Headline Large**: `32sp`, Bold/ExtraBold (Font Weight: `w800`), default foreground color. Used for screen/section headers.
- **Headline Medium**: `24sp`, Bold (Font Weight: `w700`). Used for sub-sections.
- **Title Large**: `20sp`, Bold (Font Weight: `w700`). Used for titles, modal titles.
- **Body Large**: `16sp`, Normal (Height: `1.4`). Used for readable lists, form input inputs, primary descriptions.
- **Body Medium**: `14sp`, Normal (Height: `1.4`). Used for sub-text, meta descriptions, secondary lines.
- **Micro/Badge**: `8sp` to `10sp`, Bold (Font Weight: `bold`). Used for status tags, metadata badges, counts.

---

## 8. Layout Philosophy & Cardless Screens

To maintain a clean, high-velocity design aesthetic, TugTog emphasizes reducing card boxes on layout headers and dashboards:
- **Cardless Headers**: Profile headers and personal pages must sit directly on the Scaffold background. Avoid wrapping the entire top section in border-outlined cards or adding shadows to user summaries.
- **Typographic Grouping**: Statistics (followers, likes) and user traits should be placed in clear typographic lines. Rather than surrounding every metric in a card/chip, use layout hierarchies and raw numbers in parentheses adjacent to items (e.g. `(5)` for reviews/transactions count).
- **Spacious Width Bios**: Let descriptions/bios span the full width below key rows, allowing content to flow naturally without bounding boxes.

---

## 9. Custom Sliding Tab Bars

TugTog features custom pill-styled tab bars (`ProfileTabBar`, `MediaTypeSelector`) that deliver premium visual animation:
- **Interactive Background Pills**: Tab indicators should be structured as capsule shapes with rounded borders (`BorderRadius.circular(100)`) and subtle dark/light contrast backgrounds.
- **Tab Controller Animation Sync**: In tabbed layouts, the indicator capsule position must be synchronized with the page swipe gestures. Bind the indicator's offset directly to the `TabController.animation.value` (multiplied by the tab's segment width) rather than tracking static integer indexes. This allows the indicator to slide continuously and smoothly under the user's finger.
- **Press & Drag Feedback**:
  - The capsule must scale down to `0.90` on tap or horizontal swipe, matching the scale action of `MediaTypeSelector`.
  - When swiping or dragging across tabs, trigger `HapticFeedback.selectionClick()` to verify tactile index boundaries.
- **Avoid Content Animations**: While headers and views can gently fade/slide in on load, avoid wrapping scroll grid items (like listing cards or order lists) in entry slide-up animations. Grid items should render instantly to keep scroll performance premium.

---

## 10. Messaging & Chat UI Standards

TugTog features a real-time negotiation chat room screen designed to maintain the app's premium visual aesthetics:

- **Glassmorphic Listing Header Banner**:
  - Pinned at the top of the chat room. Includes a listing image thumbnail ($40 \times 40$ with concentric $8.0$ corner radius) adjacent to the title/price information and a direct "Buy Now" button.
- **Reversed Message Layout**:
  - The chat list uses a reversed message feed (`reverse: true` on `ListView.builder`) so messages start at the bottom of the viewport, with the latest message always pinned nearest the input bar.
- **Message Timestamps**:
  - Render time labels (`9sp` or `8sp` font size with muted text color) directly below each text bubble, offset to the right for `isMe` and left for incoming messages. For special blocks like `ChatOfferBubble`, embed the timestamp directly in the card's bottom-right corner.
- **Capsule Inputs & Safe Area Padding**:
  - To respect notch indicators on modern mobile devices, the message input bar **must** be wrapped in a `SafeArea(top: false)` to prevent it from sitting too close to the bottom screen edge.
  - The input `TextFormField` must adopt a capsule shape (`BorderRadius.circular(24.0)` or higher) with a filled background (`Color(0xFF27272A)` in dark mode, `Color(0xFFF4F4F5)` in light mode) and thin borders.
  - All accessory row buttons (such as Tag and Send) must match the capsule input's border radius (`24.0` or circular pill shape).

