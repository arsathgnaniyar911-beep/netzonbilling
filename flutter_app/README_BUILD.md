# Netzone Business Manager — Standalone Native Android (Flutter) Build Guide

This `flutter_app/` folder is a **100% standalone native Flutter Android application** migrated from your existing `src/` web codebase.
- **No WebView, no Netlify URL, no browser wrapper**: every screen, invoice calculation, PDF engine, image processor, and Firebase workflow is compiled natively inside the APK.
- **Same production Firebase backend**: preserves project `earnest-scholar-nq6d2`, Firestore database `ai-studio-06909e5f-7b58-4c79-81e4-6da886859eb5`, and the `netzonefabrics@gmail.com` owner-only Google Sign-In rule.

---

## 1. Missing Configuration & Signing Files (Required Before Building APK)

Because sensitive credentials and Firebase Android app registrations are not stored inside this workspace, you must provide these files before your final APK build:

1. **Android Firebase Config (`android/app/google-services.json`)** — **REQUIRED for Firebase & Google Sign-In**:
   - Open [Firebase Console](https://console.firebase.google.com/) → project **`earnest-scholar-nq6d2`** → **Project Settings** → **Your apps** → **Add app** → **Android** (or select your existing Android app if already created).
   - Android package name **must match exactly**:
     `com.netzone.businessmanager`
   - Register your **SHA-1 signing certificate fingerprint** (see Section 2 below) in Firebase Console so Google Sign-In works on Android without `ApiException: 10`.
   - Download **`google-services.json`** and place it at `flutter_app/android/app/google-services.json` (or upload it as a GitHub Secret in Cloud Build).
   - *(Note: `lib/main.dart` automatically detects `google-services.json` on Android, or you can optionally run `flutterfire configure --project=earnest-scholar-nq6d2` to fill `android.appId` in `lib/firebase_options.dart`.)*

2. **Android Release Keystore & `android/key.properties`** — **Optional for personal testing, REQUIRED for Play Store / permanent release updates**:
   - Copy `flutter_app/android/key.properties.example` to `flutter_app/android/key.properties`.
   - Generate a `.jks` keystore locally (never share your keystore passwords in chat or commit them to GitHub!).
   - If `android/key.properties` is omitted, `android/app/build.gradle` falls back to debug signing so you can still test an APK immediately.

---

## 2. Recommended for Low-Spec Windows Laptops: Cloud APK Build via GitHub Actions

If your Windows laptop has limited RAM/CPU (4–8 GB RAM), running Android Studio + Gradle locally can be slow or run out of memory. You can build the signed APK in the cloud for free using **GitHub Actions**:

1. Create a **private** GitHub repository and push the `flutter_app/` folder contents to the repository root (so `.github/workflows/build-release-apk.yml` is at `.github/workflows/build-release-apk.yml` in the repo).
2. Generate your keystore **once** on Windows (only Java `keytool` is needed, no Android Studio!) if you want a release-signed APK:
   ```powershell
   keytool -genkey -v -keystore netzone-release-key.jks -keyalg RSA -keysize 2048 -validity 10000 -alias netzone-release
   ```
   Then get your **SHA-1** fingerprint to add in Firebase Console:
   ```powershell
   keytool -list -v -keystore netzone-release-key.jks -alias netzone-release
   ```
   *(If testing with debug signing first, you can get your debug SHA-1 via `keytool -list -v -keystore %USERPROFILE%\.android\debug.keystore -alias androiddebugkey -storepass android -keypass android`.)*
3. In your GitHub repo → **Settings → Secrets and variables → Actions → New repository secret**, add:
   - `GOOGLE_SERVICES_JSON_BASE64`: base64-encoded contents of your `google-services.json`.
     On Windows PowerShell:
     ```powershell
     [Convert]::ToBase64String([IO.File]::ReadAllBytes("google-services.json")) | Set-Clipboard
     ```
   - *(Optional for release signing)* `RELEASE_KEYSTORE_BASE64`:
     ```powershell
     [Convert]::ToBase64String([IO.File]::ReadAllBytes("netzone-release-key.jks")) | Set-Clipboard
     ```
   - *(Optional for release signing)* `KEY_PROPERTIES`: multi-line text with your store/key passwords, `keyAlias=netzone-release`, and `storeFile=../netzone-release-key.jks`.
4. Open the **Actions** tab in GitHub → **Build Standalone Flutter Release APK** → **Run workflow**.
5. Download `netzone-business-manager-release-apk` (`app-release.apk`) from the finished workflow run and transfer it to your Android phone to install!

---

## 3. Optional Minimal Local Windows Build (Without Android Studio IDE)

If you prefer building directly on Windows without opening Android Studio:
1. Install **Java 17 (Temurin JDK 17)** and **Flutter SDK (3.24+)**, plus **Android Command-line Tools only** (`sdkmanager "platform-tools" "platforms;android-35" "build-tools;35.0.0"`).
2. Place `google-services.json` at `flutter_app/android/app/google-services.json`.
3. Close heavy browser tabs to free RAM, then run inside `flutter_app`:
   ```powershell
   flutter pub get
   flutter analyze
   flutter test
   flutter build apk --release
   ```
4. Output APK path:
   `flutter_app/build/app/outputs/flutter-apk/app-release.apk`

---

## 4. Verification Checklist After Installing APK on Phone

- [ ] App launches with the brown Netzone launcher icon and plays the navy-and-white Netzone Business Manager intro splash.
- [ ] Google Sign-In opens account picker, rejects unauthorized Gmail accounts, and signs in with `netzonefabrics@gmail.com`.
- [ ] Existing customers, invoices, payments, job costings, expenses, and settings appear live from Firestore.
- [ ] Dashboard shows 5 KPI cards (without any "Pending Customer" amount KPI card), 6-month chart, pending list, and recent invoices.
- [ ] Creating an invoice saves to Firestore and generates/shares a crisp native PDF with your Netzone white logo, bank details, QR code, and signature.
