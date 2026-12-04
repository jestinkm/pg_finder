# PG Finder

PG Finder is a full-stack mobile application for discovering, comparing, and managing Paying Guest (PG) accommodations. It provides separate experiences for PG seekers (students and employees) and PG owners, backed by a REST API, MongoDB geospatial queries, Google Maps, Firebase Cloud Messaging (FCM), Smart PG Recommendations, and a native Android Daily Motivation home-screen widget.

## Key Features

- **Role-Based Authentication**: JWT + bcrypt authentication with separate Student/Employee and PG Owner registration and dashboards.
- **PG Discovery & Management**: Search, multi-criteria filtering, pagination, PG details, and Owner CRUD listings with image uploads and favourite analytics.
- **Favourites & Comparison**: Real-time synchronized user favourites and side-by-side PG comparison (up to 4 listings).
- **Maps & Nearby Search**: Google Maps markers, current GPS location lookup (Geolocator), manual city/area selection, and MongoDB `2dsphere` nearby discovery.
- **Smart PG Recommendations**: MongoDB-persisted user preferences (budget, location, max distance, gender, AC/Non-AC, food, sharing) with multi-factor relevance scoring and match explanations.
- **Notifications & Daily Motivation**: FCM push notifications (New PG alerts & scheduled daily quotes at 8:00 AM `Asia/Kolkata`), local notification rendering, and a native Android home-screen quote widget.

## Technology Stack

- **Frontend**: Flutter + Dart (`provider`, `go_router`, `dio`, `google_maps_flutter`, `geolocator`, `firebase_messaging`, `flutter_local_notifications`, `home_widget`, `flutter_secure_storage`)
- **Backend**: Node.js + Express (`mongoose`, `jsonwebtoken`, `bcryptjs`, `express-validator`, `firebase-admin`, `multer`, `node-cron`, `cors`)
- **Database**: MongoDB (`PG`, `User`, `Favourite`, `DeviceToken`, `Notification`, `Quote`, `DailyNotificationLog`)
- **Android Native**: Kotlin (`AppWidgetProvider` / `HomeWidgetProvider`), Gradle Kotlin DSL

## Backend Setup

1. Navigate to the backend directory and install dependencies:
   ```bash
   cd backend
   npm install
   ```
2. Copy `.env.example` to `.env` and fill in your environment values:
   ```bash
   cp .env.example .env
   ```
3. Start the server:
   - Development: `npm run dev`
   - Production: `npm start`

### Backend Environment Variables (`backend/.env`)

| Variable | Purpose |
| --- | --- |
| `NODE_ENV` | `development` or `production` (hides stack traces in production) |
| `PORT` | HTTP server port (default `5000`) |
| `API_PREFIX` | REST API base prefix (default `/api`) |
| `MONGO_URI` | MongoDB connection string |
| `CORS_ORIGIN` | Allowed origins (`*` or comma-separated production domains) |
| `JWT_SECRET` | Secret key used to sign and verify JWT tokens |
| `JWT_EXPIRES_IN` | JWT expiration window (default `7d`) |
| `GOOGLE_CLIENT_ID` | Google Web OAuth Client ID (from Firebase / Google Cloud) used to verify ID token audience |
| `FIREBASE_SERVICE_ACCOUNT_PATH` | Path to Firebase Admin service account JSON (keep outside Git) |
| `FIREBASE_PROJECT_ID` | Optional inline Firebase project ID (if not using JSON file) |
| `FIREBASE_CLIENT_EMAIL` | Optional inline Firebase client email |
| `FIREBASE_PRIVATE_KEY` | Optional inline Firebase private key |
| `ENABLE_SCHEDULERS` | Enables daily quote cron scheduler (`true` / `false`) |
| `DAILY_QUOTE_CRON` | Cron expression for daily quotes (default `0 8 * * *`) |
| `DAILY_QUOTE_TIMEZONE` | Scheduler timezone (default `Asia/Kolkata`) |

## MongoDB Configuration

- Configure `MONGO_URI` in `backend/.env` (local MongoDB or MongoDB Atlas URI).
- Mongoose initializes schema indexes automatically, including `2dsphere` geospatial indexes on `PG.geoLocation` for nearby search and Smart Recommendation distance calculations.

