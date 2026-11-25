# Responsive Audit — mahwar

- **Date:** 2026-11-24
- **Project root:** `D:\projects\mahwar`
- **Flutter constraint:** Dart SDK `^3.12.1` (no explicit Flutter constraint)
- **Platforms audited:** Android, iOS (tablet / foldable behaviour included)
- **Text direction:** RTL + LTR (Arabic default, English alternate)
- **Responsive packages:** none (no screenutil / responsive_framework / breakpoints helper)
- **Scope:** `lib/` (301 Dart files, generated files excluded), `pubspec.yaml`,
  `android/app/src/main/AndroidManifest.xml`, `ios/Runner/Info.plist`
- **Method:** static analysis only (no code was modified, the app was not run)

## 1. Executive summary

**Responsive score: 7.8/10**

Biggest risk: standalone list screens (`/orders-history`, `/notifications`, `/profile`,
provider details) do not inset their body for the bottom system UI, so the last row can
slide under the home indicator / gesture bar on notched iPhones and gesture-nav Android.
Overall adaptive strategy: phone-first and solid on 320–440 dp (SafeArea on 48 of 48
Scaffolds, scroll-first layouts, a global text-scale clamp), but there is **no
large-screen strategy at all** — fixed 3-column grids and a full-width
`BottomNavigationBar` on tablets.
Best strength: text scaling is clamped globally to 0.9–1.3 in one place
(`lib/main.dart:209`), and grid tiles wrap their content in `FittedBox(scaleDown)`, which
removes the classic "big fonts break card rows" failure mode.

| Severity | Issues |
|----------|--------|
| 🔴 Critical | 0 |
| 🟠 Medium | 4 |
| 🟡 Minor | 3 |
| Needs verification (included above) | 1 |

**Top 5 most urgent**
1. #1 — Body not inset for the bottom system UI on screens without a bottom bar — `lib/features/orders_history/orders_history_screen.dart:245`
2. #2 — Fixed 3-column grids stretch 4× on tablets — `lib/features/owner_home/widgets/services_grid.dart:101`
3. #3 — No large-screen navigation or max content width — `lib/features/owner_home/owner_home_screen.dart:1452`
4. #4 — Landscape layout not adapted (⚠ needs verification) — `lib/features/more_services/more_services_screen.dart:45`
5. #5 — Physical `right:`/`left:` margins in an RTL-first app — `lib/features/profile/widgets/working_hours_day_card.dart:70`

## 2. Issues

| # | Severity | File:line | Category | Issue | Impacted devices | Violated rule (source) |
|---|----------|-----------|----------|-------|------------------|------------------------|
| 1 | 🟠 | `lib/features/orders_history/orders_history_screen.dart:245` (+4 more) | C06 SafeArea | Body of Scaffolds without `bottomNavigationBar` is not inset for the bottom gesture area; list padding is 8–28 dp < 34 pt home indicator | iPhone Pro Max (home indicator), Android 15 gesture nav, all notched phones | STD-SAFE-1 (Flutter: Scaffold / SafeArea) |
| 2 | 🟠 | `lib/features/owner_home/widgets/services_grid.dart:101` (+2 more) | C02 Grids | Three fixed `crossAxisCount: 3` grids with no max extent: cells grow from ≈95 dp to ≈400 dp on a 1280 dp tablet | Pixel Tablet, iPad (820–1024), Pixel Fold unfolded (673) | STD-ADAPT-1 (Material window size classes) |
| 3 | 🟠 | `lib/features/owner_home/owner_home_screen.dart:1452` (+3 more) | C12 Large screens | No `NavigationRail`/`NavigationDrawer`/max-width anywhere; bottom bar and page content span the full tablet width | Pixel Tablet, iPad landscape | STD-ADAPT-2 (Material adaptive navigation) |
| 4 | 🟠 ⚠ Needs verification | `lib/features/more_services/more_services_screen.dart:45` | C01/C05 Layout | Landscape is allowed on both platforms but nothing adapts to it; fixed 84 dp icon + 50 dp button + `Spacer`s in a non-scrollable `Column` overflow at 640×360 with 1.3× text | iPhone Pro Max landscape, small Android landscape | STD-LAND-1 (orientation change) |
| 5 | 🟡 | `lib/features/profile/widgets/working_hours_day_card.dart:70` (+4 more) | C11 RTL | Physical `EdgeInsets.only(right:/left:)` puts the gap on the outer edge in Arabic instead of between badge and label | RTL (Arabic) on all devices | STD-RTL-1 (EdgeInsetsDirectional) |
| 6 | 🟡 | `lib/features/splash_onboarding/onboarding_screen.dart:92` (+6 more) | C15 Performance | `MediaQuery.of(context)` subscribes to every inherited change; `viewInsets` read through `MediaQuery.of` instead of `viewInsetsOf` | All devices (rebuild cost) | STD-PERF-1 (MediaQuery.sizeOf / *Of accessors) |
| 7 | 🟡 | `lib/core/constants/app_typography.dart:11` (+888 more) | C08 Typography | 889 inline `fontSize:` literals, almost no use of the theme text styles — no visible defect, maintainability risk | All devices | STD-TYPE-1 (Typography scale) |

