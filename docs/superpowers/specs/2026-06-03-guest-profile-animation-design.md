# Guest Profile Animation Redesign Spec

## Background & Goal
In the TugTog client app, the `GuestProfileView` widget displays an onboarding/marketing visual that demonstrates the core seller workflow: scanning media barcodes to quickly fetch metadata and list items. 

The previous animation loop did not capture this scanning and listing sequence accurately. The goal of this redesign is to implement a smooth, looping sequence:
1. The **barcode is visible**.
2. A **red laser line sweeps down** once to scan it.
3. The **barcode and laser fade out** immediately post-scan.
4. **Album art pops up** (scaling and fading in) using high-quality local mockups to simulate a successful match.
5. The album art is held on screen for visibility.
6. The **album art scales down and fades out** while the **barcode fades back in** at the center to restart the loop.

---

## Architecture & Timing Model
We will use a single `AnimationController` with a total duration of `4200ms` to choreograph the entire cycle using `Interval` curves.

```
Timeline: 0.0 -----------------------------------------------------> 1.0 (4200ms)
Laser Y:  [=== Sweep Down ===] (0.0 to 0.3)
Laser Op: [=== Active ===] -> Fade (0.0 to 0.35)
Barcode:  [=== Fully Visible ===] -> Fade Out (0.3 to 0.4) ............ Fade In (0.85 to 1.0)
Album:    ............................. Pop Up (0.4 to 0.55) -> Hold -> Scale Down & Fade Out (0.85 to 1.0)
```

### Detailed Intervals
1. **Barcode Opacity**:
   - `[0.0, 0.30]`: `1.0` (Fully visible during scanning sweep)
   - `[0.30, 0.40]`: `1.0 -> 0.0` (Fades out post-scan)
   - `[0.40, 0.85]`: `0.0` (Hidden while album art is shown)
   - `[0.85, 1.00]`: `0.0 -> 1.0` (Fades back in during loop reset)

2. **Scan Laser Line**:
   - **Position Y**: `[0.0, 0.30]` mapping `24.0 -> 132.0` (using `Curves.easeInOutSine`)
   - **Opacity**:
     - `[0.0, 0.30]`: `1.0`
     - `[0.30, 0.35]`: `1.0 -> 0.0` (Quick post-scan fade)
     - `[0.35, 1.00]`: `0.0`

3. **Album Art**:
   - **Scale**:
     - `[0.0, 0.40]`: `0.0`
     - `[0.40, 0.55]`: `0.0 -> 1.0` (using `Curves.easeOutBack` for a springy popup feel)
     - `[0.55, 0.85]`: `1.0`
     - `[0.85, 1.00]`: `1.0 -> 0.9` (Transitions out)
   - **Opacity**:
     - `[0.0, 0.40]`: `0.0`
     - `[0.40, 0.50]`: `0.0 -> 1.0` (Fades in quickly)
     - `[0.50, 0.85]`: `1.0`
     - `[0.85, 1.00]`: `1.0 -> 0.0` (Fades out as barcode fades in)

---

## Design System & Styling Alignments
To ensure alignment with the [TugTog Flutter Design System Guidelines](file:///Users/danielbiacan/Desktop/TugTog/DESIGN.md):
- **Concentric Corners**: The album art container will be formatted with a border radius of `16.0` (outer boundary of `120x120` size) and the nested child image will clip cleanly with `clipBehavior: Clip.antiAlias`.
- **Glow Accents**: The red scanning line will feature double glow effects (`BoxShadow` with `blurRadius: 12` and a secondary `spreadRadius: 2` shadow) to emphasize depth.
- **Theme Support**: The background colors and shadow layers will adapt automatically to light and dark theme configurations.

---

## Verification Plan
1. **Visual Continuous Loop Test**: Open the profile screen in guest mode, observe that the barcode starts fully visible, the laser sweeps down, the barcode disappears, album art pops in, holds, and then fades out as the barcode reappears.
2. **Transition Smoothness**: Ensure that the crossfade between album art scale-down and barcode fade-in has no visible flashes or timing gaps.
3. **Disposal / Leak Verification**: Verify that the animation controller is properly disposed of when switching tabs or navigating away to prevent memory leaks.