## Firebase & Google Sign-In Configuration

1. **Android App (`frontend/`)**: Place `google-services.json` in `frontend/android/app/` (excluded from source control) and ensure `frontend/lib/firebase_options.dart` matches Firebase project `newpro-aaf67` and package `com.example.pg_finderr`.
2. **Backend (`backend/`)**: Place your Firebase Admin SDK service account JSON in a private local path and set `FIREBASE_SERVICE_ACCOUNT_PATH` in `backend/.env` (or provide `FIREBASE_PROJECT_ID`, `FIREBASE_CLIENT_EMAIL`, and `FIREBASE_PRIVATE_KEY`). Never commit service account files to Git.
3. **Obtain Debug & Release SHA-1 Fingerprints**:
   - **Debug SHA-1** (default Android debug keystore):
     ```bash
     keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android -keypass android
     ```
   - **Release SHA-1** (your local release keystore referenced in `frontend/android/key.properties`):
     ```bash
     keytool -list -v -keystore frontend/android/app/<your-keystore>.jks -alias <your-alias>
     ```
   - Or run `./gradlew signingReport` inside `frontend/android` to view SHA-1 values for both `debug` and `release` variants.
4. **Firebase Console Setup (`newpro-aaf67`)**:
   - Open **Authentication -> Sign-in method**, enable the **Google** provider, and set a support email.
   - Open **Project Settings -> Your apps -> Android (`com.example.pg_finderr`)** and add **both** the Debug SHA-1 and Release SHA-1 fingerprints.
   - Download the updated `google-services.json` (which contains both `client_type: 1` Android entries and `client_type: 3` Web OAuth client entry) and place it at `frontend/android/app/google-services.json`.
   - Copy the **Web Client ID** (`client_type: 3`) into `GOOGLE_CLIENT_ID` in `backend/.env`.
5. **Google Authentication Flow**:
   - In Flutter (`google_sign_in`), users select a Google account on the Login or Create User Account screen to obtain a Google ID token.
   - Flutter sends `{ "idToken": "..." }` to `POST /api/auth/google`.
   - The backend verifies the token signature, issuer, audience (`GOOGLE_CLIENT_ID`), and `email_verified` claim using `google-auth-library`, links an existing account by normalized email (preserving its existing role and password) or creates a new `user` account, and returns the standard JWT + user object.
   - Flutter persists the JWT in `FlutterSecureStorage`, triggers existing FCM token registration, and clears both JWT and Google Sign-In session cleanly on logout.

## MapLibre & OpenFreeMap Configuration

1. Interactive maps run on **MapLibre Flutter** (`maplibre`) with the **OpenFreeMap Liberty** vector style (`https://tiles.openfreemap.org/styles/liberty`), requiring no Google Maps API key.
2. Device GPS and location permissions continue to use `geolocator` (`ACCESS_FINE_LOCATION` / `ACCESS_COARSE_LOCATION` on Android and `NSLocationWhenInUseUsageDescription` in `frontend/ios/Runner/Info.plist`).
3. Ensure devices running the app have outbound HTTPS access to `tiles.openfreemap.org` for map styles and vector tiles.

## Frontend Setup & Production API Base URL

1. Install packages:
   ```bash
   cd frontend
   flutter pub get
   ```
2. Default API base URL is `https://pg-finder-api-prod.onrender.com/api` (configured in `lib/core/config/app_config.dart`).
3. Override the API URL for local development or custom environments using `--dart-define`:
   ```bash
   flutter run --dart-define=API_BASE_URL=http://10.0.2.2:5000/api
   ```

## Android Release Build Instructions

1. Ensure release signing config is present at `frontend/android/key.properties` (see `frontend/android/key.properties.example`) pointing to a local `.jks` keystore file (kept out of source control).
2. Ensure `frontend/android/secrets.properties` contains your `MAPS_API_KEY`.
3. Build the signed release APK (v`1.0.0`, build `1`):
   ```bash
   cd frontend
   flutter build apk --release
   ```
   Or pass `--dart-define=API_BASE_URL=...` to target another backend environment.

## Release APK Output Location

- Gradle / Flutter APK output: `frontend/build/app/outputs/flutter-apk/app-release.apk`
- Packaged release APK copy: `release/pg-finder-v1.0.0.apk`