## 3. Issue details

### #1 🟠 Bottom safe area missing on screens without a bottom bar

- **Category:** C06 SafeArea
- **Locations:**
  - `lib/features/orders_history/orders_history_screen.dart:245` (Scaffold) and `:295`
  - `lib/features/notifications/notifications_screen.dart:40` (Scaffold) and `:142`
  - `lib/features/profile/profile_screen.dart:38` (Scaffold) and `:62`
  - `lib/features/provider_selection/provider_details_screen.dart:387` and `:438`
  - `lib/features/support/support_ticket_screen.dart:134`
- **Code:**
  ```dart
  return Scaffold(
    backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
    appBar: AppBar(
      ...
    ),
    body: skeletonVisible
  ```
  and the list that follows it:
  ```dart
  child: ListView.builder(
    padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
  ```
- **Why it is a problem:** `Scaffold` removes the bottom `MediaQuery` padding **only**
  when a `bottomNavigationBar` or `persistentFooterButtons` is present
  (`_ScaffoldSlot.body`, `removeBottomPadding: widget.bottomNavigationBar != null || …`
  in the Flutter SDK `scaffold.dart`). These five screens have none, so their body runs
  to the physical bottom edge, and the trailing padding (8 dp in order history, 24 dp in
  notifications, 28 dp in profile) is smaller than the inset it replaces — 34 pt on
  iPhone Pro Max (home indicator) and 24 dp on Android 15 gesture navigation. The last
  list item is partly covered and cannot be scrolled clear.
- **Impacted devices:** iPhone with home indicator (X and later), Android with gesture
  navigation, all phones in the reference set.
- **Recommended fix (direction):** Wrap the body in `SafeArea(top: false)` on these
  screens (the AppBar already handles the top), or add
  `MediaQuery.paddingOf(context).bottom` to the trailing list padding.
- **Status:** Confirmed (framework semantics, verified against the installed Flutter SDK).

### #2 🟠 Fixed 3-column grids on large screens

- **Category:** C02 Grids & lists
- **Locations:**
  - `lib/features/owner_home/widgets/services_grid.dart:101`
  - `lib/features/vehicles/widgets/brand_step.dart:113`
  - `lib/features/vehicles/widgets/color_step.dart:77`
- **Code:**
  ```dart
  child: GridView.builder(
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: 3,
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 0.95,
    ),
  ```
- **Why it is a problem:** columns are capped at 3 regardless of width. On a 360 dp
  phone the services cell is `(360 − 40 padding − 20 card padding − 16 spacing) / 3 ≈
  94.7 dp`; on a 1280 dp tablet it is `(1280 − 60 − 16) / 3 ≈ 401 dp` — **4.2× wider and
  4.2× taller** (`401 / 0.95 ≈ 422 dp`). Inside each cell the icon tile stays 68 dp and
  the label 12 sp, so a tablet shows two rows of mostly empty boxes ≈ 850 dp tall that
  push everything below them off-screen. The vehicle grids behave the same way
  (`brand_step`: 100 dp → 406 dp; `color_step`: 405 × 519 dp cells).
- **Impacted devices:** Pixel Tablet 1280×800, iPad 820–1024, Pixel Fold unfolded (673).
- **Recommended fix (direction):** Switch to
  `SliverGridDelegateWithMaxCrossAxisExtent` (≈140–160 dp for services, ≈160 dp for
  brands) or compute the column count from the available width.
- **Status:** Confirmed.

### #3 🟠 No large-screen navigation or max content width

- **Category:** C12 Large screens
- **Locations:**
  - `lib/features/owner_home/owner_home_screen.dart:1452` (BottomNavigationBar)
  - `lib/features/provider_home/provider_home_screen.dart:2538` (BottomNavigationBar)
  - `lib/features/orders_history/orders_history_screen.dart:290` (full-width list)
  - `lib/features/profile/profile_screen.dart:62` (full-width column)
- **Code:**
  ```dart
  child: BottomNavigationBar(
    currentIndex: _currentIndex,
    onTap: (index) {
      _selectTab(index);
  ```
- **Why it is a problem:** there is no `NavigationRail`, `NavigationDrawer`,
  `AdaptiveScaffold` or width cap on the two main tabs (`grep` finds none in `lib/`).
  On a 1280 dp tablet the bottom bar stretches to 320 dp per item — thumbs rest at the
  bottom centre while targets sit at the far corners — and the home/dashboard columns
  run edge to edge, with long Arabic lines across the full 1280 dp. The only width caps
  in the app are on login (520), support dialog (480) and the "more services" body (300).
