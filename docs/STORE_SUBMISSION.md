# Publishing Ethio Build Connect to the App Store & Google Play

This is the end-to-end guide to get the mobile app onto **Google Play** and the
**Apple App Store**. It covers build/signing, the store listings, the privacy
declarations both stores now require, and the blockers to clear first.

> Companion docs: `ANDROID_BUILD.md` (build commands), `PRE_RELEASE_CHECKLIST.md`,
> `LIVE_BROADCASTING.md` (the live feature reviewers will test).

---

## 0. App identity (already configured)

| Field | Value |
|---|---|
| App name | **Ethio Build Connect** |
| Android application id | `com.ethiobuildconnect.app` |
| iOS bundle id | `com.ethiobuildconnect.housingplatformapp` |
| Version (pubspec) | `version: <name>+<build>` in `pubspec.yaml` (`1.2.0+7` on 2026-12-18). Codemagic reads both from there (iOS takes the build number from TestFlight instead) |
| Launcher icon | `assets/branding/ethio-build-connect-logo.png` (via `flutter_launcher_icons`) |

The application/bundle IDs are permanent once published — don't change them.

The Android id was `com.ethio_properties.housing_platform_mobile` up to version 1.2.0 (7), which
was only ever distributed as an APK from the download page. Android treats the new id as a
different app: the first APK built with it installs beside the old one instead of updating it, so
people with the old APK uninstall it and sign in again in the new one. The Android OAuth client
for Google sign-in must also be created again for the new package name
(`docs/PURCHASE_ORDERS_MOBILE.md`, "Google sign-in setup").

---

## 1. What the stores check, and where each one stands (2026-12-18)

| Requirement | State |
|---|---|
| HTTPS only | **Done.** The app's default API is `https://ethiobuildconnect.et/api/v1`. A release build refuses plain HTTP and trusts only system certificates (`android/app/src/main/res/xml/network_security_config.xml`); only a debug build allows HTTP (`src/debug/res/xml`). |
| Privacy policy | **Done.** `https://ethiobuildconnect.et/privacy` covers account data, camera, microphone and live video. |
| Account deletion in the app | **Done.** Profile → Delete account (`DELETE /users/me`). |
| Account deletion on the web | **Done once the frontend is deployed.** `https://ethiobuildconnect.et/delete-account` explains the app, website and email routes and what is kept. Give this address to Play ("Delete account URL") and to App Store Connect. |
| Reporting user-generated content | **Done once the backend is deployed.** A flag button on the live viewer and on every replay opens "Report this broadcast"; admins review reports under Admin → Live broadcasts → Viewer reports and can take the broadcast down. Broadcasts also need an organizer's approval before going live. |
| Target API level | The build targets whatever the Flutter in `codemagic.yaml` targets (API 36 with Flutter 3.44+). Check the Console's "Target API level" notice before each release. |
| 16 KB memory pages | **Checked** on the 1.2.0 (7) arm64 APK: every native library, WebRTC included, is aligned to 16 KB or more. Recheck after a Flutter or `livekit_client` upgrade. |
| LiveKit reachable | The live feature needs the LiveKit server up over TLS at review time, or switch live off in Admin → Display settings so reviewers do not meet a dead screen. |

### What only the account owner can do

1. **Play Console developer account** ($25 once) with identity verification. An organisation account
   (Dream Team Trading PLC) needs a D-U-N-S number; a personal account created since late 2023 must
   run a closed test with real testers before production (Google's rule: check the current numbers
   in the Console; it was 12 testers for 14 days).
2. **Upload keystore** in Codemagic as `ethiobuildconnect_keystore`, and a Google Cloud service
   account with access to the app in the Codemagic group `google_play`
   (`GCLOUD_SERVICE_ACCOUNT_CREDENTIALS`). Google requires the first `.aab` of a new app to be
   uploaded by hand in the Console; after that the `android-internal` workflow publishes.
3. **A test login for reviewers** (§8) and the screenshots and feature graphic (§4).

### The Play build and the download-page APK are signed differently

Play re-signs the app with its own key. A phone that has the APK from `download.html` cannot update
to the Play build: the person uninstalls the APK first. Say so on the download page when the Play
listing goes live, and stop publishing new APKs if Play becomes the only channel.

---

## 2. Versioning

`pubspec.yaml` → `version: <marketing>+<build>` (e.g. `1.0.0+1`).
- **Marketing** (`1.0.0`) is what users see; bump for releases.
- **Build** (`+1`) must **strictly increase** for every upload to either store,
  even for the same marketing version. Play rejects a re-used `versionCode`;
  App Store Connect rejects a re-used build number.

