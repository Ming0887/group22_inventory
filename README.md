# Smart Inventory & Expiration Tracker

Flutter coursework front-end, based on the previously designed **SmartStock Studio Edition**.
This is a **source overlay for an existing Flutter Android Studio project**, not a prebuilt APK.

## Six essential features (CLO 2 & CLO 3)

- **a) Authentication + token management:** Login and Registration call `POST /auth/login` and `POST /auth/register` when `API_BASE_URL` is supplied. Returned access tokens are stored with `flutter_secure_storage` (Android Keystore backed), restored at launch, included as `Bearer` tokens for inventory requests, and cleared on logout. An offline demo session is available only when no API URL is configured; it never saves a password and is not for production credentials.
- **b) Reactive MVVM dashboard + API:** `AuthViewModel` and `InventoryViewModel` are `ChangeNotifier` MVVM state holders. The dashboard, stock list and alert count redraw from the same observable product collection. With an API URL, the app cache-loads SQLite first, then refreshes `GET /products` asynchronously using the access token. Add, edit, and delete use authenticated `POST`, `PUT`, and `DELETE` product requests too.
- **GPS:** uses `geolocator` to ask for foreground location permission and obtain the **actual device position**. No hardcoded student location is substituted for GPS.
- **Map & nearby facility locator:** uses `flutter_map` with OpenStreetMap tiles, queries real registered supermarkets, convenience stores, greengrocers and wholesalers within **5 km** using the public Overpass service, sorts results by straight-line distance, and opens directions in Google Maps/browser using `url_launcher`.
- **Interactive Data Submission:** Camera / Gallery via `image_picker`, photo preview/remove, lost-data recovery attempt on Android, category, SKU, name, quantity, minimum stock, expiry picker, notes and validation. Shared form supports Add **and** Edit.
- **Local offline persistence:** product text and local photo file path are saved in SQLite (`sqflite`); selected photos are copied out of the temporary ImagePicker cache to `path_provider`'s documents directory. Both caches are separated by signed-in account, so a shared device does not show one account's offline inventory to another account. Inventory stays after app restart.
- **f) Asynchronous notifications:** on-device Android notifications summarise expired, expiring, or low-stock products after the asynchronous inventory load/update. Android 13+ asks for notification permission.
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
   <uses-permission android:name="android.permission.POST_NOTIFICATIONS" />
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

**Authentication / a):** Open **Create an account**, submit a valid name/email/6-character password, then restart the app to demonstrate secure token restoration. Tap Profile → Logout to clear the secure session. For a live REST backend run `flutter run --dart-define=API_BASE_URL=https://your-api.example`; the expected endpoint contract is listed below.

**MVVM + cache / b & e):** Sign in, then add/edit a product. The dashboard statistics, inventory list, and alert page react immediately from `InventoryViewModel`. Restart the app or enable airplane mode to prove its SQLite cache remains usable. With `API_BASE_URL` enabled, launch/refresh fetches `GET /products` with `Authorization: Bearer <token>` and refreshes the same reactive views.

**GPS / c):** Tap **Nearby** in the bottom bar, press **Use my current location**, approve location permission, see the GPS coordinates + real OSM map + actual nearby mapped stores sorted by distance. Tap a pin to select it, then tap **Directions** to open routing externally. On emulator, set a realistic test GPS position in **Extended Controls → Location**.

**Interactive submission / d):** Tap **Add**, tap **Add product image**, select **Take a photo** or **Choose from gallery**, see the preview, fill product name/category/quantity/minimum stock/expiry and tap **Save product**. The product appears in Inventory, with the picture and status. Try blank name, negative/non-integer quantity and missing expiry to show validation. Go to Inventory → three-dot menu → Edit to replace/remove image. Restart the app to prove SQLite persistence.

**Notifications / f):** Permit notifications when Android asks. On opening the inventory, or after saving a product, an asynchronous local notification summarises any expired, expiring-soon or low-stock items. The in-app **Smart alerts** screen shows the individual records.

## REST endpoint contract

| Method | Endpoint | Request / response |
|---|---|---|
| POST | `/auth/login` | `{email,password}` → `{token, user:{email,name}}` |
| POST | `/auth/register` | `{name,email,password}` → `{token, user:{email,name}}` |
| GET | `/products` | `Authorization: Bearer <token>` → array (or `{products: array}`) of product records |

| POST | `/products` | Bearer token + product JSON -> created product JSON (or `{product: ...}`) |
| PUT | `/products/{id}` | Bearer token + product JSON -> updated product JSON (or `{product: ...}`) |
| DELETE | `/products/{id}` | Bearer token -> `204 No Content` or any 2xx response |

