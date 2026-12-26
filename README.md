# 💪 FitFlow

FitFlow is a full-stack **AI-powered Gym & Fitness Tracking Application** built using **Flutter**, **FastAPI**, **PostgreSQL**, and **Firebase Authentication**. It helps users monitor workouts, BMI, calories, hydration, weight progress, and overall fitness through a clean, modern, and intuitive interface.

---

# ✨ Features

## 👤 Authentication
- Secure Email & Password Login
- Firebase Authentication
- User Registration
- Forgot Password
- Persistent Login Session
- Secure Logout

---

## 🏋️ Workout Management
- Create Custom Workouts
- Add Multiple Exercises
- Add Sets, Reps & Weight
- Edit Existing Workouts
- Delete Workouts
- Weekly Workout Tracking
- Workout History
- Workout Streak Calculation

---

## 📊 Health Tracking
- BMI Calculator
- Weight Tracking
- Weight History
- Daily Calorie Calculator
- Water Intake Tracker
- Recent Activity Dashboard

---

## 🔔 Smart Notifications
- Local Notifications
- Backend Notification Storage
- Mark as Read
- Mark All as Read
- Delete Notifications
- Unread Notification Badge

---

## 👤 User Profile
- Profile Management
- Update Personal Information
- Fitness Overview
- Health Statistics

---

## 🎨 UI/UX
- Modern Material 3 Design
- Responsive Layout
- Beautiful Fitness UI
- Smooth Navigation
- Clean Dashboard
- Custom Cards & Charts
- Dark Theme Support

---

# 🏗️ Tech Stack

## Frontend
- Flutter
- Dart
- Material 3

## Backend
- FastAPI
- Python
- REST APIs

## Database
- PostgreSQL 17 (Neon)

## Authentication
- Firebase Authentication

## Backend Deployment
- Vercel (FastAPI, Sydney)

---

# 📂 Project Structure

```text
FitFlow
│
├── client
│   ├── lib
│   ├── assets
│   ├── android
│   ├── ios
│   └── pubspec.yaml
│
├── server
│   ├── routers
│   ├── schemas
│   ├── models.py
│   ├── database.py
│   ├── firebase_auth.py
│   ├── main.py
│   └── requirements.txt
│
└── README.md
```
---

# 🔐 Authentication

- Firebase Email & Password Authentication
- Secure Token Verification
- Protected API Routes
- User Session Management

---

# 📱 Supported Platforms

- Android
- iOS

---

# 🚀 Version 1 Features

✅ Firebase Authentication

✅ Workout Management

✅ Exercise & Set Tracking

✅ BMI Calculator

✅ Calorie Calculator

✅ Water Intake Tracker

✅ Weight Tracker

✅ Workout Streak

✅ Weekly Progress

✅ Notification System

✅ User Profile

✅ Responsive UI

✅ FastAPI Backend

✅ PostgreSQL Database

---

# FitFlow 2.0

Home shows calories, protein, water and training days. Open Health on Home to log body weight. Use the avatar for Profile and the bell for notifications.

In Train, tap the date to open the calendar or the sliders to choose one or more muscle groups. Try “Train shoulders and legs today” in Coach to open a single editable plan. You can ask for a quick workout or a home workout. Coach uses a local exercise library and fills in sets and reps based on your history and focus.

## Coach and meal logging