Override at build time without editing the file:
```bash
flutter build appbundle --build-name=1.0.1 --build-number=2 --dart-define=...   # Codemagic derives these from pubspec.yaml
```

---

## 3. Android → Google Play

### 3.1 Signing (upload key + Play App Signing)
Release signing reads `android/key.properties` (already wired in
`android/app/build.gradle`). It is now **gitignored** — never commit it or the
keystore.

1. Generate an upload keystore (one-time, keep it backed up safely):
   ```bash
   keytool -genkey -v -keystore upload-keystore.jks \
     -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```
2. Copy `android/key.properties.example` → `android/key.properties` and fill in
   `storePassword`, `keyPassword`, `keyAlias`, `storeFile` (put the `.jks` in
   `android/app/` and set `storeFile=upload-keystore.jks`).
3. Enrol in **Play App Signing** (default for new apps) — Google holds the app
   signing key; you keep the upload key. If you lose the upload key you can reset
   it with Google's help; **do not lose the keystore** otherwise.

### 3.1a Sideload (download-page) APK signing
The APK on ethiobuildconnect.et/download.html is **not** the Play build: it is
side-loaded, so Android only lets it update an installed copy when both were
signed with the **same key**. The first preview APK was signed with a developer's
local Android *debug* key, which cannot be reproduced elsewhere; from v1.0.1 the
sideload APK is signed with a dedicated keystore (`sideload-keystore.jks`, alias
`sideload`, DN `CN=Ethio Build Connect, O=Dream Teams Trading PLC`).

- Keep that keystore and its `key.properties` **out of git** (both are ignored)
  and backed up with the Play upload key. Losing it means every tester must
  uninstall before the next update.
- Build the download-page APK with it in place (`android/app/sideload-keystore.jks`
  + `android/key.properties`), bumping `version:` in `pubspec.yaml` first so the
  `versionCode` increases:
  ```bash
  # --split-per-abi keeps plugin native libs (WebRTC) to one ABI too; a plain
  # --target-platform build still ships x86_64/armeabi-v7a copies (~59 MB vs ~36 MB).
  flutter build apk --release --split-per-abi
  cp build/app/outputs/flutter-apk/app-arm64-v8a-release.apk \
     ../housing-platform-frontend/public/downloads/ethio-build-connect.apk
  ```
  then update the version / size chips in `public/download.html`.
- Verify the signer before publishing:
  ```bash
  $ANDROID_HOME/build-tools/36.0.0/apksigner verify --print-certs app-arm64-v8a-release.apk
  ```
- Testers who still have the debug-signed v1.0.0 must uninstall it once; later
  versions signed with the sideload key install as normal updates.

### 3.2 Build the App Bundle (.aab — required by Play)
```bash
flutter build appbundle \
  --release \
  --build-name=1.0.1 --build-number=2 \
  --dart-define=API_BASE_URL=https://ethiobuildconnect.et/api/v1
# output: build/app/outputs/bundle/release/app-release.aab
```
This is a **minified/R8** release; `android/app/proguard-rules.pro` now keeps the
LiveKit/WebRTC, OkHttp, permission_handler and secure-storage classes so the
release build doesn't strip them. **Test the release build on a device**
(`flutter build apk --release` and install) before uploading — R8 issues only
show at runtime.

### 3.3 Play Console setup
1. Create the app in the **Play Console** (default language, app name "Ethio Build Connect").
2. **Internal testing** track first → upload the `.aab` → add testers → validate
   on real devices, especially the live camera path.
3. Complete these before production rollout:
   - **Data safety** form — see §5.
   - **Content rating** questionnaire (IARC) — see §5.
   - **App access** — give reviewers a test account (email/OTP) so they can reach
     signed-in features and the "Go live" flow. Note in review comments that live
     broadcasting requires an approved request (or that an organizer approves).
   - **Target audience & content** — not directed at children.
   - **Privacy policy** URL: `https://ethiobuildconnect.et/privacy`.
   - **Data deletion**: account-deletion URL `https://ethiobuildconnect.et/delete-account`.
   - **Ads**: the app contains no ads.
   - **Financial features**: declare that the app shows information about bank loans and
     mortgages from partner banks; it does not itself lend. Property and goods are physical, so
     Google Play Billing does not apply to those payments.
   - **User-generated content**: live video is approved by an organizer before it is shown, can
     be reported from the viewer and from each replay, and is taken down by admins.
   - **Store listing** assets + copy — §4 and §6.