- **Impacted devices:** Pixel Tablet, iPad landscape and portrait, ChromeOS-class
  windows.
- **Recommended fix (direction):** At ≥ 600 dp switch the two home shells to a
  `NavigationRail`, and cap the content column at ≈ 700 dp centred (the login screen
  already demonstrates the pattern).
- **Status:** Confirmed.

### #4 🟠 ⚠ Needs verification — Landscape is allowed but not adapted

- **Category:** C01 fixed sizes / C05 orientation
- **Locations:**
  - `lib/features/more_services/more_services_screen.dart:45`
  - `lib/features/service_request/widgets/location_picker_widget.dart:220`
  - `ios/Runner/Info.plist:75` (landscape declared for iPhone), `android/app/src/main/AndroidManifest.xml:31` (`configChanges` includes `orientation`, no `screenOrientation` lock)
- **Code:**
  ```dart
  body: SafeArea(
    child: Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(32, 0, 32, 28),
      child: Column(
        children: [
          const Spacer(flex: 3),
  ```
- **Why it is a problem:** nothing in `lib/` listens to orientation (no
  `OrientationBuilder`, no `Orientation.portrait` branch), while both platforms allow
  rotation. On a 640×360 landscape phone the body is ≈ 304 dp tall; the fixed children
  of this `Column` (84 dp icon + 26 gap + 34 dp title at 1.3× + 10 + ≈95 dp body at 1.3×
  + 50 dp button + 28 padding ≈ 327 dp) exceed it, and `Spacer` cannot shrink below
  zero, so a `RenderFlex overflowed` is expected. The service-request map is a fixed
  320 dp block (`location_picker_widget.dart:220`), leaving ~0 dp for the rest of that
  step in landscape.
- **Impacted devices:** iPhone Pro Max / Pro landscape, small Androids landscape.
- **Recommended fix (direction):** Make the "more services" body scrollable, and give
  the map a height that is a fraction of the available height (e.g. `LayoutBuilder` +
  `min(320, maxHeight * 0.5)`).
- **Status:** Needs verification — depends on final line counts after font metrics;
  rotate a small phone on the device and open `/more-services` and step 1 of the request.

### #5 🟡 Physical margins in an RTL-first app

- **Category:** C11 RTL
- **Locations:**
  - `lib/features/profile/widgets/working_hours_day_card.dart:70`, `:111`
  - `lib/features/select_user_type/widgets/feature_highlights_bar.dart:42`
  - `lib/core/widgets/account_exit_flow.dart:180` (asymmetric `fromLTRB(18, 16, 14, 16)`)
  - `lib/core/widgets/delete_account_dialog.dart:304` (asymmetric `fromLTRB(18, 18, 10, 0)`)
- **Code:**
  ```dart
  margin: const EdgeInsets.only(right: 8),
  decoration: BoxDecoration(
    color: AppColors.orangePrimary.withValues(alpha: 0.15),
    borderRadius: BorderRadius.circular(8),
  ),
  ```
- **Why it is a problem:** `EdgeInsets.only(right:)` is physical. In the Arabic (RTL)
  layout the "اليوم" / "خاص" badge is the **first** child of a `Row`, i.e. the rightmost
  one, so an 8 px right margin pushes it away from the card edge instead of creating the
  intended gap to the day name — the gap appears in English but is missing in Arabic.
  Same pattern in the highlights chips. The 95 `EdgeInsets.fromLTRB` calls are almost
  all symmetric (`20, x, 20, y`) and harmless; only the two asymmetric ones are listed.
- **Impacted devices:** Arabic locale on all devices (the default).
- **Recommended fix (direction):** Use `EdgeInsetsDirectional.only(end: 8)` /
  `fromSTEB` — the codebase already does this in
  `lib/features/more_services/more_services_screen.dart:44`.
- **Status:** Confirmed.

### #6 🟡 Broadcast `MediaQuery.of` dependencies

- **Category:** C15 Layout performance
- **Locations:**
  - `lib/features/splash_onboarding/onboarding_screen.dart:92` (`.size.width` in a tap handler)
  - `lib/features/splash_onboarding/onboarding_screen.dart:138` (`.padding.top`)
  - `lib/core/widgets/order_report_sheet.dart:110`, `lib/core/widgets/reason_choice_sheet.dart:118`,
    `lib/features/org_dashboard/widgets/org_unit_editor_sheet.dart:154`,
    `lib/features/price_revision/widgets/provider_price_change_sheet.dart:264`,
    `lib/features/provider_profile/widgets/review_report_sheet.dart:127`
