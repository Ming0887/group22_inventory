# SmartStock • GPS & Camera Edition

Flutter coursework front-end, based on the previously designed **SmartStock Studio Edition**.
This is a **source overlay for an existing Flutter Android Studio project**, not a prebuilt APK.

## Implemented (real, not mocked)

- **GPS:** uses `geolocator` to ask for foreground location permission and obtain the **actual device position**. No hardcoded student location is substituted for GPS.
- **Map & nearby facility locator:** uses `flutter_map` with OpenStreetMap tiles, queries real registered supermarkets, convenience stores, greengrocers and wholesalers within **5 km** using the public Overpass service, sorts results by straight-line distance, and opens directions in Google Maps/browser using `url_launcher`.
- **Interactive Data Submission:** Camera / Gallery via `image_picker`, photo preview/remove, lost-data recovery attempt on Android, category, SKU, name, quantity, minimum stock, expiry picker, notes and validation. Shared form supports Add **and** Edit.
- **Local offline persistence:** product text and local photo file path saved in SQLite (`sqflite`); selected photos copied out of the temporary ImagePicker cache to `path_provider`'s documents directory. Inventory stays after app restart.
- **Reactive local dashboard:** an `InventoryViewModel` (`ChangeNotifier`) updates Dashboard and Inventory when SQLite changes. **Not connected to a backend API** yet, so the requirement for API-driven MVVM/BLoC is only partial.
- **Existing screens retained:** Login, Dashboard, Inventory, Product Detail, Add Product, Alerts, Profile, Settings and subpages.

## Quick installation into your EXISTING Android Studio Flutter project

1. Back up the original `lib/`, `pubspec.yaml`, and `android/app/src/main/AndroidManifest.xml`.
2. Copy this ZIP's **`lib/`** folder into your Flutter project, replacing its old `lib/`.
3. In your existing **`pubspec.yaml`**, merge the dependencies from the bundled `pubspec.yaml` (or replace the file ONLY if your current project has no additional packages/assets). Do not accidentally remove existing project assets.
4. In `android/app/src/main/AndroidManifest.xml` add these *directly under `<manifest>`*:
   ```xml
   <uses-permission android:name="android.permission.INTERNET" />
   <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION" />
   <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />
   ```
   A complete sample manifest is included at the same relative path in this ZIP, but do NOT overwrite a customized MainActivity without checking it.
5. Check **Android `compileSdk` ≥ 35** and **`minSdk` ≥ 24** in `android/app/build.gradle` or `android/app/build.gradle.kts`, as required by current plugins. For Kotlin DSL, e.g. `compileSdk = 35; minSdk = 24`. Keep your existing `namespace` and `applicationId`.
6. Set a distinct real `userAgentPackageName` in `lib/screens/nearby_stores_screen.dart` instead of the demonstration `com.group22.smartstock` (important for the OpenStreetMap tile service policy).
7. Run:
   ```bash
   flutter --version
   flutter pub get
   flutter run
   ```
   Use a recent stable Flutter SDK (Dart **3.9+** is recommended for these dependency versions). If pub resolution fails, update Flutter; don't remove plugin entries.
8. **To support iOS**, add the entries in `setup/ios_info_plist_additions.xml` inside your original `ios/Runner/Info.plist` `<dict>` element. iOS native files are not overwritten here.

## Demo script for lecturer

**GPS / c):** Login with any syntactically valid email and 6+ character password (front-end prototype), tap **Nearby** in the bottom bar, press **Use my current location**, approve location permission, see the GPS coordinates + real OSM map + actual nearby mapped stores sorted by distance. Tap a pin to select it, then tap **Directions** to open routing externally. You can also enter Nearby through Dashboard or Profile. On emulator, set a realistic test GPS position in **Extended Controls → Location**.

**Interactive submission / d):** Tap **Add**, tap **Add product image**, select **Take a photo** or **Choose from gallery**, see the preview, fill product name/category/quantity/minimum stock/expiry and tap **Save product**. The product appears in Inventory, with the picture and status. Try blank name, negative/non-integer quantity and missing expiry to show validation. Go to Inventory → three-dot menu → Edit to replace/remove image. Restart the app to prove SQLite persistence.

## Important limitation / honest rubric mapping

| CLO feature | Status |
|---|---|
| a) Secure authentication with tokens/API | **Not implemented**. Existing Login UI only validates text. |
| b) Reactive MVVM/BLoC Dashboard from API | **Partly implemented**. Uses ChangeNotifier ViewModel over SQLite; no API endpoint yet. |
| c) GPS + live map + nearest facility locator | **Implemented** for mapped nearby retail/restocking outlets, subject to user permission, GPS, internet and OSM data availability. |
| d) Camera/Gallery + validated product submission | **Implemented locally** (SQLite + stored image); remote upload API not included. |
| e) Local offline caching | **Implemented** for product records and photos. Sync to remote API is not implemented. |
| f) Asynchronous notifications | **Not implemented** as push/scheduled notifications; the existing in-app Alerts page remains available. |

## Disclosure

- Location is requested only after tapping the GPS action. When searching, your latitude/longitude is sent over HTTPS to the **third-party public Overpass API** to find nearby mapped stores. Tapping Directions opens Google Maps/browser with destination coordinates.
- Public Overpass may be slow, temporarily unavailable, or rate-limited. The page shows errors/retry; the app does not fabricate shops. Mapped supermarkets/convenience stores may **not** be wholesale suppliers. Availability and opening hours are **not checked**.
- Map tiles and place search require connectivity. **Inventory text/photos work offline**, but the map is not an offline map.
- This demo uses the OpenStreetMap public tile server; follow its tile-usage policy and include attribution. For production use a compliant map provider and a service with a formal availability guarantee.
- `image_picker` Android camera/gallery normally needs no extra manifest entries; iOS needs camera/library usage strings. Photos stay **on device** until backend integration.
- The app's sample Login / Password / Privacy switches are front-end demonstrations, NOT a secure production authentication system. Do not enter real credentials.

## Source layout

```
lib/
  main.dart
  models/product.dart, nearby_place.dart
  viewmodels/inventory_view_model.dart
  services/inventory_database.dart, product_image_storage.dart,
           location_service.dart, nearby_places_service.dart
  screens/login_screen.dart, main_navigation.dart, dashboard_screen.dart,
          inventory_screen.dart, add_product_screen.dart,
          edit_product_screen.dart, nearby_stores_screen.dart,
          product_detail_screen.dart, alerts_screen.dart, profile_screen.dart
  screens/settings/ (8 standalone pages)
  widgets/design_widgets.dart, product_editor_form.dart, product_widgets.dart,
          settings_widgets.dart
  utils/app_colors.dart, app_theme.dart, helpers.dart
```

**Android** target. The ZIP includes `android/app/src/main/AndroidManifest.xml` template and iOS permission additions. For a totally new Flutter project, create the standard Flutter skeleton first with `flutter create smartstock` and then overlay these files.

## Fresh setup patch
This overlay fixes the unescaped regex dollar sign, constructs light and dark themes independently, sets a theme-aware cardColor, adjusts shared headings and the dark-mode switch, and adds a navigation rail for wide screens (700 dp and height >= 500 dp). The sample app ID is com.group22.smartstock; keep it aligned with your generated Android applicationId. These changes were reviewed statically; Flutter and Android SDK were not available to compile or test this patch. Test phone and tablet layouts and dark mode locally. Backend limitations above remain unchanged.
