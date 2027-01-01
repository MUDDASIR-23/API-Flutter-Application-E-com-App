# Alongside — “Don’t Do It Alone.”

**Alongside** (*Find Someone to Do It With*) is a real-time social meetup app built with Flutter and Firebase. It helps adults (18+) find someone nearby who is free **right now** to share a chai, coffee, meal, walk, workout, gaming session, study block, shopping trip, hangout — or just talk.

> **Tagline:** Don’t Do It Alone.

---

## Table of contents

1. [What’s in the app](#whats-in-the-app)
2. [Tech stack](#tech-stack)
3. [Running the app](#running-the-app)
   - [Demo Mode (zero setup)](#demo-mode-zero-setup)
   - [Firebase Mode](#firebase-mode)
4. [Complete Firebase setup](#complete-firebase-setup)
5. [Deploying rules, indexes, storage and functions](#deploying-rules-indexes-storage-and-functions)
6. [Data model](#data-model)
7. [Privacy & safety model](#privacy--safety-model)
8. [Scheduled jobs & push notifications](#scheduled-jobs--push-notifications)
9. [AdMob preparation](#admob-preparation)
10. [Platform configuration](#platform-configuration)
11. [Testing](#testing)
12. [Project structure](#project-structure)
13. [Known limitations / next steps](#known-limitations--next-steps)

---

## What’s in the app

- **Premium Material 3 UI** — charcoal/navy surfaces with purple, electric-blue and mint accents; complete light and dark themes with a persisted theme toggle.
- **5-tab navigation** — Home, Discover, Create `+`, Meetups and Profile.
- **Onboarding → Welcome → Login / Sign up (18+) → Profile setup → Home**.
- **Available Now** — broadcast that you’re free for **15 / 30 / 60 minutes** for a chosen activity. Windows auto-expire, can be ended manually at any time, and never expose exact coordinates.
- **12 activity categories** — Smoke Together (18+ only, non-promotional, with a smoke-free alternative suggestion), Chai, Coffee, Lunch, Dinner, Walk, Gym, Gaming, Study, Shopping, Hangout and Just Talk.
- **Create a plan** — publish an activity plan (time, duration, people needed, area, description) and see ranked **matches** who are available for the same activity.
- **Discover** — browse live *Available Now* windows and public plans with filters for activity, city/area text, distance and availability duration.
- **Nearby map** — a third Discover mode (`Map`) powered by `flutter_map` + OpenStreetMap tiles (no API key, no billing). It plots live availability windows and open plans from the active backend as **approximate-area pins** (rounded to a ~1 km grid, with an ~680 m area circle), lets you tap a pin for a summary card and send a real request, and has a **Use my approximate location** button that stores only the coarsened area on your profile / live pin. Demo Mode uses fictional Lahore pins and is labelled on the map; Firebase Mode only ever shows real Firestore pins.
- **Meetup requests** — send a request (with a short intro message) to someone who is available now or to an activity plan. Duplicate pending requests between the same two people for the same activity are blocked, pending requests expire after 30 minutes, and every status is handled: `pending`, `accepted`, `declined`, `cancelled`, `completed`, `expired`.
- **Meetups** — accepting a request creates a meetup and a private chat. Participants can confirm attendance (both must confirm), cancel, or mark the meetup completed.
- **Real-time chat** — one private chat per meetup, timestamps, read receipts, long-press to copy / report a message, and the chat becomes read-only when the meetup closes.
- **Explicit, temporary, mutual precise-location sharing** — during an active meetup either participant can opt in to share exact GPS for up to 30 minutes (15 minutes from the meetup screen). Coordinates are readable only while **both** participants are actively sharing and unexpired. Can be stopped instantly.
- **Notifications** — in-app notification center with unread badge, deep links into requests / meetups / chats, and FCM push mirroring via Cloud Functions.
- **Safety & privacy** — Safety Center with emergency dial shortcuts (15, 1122, 115), public-place tips, block/unblock, report user/message/meetup, community guidelines, account deletion (with re-authentication), and a moderation queue (`reports`).
- **AdMob preparation** — reserved ad slot on Discover with ads disabled by default; see [AdMob preparation](#admob-preparation).

---

## Tech stack

| Layer | Choice |
| --- | --- |
| UI | Flutter, Material 3, `StatefulWidget` + `setState` (no state-management package) |
| Auth | Firebase Auth (Email/Password + Google Sign-In), 18+ enforcement |
| Database | Cloud Firestore (real-time streams + transactions) |
| Storage | Firebase Storage (profile photos, ≤ 5 MB images) |
| Push | Firebase Cloud Messaging + Cloud Functions (2nd gen) |
| Location | `geolocator` — coarse coordinates only by default; precise GPS only for explicit temporary sharing |
| Map | `flutter_map` + `latlong2` + `geolocator` — OpenStreetMap tiles (no API key/billing); approximate-area pins |
| Local | `shared_preferences` (theme, onboarding flag, Demo Mode state) |
| Other | `image_picker`, `url_launcher`, `intl` |

---

## Running the app

### Prerequisites

- Flutter SDK **3.41+ / Dart 3.13+** (developed against Dart `^3.13.7`)
- Android SDK with API 24+ (Android 7.0+); Java 17 for Gradle
- Optional: Firebase CLI (`npm install -g firebase-tools`) and a Firebase project on the **Blaze** plan if you deploy Cloud Functions

```bash
flutter pub get
```

### Demo Mode (zero setup)

No Firebase project is required to preview the app. When Firebase compile-time configuration is missing (the default in this repository), Alongside boots into a **clearly-labelled local Demo Mode**:

- A `DEMO` badge appears in the app; demo data is stored **only on the device** (`SharedPreferences`, key `sath_demo_state_v3`) and is never uploaded anywhere.
- Demo data is never mixed with Firebase data. In Firebase Mode there are no seeded users or fake counts.
- Real GPS is skipped; the demo uses a fixed Lahore centre `(31.52, 74.36)` and 8 fictional Lahore profiles.
- Google Sign-In and push notifications are disabled in Demo Mode; everything else works against the local repository.

**Demo accounts** (password for all: `demo1234`)

| Email | Name | Age | Typical activities |
| --- | --- | --- | --- |
| `ahmed@alongside.demo` | Ahmed | 24 | Chai · Walk |
| `sara@alongside.demo` | Sara | 26 | Coffee · Study |
| `bilal@alongside.demo` | Bilal | 27 | Gaming · Hangout |
| `hina@alongside.demo` | Hina | 23 | Lunch · Shopping |

You can also sign up a new local demo account, or reset all demo data from **Profile → Reset demo data**.

```bash
flutter run
```

To force Demo Mode even when Firebase dart-defines are present:

```bash
flutter run --dart-define=ALONGSIDE_FORCE_DEMO=true
```

### Firebase Mode

Provide Firebase options at compile time with a local, **git-ignored** `firebase.env.json`:

```bash
cp firebase.env.example.json firebase.env.json
# edit firebase.env.json with the values from your Firebase project
flutter run --dart-define-from-file=firebase.env.json
```

`lib/core/firebase_config.dart` reads these compile-time keys:

| Key | Required | Notes |
| --- | --- | --- |
| `FIREBASE_API_KEY` | ✅ | Web API key from Firebase project settings |
| `FIREBASE_APP_ID` | ✅ | Android app ID (or platform-specific app ID) |
| `FIREBASE_MESSAGING_SENDER_ID` | ✅ | Sender ID |
| `FIREBASE_PROJECT_ID` | ✅ | Project ID |
| `FIREBASE_STORAGE_BUCKET` | optional | Defaults to `<projectId>.firebasestorage.app` |
| `FIREBASE_MEASUREMENT_ID` | optional | Analytics measurement ID (not required) |
| `GOOGLE_WEB_CLIENT_ID` | optional | Required for Google Sign-In (`serverClientId`) |

No secrets or `google-services.json` are committed. If Firebase initialisation fails, Alongside shows an error screen with **Try again** and an explicit **Preview in Demo Mode instead** button — it never silently falls back.

> **Live project status (`smoke-connect-app`):** `.firebaserc`, `firebase.env.json` (Android) and `firebase.env.web.json` (Web) are already pointed at the `smoke-connect-app` Firebase project (`com.sath.app` Android app + Web app registered, debug SHA-1 added, Firestore `(default)` created in `asia-south1`, `firestore.rules` and `firestore.indexes.json` deployed). Two one-time **Spark (free)** console steps are still required from the project owner before real accounts can sign in:
>
> 1. Open **Firebase Console → Authentication → Get started** (signed in as the project owner) and enable **Email/Password** (and **Google** once you have the Web client ID below).
> 2. Open **Firebase Console → Storage → Get started** to create the default bucket, then deploy `storage.rules` with `firebase deploy --only storage`.
>
> Until step 1 is done, Firebase returns `CONFIGURATION_NOT_FOUND` for every sign-up/sign-in; the app shows a clear message explaining that Authentication is not enabled yet. Cloud Functions/FCM push additionally need the Blaze plan (not enabled).

---

## Complete Firebase setup

### 1. Create the project and register the app

1. Create a project at [console.firebase.google.com](https://console.firebase.google.com).
2. Add an **Android** app with package name **`com.sath.app`**.
   - Optionally add an **iOS** app with bundle ID **`com.sath.app`**.
3. In **Project settings → General → Your apps**, copy the Web API key, App ID, Messaging sender ID, Project ID, Storage bucket and (optionally) Measurement ID into `firebase.env.json`.
   - Use the **Android app’s** App ID for `FIREBASE_APP_ID` on Android. For iOS, create a second env file with the iOS App ID.
4. Add your debug/release **SHA-1** (and SHA-256) fingerprints to the Android app in Firebase settings — required for Google Sign-In:
   ```powershell
   # Windows debug keystore
   keytool -list -v -alias androiddebugkey -keystore "$env:USERPROFILE\.android\debug.keystore" -storepass android -keypass android
   # Release keystore (use your own path/alias)
   keytool -list -v -alias <alias> -keystore <path-to-release.jks>
   ```
   Then re-download `google-services.json` if you use it (next step).

### 2. Enable Authentication

In **Firebase console → Build → Authentication → Sign-in method**:

- Enable **Email/Password**.
- Enable **Google**. After enabling, copy the **Web client ID** (Authentication → Sign-in method → Google → Web SDK configuration, or Google Cloud Console → Credentials → OAuth 2.0 Client ID of type *Web application*) into `GOOGLE_WEB_CLIENT_ID` in `firebase.env.json`. This is passed as `serverClientId` to `google_sign_in` 7.x on Android.
- Optionally customise the password-reset email template.

### 3. Create Firestore and Storage

1. **Build → Firestore Database → Create database** — choose a region close to your users and start in production mode (the rules in this repo are deployed in step 5).
2. **Build → Storage → Get started** — the default bucket `<projectId>.firebasestorage.app` is used unless you override `FIREBASE_STORAGE_BUCKET`.

### 4. (Optional) `google-services.json` for FCM on Android

The app initialises Firebase explicitly with `Firebase.initializeApp(options: FirebaseConfig.options)`, so **Auth, Firestore and Storage work without the Gradle `google-services` plugin**. The project intentionally avoids that plugin to keep the Android build simple on Gradle 9.

For the most reliable **push notification token registration** on Android, you can additionally add the standard Firebase Android config:

1. Download `google-services.json` for `com.sath.app` into `android/app/google-services.json` (git-ignored).
2. Add the plugin in `android/settings.gradle.kts`:
   ```kotlin
   id("com.google.gms.google-services") version "4.4.4" apply false
   ```
   and apply it in `android/app/build.gradle.kts`:
   ```kotlin
   plugins {
       id("com.android.application")
       id("kotlin-android")
       id("dev.flutter.flutter-gradle-plugin")
       id("com.google.gms.google-services")
   }
   ```
3. If you prefer not to use the plugin, you can instead add the generated string resources (`google_app_id`, `gcm_defaultSenderId`, `google_api_key`, `project_id`, `google_storage_bucket`) manually.

For iOS push, add `GoogleService-Info.plist` to `ios/Runner` and upload an APNs key in Firebase project settings.

Without `google-services.json`, everything except FCM token registration still works; FCM errors are caught and logged without breaking the app.

### 5. Install the Flutter dependencies and run

```bash
flutter pub get
flutter run --dart-define-from-file=firebase.env.json
```

For release builds:

```bash
flutter build apk --release --dart-define-from-file=firebase.env.json
```

---

## Deploying rules, indexes, storage and functions

`firebase.json` wires up Firestore rules/indexes, Storage rules and the `functions/` codebase.

```bash
# 1. Sign in and select your project
firebase login
firebase use --add          # choose your Alongside project and give it an alias

# 2. Install Cloud Functions dependencies
cd functions
npm install
cd ..

# 3. Deploy security rules, indexes, storage rules and functions
firebase deploy --only firestore:rules,firestore:indexes,storage,functions
```

Notes:

- **Cloud Functions require the Blaze (pay-as-you-go) plan.** Scheduled functions also require the **Cloud Scheduler API** to be enabled (Firebase prompts for it on first deploy).
- Composite indexes take a few minutes to finish building after deployment. Until they are ready, Firestore queries fail with `failed-precondition`, which the app surfaces as a friendly “needs an index” message.
- To deploy only rules/indexes (no Blaze plan needed):
  ```bash
  firebase deploy --only firestore:rules,firestore:indexes,storage
  ```
- Local rules testing (optional):
  ```bash
  firebase emulators:start --only firestore
  ```
- **Moderation / admin data** lives in Firestore and is managed with the Admin SDK or the Firebase console:
  - `reports/{reportId}` — write-only queue from clients; triage and resolve from the console (clients cannot read it).
  - `users/{uid}.suspended = true` — suspends an account; the app shows the suspended screen on next profile update.
  - `users/{uid}.isDemo` / `createdAt` are immutable from clients.

---

## Data model

| Path | Purpose | Client access |
| --- | --- | --- |
| `users/{uid}` | Public profile (name, age, photo URL, bio, city/area, activities, languages, **coarse** lat/lng + geohash, `suspended`, `createdAt`) | Signed-in read; owner write; moderation fields immutable |
| `users/{uid}/notifications/{id}` | In-app notifications | Owner read/update/delete; validated create from signed-in members (requests, messages, meetup updates) |
| `users/{uid}/tokens/{id}` | FCM registration tokens (id = base64url token) | Owner only |
| `availability/{uid}` | Temporary “Available Now” window (`active`, `activityId`, `durationMinutes`, `createdAt`, `expiresAt`, coarse location) | Signed-in read; owner write, max 60 min |
| `activities/{postId}` | Public activity plans | Signed-in read; owner create/cancel |
| `meetup_requests/{requestId}` | Meetup request; deterministic id `sortedUidA__sortedUidB__activityId` prevents duplicates | Participants only |
| `meetups/{meetupId}` | Accepted meetup (`status`, `confirmedBy`, `agreedTime`, `durationMinutes`, `expiresAt` for auto-expiry) | Participants only |
| `meetups/{meetupId}/location_shares/{uid}` | Explicit temporary precise-location share (`enabled`, `lat`, `lng`, `updatedAt`, `expiresAt`) | Owner write; read by other participant only while **both** shares are enabled and unexpired |
| `chats/{meetupId}` | Chat metadata; id equals meetup id | Participants only |
| `chats/{meetupId}/messages/{messageId}` | Messages (`senderId`, `text`, `sentAt`, `readBy`) | Participants only; create only while meetup active |
| `blocked_users/{uid}/blocked/{blockedUid}` | Personal block list | Owner only |
| `reports/{reportId}` | Moderation reports (`targetType`, `reason`, `details`, `status: open`) | Create-only from clients; read via Admin SDK/console |

### Lifecycle rules

- **Availability** expires automatically at `expiresAt` (15/30/60 min); the client filters expired items immediately and the scheduled function flips `active` to `false` and notifies the owner.
- **Requests** expire 30 minutes after creation. Duplicate pending requests for the same pair + activity are rejected by the deterministic document id and a transaction check. Client-side limits: max 5 pending outgoing requests and 12 requests per hour.
- **Meetups** are created inside a transaction when a request is accepted, together with `chats/{meetupId}`. Confirming appends the participant’s uid to `confirmedBy`; when both have confirmed the status becomes `confirmed`. Cancelling/completing closes the chat (read-only) and disables the actor’s location share.
- **Account deletion** re-authenticates email/password users, deletes the user’s activities, requests, meetups, chats, messages, location shares, notifications, tokens, blocked list, availability and profile, then deletes the Firebase Auth account.

---

## Privacy & safety model

- **No exact location by default.** All stored profile, availability, post, request and meetup coordinates are rounded to two decimal places (~1.1 km grid) plus a short geohash. Distance labels in the UI are approximate.
- **Precise location is opt-in, mutual and temporary.** Only during an active meetup can a participant start sharing exact GPS. The share is written to `meetups/{meetupId}/location_shares/{uid}` with `expiresAt` at most 30 minutes ahead. Firestore rules allow the *other* participant to read it only while **both** participants have an enabled, unexpired share. Stopping sharing or closing the meetup disables it immediately. The UI opens coordinates in a maps app via `geo:`/`https:` links — Alongside itself never displays a raw coordinate list.
- **Public places first.** The app repeatedly recommends busy, well-lit public places and includes tips in request/meetup screens and the Safety Center.
- **Blocking** is symmetric in effect: once either user blocks the other, requests and messages between them are rejected, pending requests are withdrawn, and blocked users are filtered from Discover/Home feeds.
- **Reporting** supports users, messages and meetups; reports go to the write-only `reports` collection for moderation.
- **18+ only.** Sign-up validates age ≥ 18 in the UI, in the repository and in Firestore rules. “Smoke Together” is marked 18+ and non-promotional, with Chai suggested as a smoke-free alternative.
- **Emergency shortcuts** — Safety Center offers one-tap dial intents for 15 (Rescue), 1122 (Rescue) and 115 (Health) using `tel:` links.

---

## Scheduled jobs & push notifications

`functions/index.js` (Node 22, `firebase-functions` v2, `firebase-admin`):

| Function | Trigger | What it does |
| --- | --- | --- |
| `pushOnNotification` | Firestore `onDocumentCreated` on `users/{userId}/notifications/{notificationId}` | Sends an FCM multicast push to all of the user’s registered device tokens, includes notification `data` (`type`, `requestId`, `meetupId`, `chatId`, `activityId`) for deep links, and prunes invalid tokens |
| `expireAvailability` | Scheduled every 5 min | Marks expired availability `active = false` and notifies the owner |
| `expireMeetupRequests` | Scheduled every 5 min | Marks pending requests past `expiresAt` as `expired` and notifies the sender |
| `expireActivityPosts` | Scheduled every 10 min | Marks expired activity plans as `expired` |
| `sendMeetupReminders` | Scheduled every 5 min | Reminds both participants ~15 min before an active meetup, then stamps `reminderSent = true` |
| `expireMeetups` | Scheduled every 10 min | Marks active meetups past `expiresAt` (`agreedTime + duration + 30 min`) as `expired` |

All functions run in `us-central1` with schedules evaluated in `Asia/Karachi`. Adjust `REGION` / `TIME_ZONE` at the top of `functions/index.js` if needed.

Foreground pushes are surfaced as in-app snackbars via `SathApp`; background/terminated pushes use the system tray notification payload.

---

## AdMob preparation

Ads are **disabled** in this release (`AdsConfig.enabled = false` in `lib/ads/ad_slot.dart`) and `DiscoverAdSlot` renders nothing, so no fake or placeholder ads are shown. When you are ready:

1. Add `google_mobile_ads` to `pubspec.yaml` and add the AdMob App ID meta-data to `android/app/src/main/AndroidManifest.xml` (`com.google.android.gms.ads.APPLICATION_ID`) and `ios/Runner/Info.plist` (`GADApplicationIdentifier`).
2. Request consent (UMP SDK) before initialising the SDK.
3. Set `AdsConfig.enabled = true` and replace the placeholder in `DiscoverAdSlot` with a real `BannerAd`/native ad widget.
4. Keep the policy guardrails already reflected in the UI: **no ads in chats or active meetups**, **no tobacco/restricted-product advertising** (especially near Smoke Together), and respect `AdsConfig.premiumRemovesAds` for a future premium tier.

---

## Platform configuration

### Android (`android/app/src/main/AndroidManifest.xml`)

- `applicationId` / `namespace`: `com.sath.app`, `minSdk 24`
- Permissions:
  - `INTERNET`, `ACCESS_NETWORK_STATE`
  - `ACCESS_COARSE_LOCATION` (nearby discovery) and `ACCESS_FINE_LOCATION` (only requested when the user opts in to temporary precise location sharing)
  - `POST_NOTIFICATIONS` (Android 13+)
  - `READ_EXTERNAL_STORAGE` (`maxSdkVersion=32`, for gallery picking on older Android)
- `<queries>` entries for `geo:`/`https:` map links, `tel:` dialer and `ACTION_PROCESS_TEXT`
- App label: **Alongside**

### iOS (`ios/Runner/Info.plist`)

- Display name **Alongside**, bundle id `com.sath.app`
- `NSLocationWhenInUseUsageDescription` explaining approximate discovery vs explicit 15-minute meetup sharing
- `NSPhotoLibraryUsageDescription` for profile photos
- `UIBackgroundModes: remote-notification` for FCM

---

## Testing

```bash
flutter analyze     # zero issues
flutter test        # repository unit tests + widget smoke tests
```

`test/widget_test.dart` covers Demo Mode auth, 18+ rejection, availability publish/expire, approximate-location coarsening (profile + live pin), plan creation, duplicate request prevention, accept → meetup + chat creation, messages/read receipts, confirmations, blocking/reporting, account deletion, demo reset, persistence across repository instances, and widget smoke tests: Welcome screen branding/demo accounts, Community Guidelines, onboarding, the full demo walk-through (tabs, Create menu, Discover request sheet, Meetups, Profile), the Discover nearby map (live/demo pins, marker summary card, request sheet) and report-sheet validation.

---

## Project structure

```
lib/
  main.dart                     # boot: SharedPreferences → SathRoot
  app.dart                      # SathRoot, SathApp, AuthGate, suspended/error screens
  core/                         # theme, constants (12 activities, guidelines), validators,
                                # formatters, location_utils, firebase_config, app_scope
  models/                       # SathUser, Availability, ActivityPost, MeetupRequest, Meetup,
                                # Chat/ChatMessage/LocationShare, AppNotification, Report
  data/
    sath_repository.dart        # single backend contract used by every screen
    firebase_repository.dart    # production: Auth + Firestore + Storage + FCM
    demo_repository.dart        # local-only Demo Mode backend
    demo_seed.dart              # fictional Lahore preview users (Demo Mode only)
  services/location_service.dart
  screens/
    auth/                       # splash, onboarding, welcome, login, signup, profile setup
    home/, discover/, create/   # main tabs, create plan, matches
                                # discover/nearby_map_view.dart = OSM nearby map mode
    meetups/                    # meetups list + detail (confirm/cancel/complete, location share)
    chat/                       # real-time chat
    notifications/              # notification center
    profile/                    # profile, edit, my posts, blocked users
    safety/                     # safety center, community guidelines
  widgets/                      # cards, sheets, buttons, avatars, ads slot, etc.
firestore.rules                 # Firestore security rules
firestore.indexes.json          # composite indexes for all queries + scheduled jobs
storage.rules                   # Storage rules (profile pictures only)
functions/                      # Cloud Functions (push mirroring + scheduled jobs)
firebase.json                   # Firebase CLI config
firebase.env.example.json       # template for compile-time Firebase options
```

---

## Known limitations / next steps

- **Firebase Auth / Storage still need the two one-time console clicks** described under [Firebase Mode](#firebase-mode) (project `smoke-connect-app`, Spark plan). Firestore rules/indexes are deployed; real sign-up/sign-in cannot succeed until **Authentication → Get started** is clicked, and profile photo uploads need **Storage → Get started**. This is a console permission/ownership requirement, not a code issue — the API refuses to initialize Auth/Storage for this project until the owner clicks it.
- **Live end-to-end verification:** once those clicks are done, rebuild with `flutter build apk --release --dart-define-from-file=firebase.env.json` and verify sign-up → login → Discover (Live/Plans/Map) → request → meetup → chat on a real device. There is no Android device/emulator or billing account in the build environment.
- **Google Sign-In** requires `GOOGLE_WEB_CLIENT_ID` (empty until the Google provider is enabled in Firebase Auth and the Web OAuth client is copied), Android SHA-1 fingerprints (debug SHA-1 for `com.sath.app` is already registered) and the Google provider enabled in Firebase Auth. Without them the button shows a clear configuration message.
- **Cloud Functions / FCM push** are not deployed because they require the Blaze (pay-as-you-go) plan; in-app notifications still work without Functions. FCM token registration is best-effort; add `google-services.json` (Android) / `GoogleService-Info.plist` + APNs key (iOS) for production push.
- **Map tiles:** the nearby map uses the public OpenStreetMap tile server (`tile.openstreetmap.org`) with a `com.sath.app` user agent and on-map attribution. It is fine for development, demos and light production use under the [OSM Tile Usage Policy](https://operations.osmfoundation.org/policies/tiles/); for high traffic, switch `urlTemplate` in `lib/screens/discover/nearby_map_view.dart` to a commercial tile provider or your own tile server. OSM public tiles are not intended for heavy apps.
- **AdMob** is prepared but intentionally disabled.
- The GitHub repository name/remote still points to the original repository URL; renaming the remote repository requires GitHub account access (`gh` CLI or the GitHub web UI).