- **Code:**
  ```dart
  bottom: MediaQuery.of(context).viewInsets.bottom,
  ```
- **Why it is a problem:** `MediaQuery.of` registers a dependency on the whole
  `MediaQueryData`, so these widgets rebuild on every size, padding, view-inset or
  scale change instead of only on the field they read. No visible defect; it is the
  documented Flutter guidance to use `MediaQuery.sizeOf` / `viewInsetsOf` / `paddingOf`.
- **Impacted devices:** all (cost only).
- **Recommended fix (direction):** Replace with the `*Of` accessors.
- **Status:** Confirmed.

### #7 🟡 Typography literals instead of a scale

- **Category:** C08 Typography
- **Locations:**
  - `lib/core/constants/app_typography.dart:11` (the only centralised styles, 7 uses)
  - 889 further `fontSize:` literals across `lib/` (e.g.
    `lib/core/services/app_messenger.dart:48`, `lib/core/widgets/delete_account_dialog.dart:258`)
- **Code:**
  ```dart
  static const TextStyle display = TextStyle(
    fontFamily: fontCairo,
    fontSize: 24,
  ```
- **Why it is a problem:** font sizes are effectively hardcoded per widget, so the
  layout does react to the system text scale (good) but not to a design token change,
  and there is no documented breakpoint at which type gets larger on tablets. Minor:
  nothing is broken today.
- **Impacted devices:** all (maintainability).
- **Recommended fix (direction):** Move the common sizes into `AppTypography` /
  `ThemeData.textTheme` and reference them; do this opportunistically, not as a sweep.
- **Status:** Confirmed.

## 4. Reported symptoms analysis

No symptoms were reported. The audit was requested to try the tool; nothing was observed
on a device for this run.

## 5. Strengths

- Global text-scale clamp in one place — `lib/main.dart:209` clamps the system scaler
  to 0.9–1.3 for the whole app, which is the single most effective guard against
  fixed-height rows breaking.
- SafeArea coverage is consistent: 48 `Scaffold`s and 48 `SafeArea`s, and every
  bottom-sheet body reads `viewInsets` so the keyboard never covers a field
  (`lib/core/widgets/reason_choice_sheet.dart:118` and 6 more).
- `resizeToAvoidBottomInset: false` is used nowhere; typing screens are scrollable
  (`lib/features/profile/edit_personal_info_screen.dart:39`,
  `lib/features/profile/change_password_screen.dart:39`).
- Grid tiles avoid narrow-cell overflow with `FittedBox(scaleDown)` —
  `lib/features/owner_home/widgets/services_grid.dart:151`,
  `lib/features/vehicles/widgets/brand_step.dart:169`.
- Login is already large-screen aware: `LayoutBuilder` + `maxWidth: 520`
  (`lib/features/auth/login_screen.dart:404`).
- Correct platform config: `configChanges` includes orientation/density/fontScale so
  Android does not recreate the activity (`android/app/src/main/AndroidManifest.xml:31`);
  iOS declares background location (`ios/Runner/Info.plist:92`), matching the
  background tracking comment in `lib/core/services/shared_location_settings.dart:49`.
- Exact-alarm permission is checked with a fallback to inexact instead of assuming
  (`lib/core/services/order_alarm_service.dart:325`).
- No `flutter_screenutil` / `sizer`, so no pathological "scale everything by screen
  width" behaviour; and no `TextAlign.left/right`, no `Positioned(left:)`, no
  `BorderRadius.only` corner literals (RTL-safe by construction).
- `IndexedStack` keeps all four tabs alive, so scroll positions survive tab switches
  without `PageStorageKey`.

## 6. Manual test plan

| Device / setting | Configuration | What to check |
|------------------|---------------|---------------|
| Small Phone | Android emulator 360 × 640 | #2 grid cells, request form with keyboard |
| Pixel 4 | 393 × 830 | #1 order-history last card vs gesture bar |
| Medium Phone | Android 412 × 915, API 35 (edge-to-edge) | #1 notifications/support last row, #3 nav spacing |
| Pixel Fold | fold / unfold on each tab | #2 grid jumps, #3 state kept across fold |
| Pixel Tablet | 1280 × 800 landscape + portrait | #2 columns, #3 rail/width, #1 bottom inset |
| iPhone SE | 375 × 667 | #4 landscape overflow, #5 Arabic badge spacing |
| iPhone Pro Max | 440 × 956 | #1 home indicator over last card, #2 cell size |
| Font 1.3× | both platforms (the app's max) | #4 more-services column, card labels |
| Landscape | iPhone + small Android | #4 map height and more-services overflow |
| RTL (Arabic) | default locale | #5 gaps around "اليوم" / "خاص" badges, chips |

Note: a 2.0× font test is not applicable — the app clamps text scale at 1.3 by design.