- The on-device [MiniLM encoder](https://huggingface.co/Arm/minilm-l6-v2-int8-litert) routes English messages to FitFlow actions. The app uses training history, goals, food preferences and meal totals to compose suggestions. It supports defined fitness tasks and cannot answer arbitrary questions. Chat text stays in memory.
- Choose **Log food** on Home or **Add food** in Meals. Search by name, browse Indian dishes and everyday basics, or use Custom to enter a package label. Check the serving size before logging. You can also find foods by alternate names such as chapati, dahi and chole.
- The offline catalog includes 179 Indian dishes, 106 basics and selected Indian menu items from KFC, McDonald’s, Pizza Hut and Burger King. Nutrition values are estimates. See [data credits and licenses](client/assets/NOTICE.txt).
- Planned meals do not count toward intake until marked eaten. The calorie calculator supplies the initial energy target when available. Other default targets are editable examples.
- In Home → Water tracker → Water reminders, choose a repeat interval of 1–24 hours or turn reminders off. The schedule starts when saved and repeats around the clock. It is stored per account on this device. Old daily reminders are retired on sign-in. Notification permissions and battery settings affect delivery.
- Progress shows monthly workouts, sets and reps. Use the chart controls to view training volume (load × reps summed over sets), best loads, calories, protein or six measurements. Expand Personal records for the one-rep max calculator. The heaviest set per exercise wins a PR, with reps as the tie-breaker. The Epley calculator accepts 1–10 reps and returns the actual load for a single rep.

## FitFlow 2.1

- Tap your avatar to edit personal details, review goals, change water reminders, or open your health trackers.
- **Health** shows a graph and the newest editable entry for each tracker. Tap or drag on the graph, or use the arrows to inspect individual readings in order. Water also has daily totals. Use **Progress → Choose a chart** to focus on a single month.
- **Train → Learn exercises** includes illustrated loops and spoken English guidance for every built-in gym and home movement. Search or filter by muscle group, or tap the play icon during a workout. A device text-to-speech voice is required for audio. Unrecognized custom names have no animation.
- **Progress → Monthly report** opens on the last local day of each month, including February. Until then, the link opens the last available month. Use the month picker for older reports. Reports use the latest available logs, so corrections appear when you reopen the report. The calorie record compares daily intake from meals marked eaten against earlier months. Training records use the heaviest load per exercise, with reps breaking ties. Averages use logged days.
- **Progress → Progress photos** stores one picture per account per month on this device. Use the camera or gallery and confirm to save or replace this month's picture. Select a saved month to compare with the preceding available photo, zoom in, or delete it. Photos stay outside journal sync and can be lost when app data is cleared.

## Running the API

V2 runs on [Vercel](https://fitflow-api-v2.vercel.app/ready) and uses the Neon project `fitflow-api-v2` in Sydney. Only the Python service is deployed to Vercel. The archived V1 APK uses a separate Render service. Writes made to the old Supabase database do not sync to Neon.

- Set the project root to `server` with the FastAPI preset and Python 3.12. Keep `DATABASE_URL` (Neon pooled connection string) and `FIREBASE_PROJECT_ID` in production environment variables. The server verifies Neon's TLS certificate and verifies Firebase tokens against Google’s signing certificates. No service-account private key is needed on Vercel.
- For local development, install `requirements.txt` and use `server/.env` for the same variables. From `server`, run `uvicorn main:app --reload`. Use a development database. Never check in credentials.
- On a new database, start the app once locally with the database owner role to create tables before deploying. Vercel skips startup schema changes. New Postgres tables use row-level security. On Supabase, apply [the permissions migration](server/migrations/001_private_tables.sql) as the owner after the tables exist. It also secures existing tables and removes direct client grants. The API owner bypasses row-level security, so all user queries must enforce the verified Firebase identity.
- To redeploy from the server directory, link to the existing `fitflow-api-v2` project using `vercel link --project fitflow-api-v2`, then run `vercel deploy --prod`. Check `/ready` for database connectivity. `/health` checks the API process only. Interactive documentation and `/openapi.json` are disabled on Vercel.

Firebase-verified users can sync only their own rows through `POST /v2/sync`. Each row has a client-generated key and a microsecond revision. A newer revision wins, including deletions. Device clocks affect conflicts. Run `python -m unittest -v` inside `server` for isolated SQLite tests.

### Supabase to Neon transfer

The one-time transfer preserves the ten FitFlow tables, including legacy columns absent from the Python models. Keep the old database for recovery. Before rolling back, reconcile any writes made after the switch.

To repeat the transfer into a **new, empty** Neon database, pause writes and set `SOURCE_DATABASE_URL` to the Supabase session pooler URL, `SUPABASE_CA_FILE` to the Supabase CA certificate path, and `NEON_DIRECT_URL` to the direct Neon URL in the shell. From `server`, run `python migrations/transfer_neon.py`. It checks the schema, row security, records and sequence positions before committing. Use `--verify` for a read-only comparison before switching the API to the matching pooled URL. The comparison will detect differences once users write new data.

Meals, goals and measurements persist in account-scoped app preferences and retry sync on write, launch, resume and refresh. Until sync succeeds, uninstalling or clearing app data can lose these entries. Existing workout and health endpoints still require connectivity.

## Building the Android app

Use Flutter with Dart 3.11 or later and the matching Firebase configuration in `client/lib/firebase_options.dart` and `client/android/app/google-services.json`. Run the following in `client`.

```powershell
flutter pub get
flutter analyze
flutter test
flutter test integration_test/models_test.dart -d <android-device>
# Use a test device and allow the notification prompt.
flutter test integration_test/reminder_test.dart -d <android-device>
./tool/build-android.ps1
```

Use `./tool/build-android.ps1 -ArmOnly` to build `FitFlow-v2.1-arm.apk` for ARM and ARM64 phones while preserving the universal APK.

The default API is [FitFlow on Vercel](https://fitflow-api-v2.vercel.app/ready). Override it with `--dart-define=FITFLOW_API=https://your-api-host`. The build script packages the release without the development-only Android integration test plugin and checks the 200 MB limit. It copies `build/app/outputs/flutter-apk/app-release.apk` to `FitFlow-v2.apk` at the repository root. The project uses the existing debug signing key for sideload testing. Configure a private release keystore and matching Firebase certificate fingerprints before store distribution. The root `fitflow.apk` is the archived V1 build.

---

# 👨‍💻 Author

**Mukul Singh**
GitHub: https://github.com/mukulsingh24
---

If you found this project helpful, consider giving it a ⭐ on GitHub!