Product API records accept `id`, `name`, `category`, `sku`, `quantity`, `minStock` (or `min_stock`), `expiryDate` (or `expiry_date`), `imagePath`, and `notes`. Use HTTPS in a deployed backend.

## Supabase setup (recommended free backend)

1. Create a free project at [Supabase](https://supabase.com). In **Authentication > Providers > Email**, enable Email; for a short classroom demo you can turn off **Confirm email**, otherwise users must confirm the registration email before their first login.
2. Open **SQL Editor > New query**, paste the complete [`supabase/schema.sql`](supabase/schema.sql) file, and run it. This creates `profiles`, `products`, the `product-images` bucket, indexes, and Row Level Security policies. Each authenticated user can only read/change their own product rows and image folder.
3. In the project **Connect** panel copy the **Project URL** and **Publishable key**. These are safe client identifiers; never copy the `service_role` or secret key into Flutter.
4. Run the app with the values passed only at build time:

   ```powershell
   flutter run --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY
   ```

5. Register a new account in the app, then add/edit/delete a product. Products are stored in Supabase PostgreSQL, product photos upload to Storage, and SQLite remains the offline cache.

Without both `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY`, the app intentionally stays in the local coursework-demo mode.

### GitHub deployment connection

The repository includes a `Deploy Supabase migrations` GitHub Actions workflow. The non-sensitive `SUPABASE_PROJECT_REF` repository variable is already configured. In **GitHub → Settings → Secrets and variables → Actions**, add these two repository secrets before deploying database migrations:

- `SUPABASE_ACCESS_TOKEN` — a personal access token created in the Supabase dashboard.
- `SUPABASE_DB_PASSWORD` — the database password for the linked Supabase project.

The workflow then runs `supabase db push` whenever a file in `supabase/migrations/` changes. It skips safely until both secrets are available. Keep the project URL and publishable key supplied to Flutter through `--dart-define`; never commit a service-role key or database password.

## Disclosure

- Location is requested only after tapping the GPS action. When searching, your latitude/longitude is sent over HTTPS to the **third-party public Overpass API** to find nearby mapped stores. Tapping Directions opens Google Maps/browser with destination coordinates.
- Public Overpass may be slow, temporarily unavailable, or rate-limited. The page shows errors/retry; the app does not fabricate shops. Mapped supermarkets/convenience stores may **not** be wholesale suppliers. Availability and opening hours are **not checked**.
- Map tiles and place search require connectivity. **Inventory text/photos work offline for the signed-in account**, but the map is not an offline map.
- This demo uses the OpenStreetMap public tile server; follow its tile-usage policy and include attribution. For production use a compliant map provider and a service with a formal availability guarantee.
- `image_picker` Android camera/gallery normally needs no extra manifest entries; iOS needs camera/library usage strings. Photos stay **on device** until backend integration.
- Do not use the no-API offline session with real credentials. Configure a real HTTPS API for production; it must hash passwords, validate inputs and expire/revoke access tokens server-side.

## Source layout

```
lib/
  main.dart
  config/app_config.dart
  models/product.dart, nearby_place.dart, auth_session.dart
  viewmodels/auth_view_model.dart, inventory_view_model.dart
  services/auth_service.dart, notification_service.dart, inventory_api_service.dart,
           inventory_database.dart, product_image_storage.dart, location_service.dart,
           nearby_places_service.dart
  screens/login_screen.dart, main_navigation.dart, dashboard_screen.dart,
          inventory_screen.dart, add_product_screen.dart,
          edit_product_screen.dart, nearby_stores_screen.dart,
          product_detail_screen.dart, alerts_screen.dart, profile_screen.dart,
          register_screen.dart
  screens/settings/ (8 standalone pages)
  widgets/design_widgets.dart, product_editor_form.dart, product_widgets.dart,
          settings_widgets.dart
  utils/app_colors.dart, app_theme.dart, helpers.dart
```

**Android** target. The ZIP includes `android/app/src/main/AndroidManifest.xml` template and iOS permission additions. For a totally new Flutter project, create the standard Flutter skeleton first with `flutter create smartstock` and then overlay these files.

## Fresh setup patch
This overlay fixes the unescaped regex dollar sign, constructs light and dark themes independently, sets a theme-aware cardColor, adjusts shared headings and the dark-mode switch, and adds a navigation rail for wide screens (700 dp and height >= 500 dp). The sample app ID is com.group22.smartstock; keep it aligned with your generated Android applicationId. These changes were reviewed statically; Flutter and Android SDK were not available to compile or test this patch. Test phone and tablet layouts and dark mode locally. Backend limitations above remain unchanged.