4. Promote to **Closed → Open → Production** as you gain confidence.

### 3.4 Android permissions (declared) & why
| Permission | Why (for the Play listing) |
|---|---|
| `INTERNET`, `ACCESS_NETWORK_STATE` | Talk to the backend / stream video |
| `CAMERA` | Live broadcasting + capturing listing photos |
| `RECORD_AUDIO`, `MODIFY_AUDIO_SETTINGS` | Live audio while broadcasting |
No background location, no contacts, no SMS — keep it that way to avoid extra
Play declarations.

---

## 4. Required graphical assets (both stores)

Prepare these once; sizes below.

**Google Play**
- App icon: 512×512 PNG (32-bit, with alpha).
- Feature graphic: 1024×500 PNG/JPG.
- Phone screenshots: 2–8, min 1080px on the short side (16:9 or 9:16).
- (Optional) 7" & 10" tablet screenshots if you list tablet support.

**Apple App Store**
- App icon: 1024×1024 PNG, **no alpha, no rounded corners**.
- iPhone 6.7" screenshots (1290×2796) — required.
- iPhone 6.5" (1242×2688) — required if you don't provide 6.7"-only.
- (Optional) iPad 12.9" screenshots if you support iPad.

**Suggested screens to capture** (light theme): Home/marketplace, property
detail, the **Live** tab / broadcast wall, **Go live** preview, exhibition
register. Use a clean device frame; show the violet brand.

---

## 5. Privacy declarations

Answer these consistently across both stores and your privacy policy.

**What the app collects**
- **Account:** name, email, phone number (sign-in / registration).
- **User content:** listing photos (image picker), and **video + audio** when a
  user broadcasts live or submits video feedback.
- **Diagnostics:** none beyond standard crash/network (no analytics SDK is bundled).
- Data is sent over the network to the backend and, for live, to the LiveKit
  server. Encrypted in transit (HTTPS and WebRTC).

**Google Play → Data safety**
- Personal info: Name, Email address, Phone number → *Collected*, purpose
  "Account management / App functionality", **not shared**, encrypted in transit,
  user can request deletion (in the app, or `https://ethiobuildconnect.et/delete-account`).
- Financial info → *Purchase history* (orders and payments made through the platform), purpose
  "App functionality". Card numbers are entered on the payment provider's page, not in the app.
- Photos and videos, and Voice/audio → *Collected*, purpose "App functionality"
  (live broadcasting / feedback). Not shared for advertising.
- Data is not used for tracking/ads.

**Apple → App Privacy (nutrition labels)**
- **Contact Info:** Name, Email, Phone → linked to identity, used for App Functionality.
- **User Content:** Photos/Videos, Audio Data → linked, App Functionality.
- **Data Not Used to Track You.**

**Content rating**
- The app hosts **user-generated live video/feedback**, which raises the rating
  even though submissions are **admin-moderated** (broadcasts require approval).
  Answer the IARC questionnaire honestly (there is user-generated content that is
  moderated); expect roughly **Teen / 12+**. On Apple, note UGC + moderation in
  the questionnaire.

**Export compliance (Apple):** the app uses only standard encryption (HTTPS/TLS
and WebRTC DTLS-SRTP), so `ITSAppUsesNonExemptEncryption=false` is set in
`Info.plist` — no yearly self-classification report needed.

---

## 6. Store listing copy (ready to paste)

**Title:** Ethio Build Connect

**Short description / subtitle (≤80 Play / ≤30 Apple):**
`Ethiopia's real estate & construction marketplace`

**Promotional text (Apple, ≤170):**
`Browse verified properties, connect with builders and banks, and watch the Build Connect expo live.`

**Full description:**
```
Ethio Build Connect is Ethiopia's marketplace for real estate and construction —
connecting home buyers and renters with trusted developers, real estate
companies, banks, contractors, suppliers, consultants and architects.

• Browse verified property and building listings across Addis Ababa and beyond
• Explore financing options and industry partners in one place
• Follow the Ethio Build Connect exhibition — watch live broadcasts from booths
  and the show floor, and go live yourself from an exhibitor stand
• Register your interest as a visitor or exhibitor

Find your next home, project partner, or investment — all in one app.
```

**Keywords (Apple, ≤100 chars, comma-separated):**
`real estate,Ethiopia,property,rent,buy,construction,housing,Addis Ababa,exhibition,builders`

**Category:** Play → *House & Home* (alt: Business). Apple → *Lifestyle* (alt: Business).

**Contact / URLs:** support email + `https://ethiobuildconnect.et` (marketing),
`https://ethiobuildconnect.et/privacy` (privacy policy). Provide a support URL both stores require.

---

## 7. iOS → App Store

### 7.0 Free compile check before paying for a Mac build
`.github/workflows/ios-build-check.yml` runs `flutter build ios --release --no-codesign` on a
GitHub-hosted macOS runner. It needs no Apple account or certificate and catches CocoaPods
resolution, plugin podspec and Swift/ObjC compile problems, which is exactly what a new Flutter
plugin tends to break. It runs on pushes to `main` and pull requests that touch `ios/**`,
`pubspec.yaml` or `pubspec.lock`, and by hand from the Actions tab. macOS minutes are billed at
10x the Linux rate on private repos, so it deliberately does not run for Dart-only changes. Green
here means a Codemagic → TestFlight run will not fail on the build step.

The first run found two things worth knowing: the iOS stack now needs **Xcode 26.1 or newer**
(`device_info_plus` 12.4, a dependency of `livekit_client`, uses an iOS 26.1 SDK API), so the
workflow selects Xcode 26.2 rather than the runner default 16.4; and Flutter 3.47 raised the iOS
deployment target to **15.0**, which is now committed in `project.pbxproj`, `AppFrameworkInfo.plist`
and the `Podfile` instead of being re-applied on every build.


Requires a **Mac with Xcode** and an **Apple Developer Program** membership ($99/yr).

1. **App Store Connect:** create the app record with bundle id
   `com.ethiobuildconnect.housingplatformapp` and name "Ethio Build Connect".
2. **Signing:** in Xcode (`ios/Runner.xcworkspace`) set your Team; let Xcode
   manage signing, or create an App Store distribution certificate + provisioning
   profile. The camera/mic usage strings are already in `Info.plist`.
3. **Confirm min iOS** and that CocoaPods installed (`cd ios && pod install`).
   LiveKit/WebRTC generally need **iOS 13+**; set the deployment target
   accordingly in Xcode if a pod requires it.
4. **Build & archive:**
   ```bash
   flutter build ipa --release \
     --build-name=1.0.1 --build-number=2 \
     --dart-define=API_BASE_URL=https://ethiobuildconnect.et/api/v1
   ```
   Then open `build/ios/archive/Runner.xcarchive` in Xcode Organizer (or use
   `xcrun altool`/Transporter) and **upload to App Store Connect**.
5. **TestFlight:** test on real devices — especially the live camera path — before
   submitting for review.
6. **App Review information:** provide a **test account** and clear notes on how
   to reach the "Go live" flow (it's under the **Live** tab → "Go live"; a
   broadcast needs organizer approval, so either pre-approve one for the reviewer
   or explain the flow). Fill App Privacy (§5). Submit.

---

## 8. Reviewer notes (paste into both stores' review-notes field)

```
Test account: <email / phone + OTP or password you provision>

Most of the app (marketplace, listings, exhibition info) is usable without an
account. To review live video:
- Open the "Live" tab in the bottom navigation to see the public live wall.
- Tap "Go live" to open the broadcaster screen; grant camera + microphone.
- Broadcasting requires organizer approval before it goes live; we have
  pre-approved a stream / an organizer will approve during review.
User-generated broadcasts and video feedback are admin-moderated before they
appear publicly. Any viewer can report a broadcast or a replay with the flag
button on the player and on each replay; our admins review reports and remove
broadcasts that break the rules.
Account deletion: Profile -> Delete account, or https://ethiobuildconnect.et/delete-account
```

---

## 9. Final pre-submission checklist

- [ ] Backend with broadcast reports (migration `V116`) and frontend with `/delete-account` are **deployed** before the build is submitted.
- [ ] **Privacy policy** and **delete-account** URLs open in a private browser window.
- [ ] LiveKit reachable over TLS at review time, or live toggled off (§1).
- [ ] Report a test broadcast from the app and see it under Admin → Live broadcasts → Viewer reports.
- [ ] Release build **tested on a real device** (Android R8 + iOS), live path included.
- [ ] `key.properties` + keystore created, backed up, **not committed**.
- [ ] Build number incremented for this upload.
- [ ] Data safety / App Privacy filled to match §5.
- [ ] Content rating questionnaire completed (UGC + moderation noted).
- [ ] Icons + screenshots + feature graphic prepared (§4).
- [ ] Listing copy + support/privacy URLs entered (§6).
- [ ] Reviewer test account + notes provided (§8).
