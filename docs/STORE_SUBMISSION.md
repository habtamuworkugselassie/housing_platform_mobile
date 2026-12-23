# Publishing Ethio Build Connect to the App Store & Google Play

This is the end-to-end guide to get the mobile app onto **Google Play** and the
**Apple App Store**. It covers build/signing, the store listings, the privacy
declarations both stores now require, and the blockers to clear first.

> Companion docs: `ANDROID_BUILD.md` (build commands), `PRE_RELEASE_CHECKLIST.md`,
> `LIVE_BROADCASTING.md` (the live feature reviewers will test).

---

## 0. App identity

| Field | Value |
|---|---|
| App name | **Ethio Build Connect** |
| Android application id | `com.ethiobuildconnect.app` |
| iOS bundle id | `com.ethiobuildconnect.app` |
| Version (pubspec) | `1.3.0+9`: release name `1.3.0`, base number `9`. Every Android build gets its own: the code is the base plus Codemagic's project build counter and the name carries it, for example code `57`, name `1.3.0.57` (`1.3.0-alpha.57` on closed testing, `1.3.0-internal.57` on internal testing). iOS takes the build number from TestFlight |
| Launcher icon | `assets/branding/app-icon.png` (via `flutter_launcher_icons`) |
| Devices | Android phones and tablets; iPhone only for the first release (`TARGETED_DEVICE_FAMILY = 1`), so no iPad screenshots are needed |

Both ids are the same, and each is permanent once the first build is uploaded: do not change them.
The iPhone id was `com.ethiobuildconnect.housingplatformapp` until 2026-12-18; anything registered
at Apple or Google under that name (the App ID, an App Store Connect app record, the Sign in with
Apple setting, an iOS OAuth client) has to be created again under the new one. The Kotlin `namespace` in `android/app/build.gradle` is `com.ethiobuildconnect.app`
too. Up to 1.2.0 (7) the Android id was `com.ethio_properties.housing_platform_mobile`, only ever
distributed as an APK: Android treats the new id as a different app, so people with the old APK
uninstall it and sign in again in the new one.

**The APK that was on the website used the old Android id** (`com.ethio_properties.housing_platform_mobile`).
A build with the new id installs as a second app beside it, so people who have the old one remove it
once. After the Play listing is live, point the website's download page at the Play listing instead of
the APK: an APK signed with the sideload key and the Play build cannot update each other.

---

## 1. What the stores require, and where it is in the app

| Requirement | Status |
|---|---|
| HTTPS only | Done. Release builds call `https://ethiobuildconnect.et/api/v1`; Android cleartext is off in release, iOS has no ATS exception. |
| Privacy policy | Done. `https://ethiobuildconnect.et/privacy`, linked in the app (sign-in screen, Profile > About). |
| Terms of use, with no tolerance for objectionable content | Done. `https://ethiobuildconnect.et/terms`, section "Objectionable content and reporting"; shown on the sign-in and register screens. |
| Delete the account in the app | Done. Profile > Delete my account. Web address for the Play form: `https://ethiobuildconnect.et/privacy#delete-account`. |
| Sign in with Apple beside Google (Apple 4.8) | Done in code. **Needs the owner's setup in 1a.** |
| Report content, and act on reports (Apple 1.2, Play user-generated content) | Done. The flag on a review, live broadcast, property, building, listing, tender and company page; the reported item is hidden for that person at once; reports arrive at `/admin/reports` on the website. **Someone must look at that page daily** (Apple expects action within 24 hours). |
| iOS privacy manifest | Done. `ios/Runner/PrivacyInfo.xcprivacy`. |
| No payment for digital goods outside the stores | Nothing to do. Everything paid for through the app is a physical good, a property or an exhibition stand, which the stores do not take a share of. Say so in the review notes (section 8). |

### 1a. Sign in with Apple: one-time setup (owner)

1. developer.apple.com > Certificates, IDs & Profiles > Identifiers > `com.ethiobuildconnect.app`:
   tick **Sign In with Apple**, save. Codemagic fetches a new profile on the next build.
2. Nothing else is needed to sign in: the server checks the token against the bundle id above.
3. So that deleting an account also revokes the Apple sign-in (Apple 5.1.1(v)): Keys > create a key
   with **Sign In with Apple**, download the `.p8` once, then set on the server:
   `APPLE_SIGNIN_TEAM_ID`, `APPLE_SIGNIN_KEY_ID`, `APPLE_SIGNIN_PRIVATE_KEY` (the contents of the `.p8`).
   Without them sign-in works and deletion still deletes the account; only the revoke call is skipped.

### 1b. Sign in with Google on Android: new OAuth client (owner)

Google sign-in moved to the Google Cloud project `ethio-build-connect-518112` (the
ethiobuildconnectexpo account) on 2026-12-18: the app, the website and the backend use its web
client, and the backend still accepts the previous project's for older copies of the app. That
project has an **Android OAuth client** for package `com.ethiobuildconnect.app` with the SHA-1 of the
Codemagic keystore (`D0:05:A4:0D:82:DA:98:48:E6:E4:22:A2:E5:18:56:74:5E:F9:E3:EF`), which signs the
sideload APKs and the bundles uploaded to Play. After the first Play upload add a second Android
client with the SHA-1 of the **Play App Signing key** (Play Console > App integrity), or the Google
button fails for installs from Play. The iPhone needs its own iOS client in the same project
(`codemagic.yaml`, `GOOGLE_IOS_CLIENT_ID`); until then the Google button is hidden on iPhone.

### 1c. Live streaming at review time

Reviewers will open the Live tab. With no broadcast it shows a clear empty state, which is fine.
"Go live" needs a signed-in exhibitor and an organizer's approval; the review notes explain it.
LiveKit must be reachable while the app is in review.

---

## 2. Versioning

`pubspec.yaml` → `version: <marketing>+<build>` (e.g. `1.0.0+1`).
- **Marketing** (`1.0.0`) is what users see; bump for releases.
- **Build** (`+1`) must **strictly increase** for every upload to either store,
  even for the same marketing version. Play rejects a re-used `versionCode`;
  App Store Connect rejects a re-used build number.

Override at build time without editing the file:
```bash
flutter build appbundle --build-name=1.3.0 --build-number=8 --dart-define=...   # Codemagic derives these from pubspec.yaml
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
  --build-name=1.3.0 --build-number=8 \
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
   - **Privacy policy** URL (section 1).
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

## 4. Pictures (ready in `store/`)

| File | Use |
|---|---|
| `store/screenshots/iphone-6.9/*.jpg` (1290x2796, six) | App Store Connect > iPhone 6.9" display. Apple scales them for smaller iPhones. |
| `store/screenshots/play-phone/*.jpg` (1080x1920, six) | Play Console > Phone screenshots. |
| `store/play-feature-graphic.png` (1024x500) | Play Console > Feature graphic. |
| `store/play-icon-512.png` | Play Console > App icon. The App Store takes its icon from the build. |

The screens inside them are the real app drawn from the live site's data, without a phone's status
bar. They are remade by capturing the app again; nothing in them is mocked up.

---

## 5. Privacy declarations

Answer the same way in both stores; this matches `ios/Runner/PrivacyInfo.xcprivacy` and the
privacy policy.

| Data | Collected | Linked to the person | Purpose | Shared | Tracking |
|---|---|---|---|---|---|
| Name | yes | yes | App functionality, account | no | no |
| Email address | yes | yes | App functionality, account | no | no |
| Phone number | yes | yes | App functionality, account | no | no |
| User ID (the Google or Apple account identifier, when used to sign in) | yes | yes | App functionality | no | no |
| Photos and videos (listing pictures, live video) | yes | yes | App functionality | no | no |
| Audio (live broadcasts) | yes | yes | App functionality | no | no |
| Other user content (reviews, enquiries, messages, reports) | yes | yes | App functionality | no | no |
| Purchase history (orders and reservations) | yes | yes | App functionality | no | no |
| Address (a delivery address typed on an order) | yes | yes | App functionality | no | no |
| Payment info (a refund account the buyer types on an order) | yes | yes | App functionality | no | no |
| Location, contacts, browsing history, advertising id, diagnostics | no | | | | |

- No advertising, no analytics SDK, no tracking. Apple: **Data Not Used to Track You**.
- Play Console > App content > **Advertising ID**: answer **No**. The manifest removes the `AD_ID` permission and `test/android_manifest_test.dart` checks it.
- Encrypted in transit: yes. People can ask for deletion: yes (in the app, and the address in section 1).
- Play asks whether payment details are collected: card and wallet details are typed on Chapa's page
  in the browser, not in the app, but a buyer may type a refund account on an order, so **yes, optional**.
- The filled Play form is `store/play_data_safety.csv` (Play Console > App content > Data safety >
  Import from CSV). Change it when the app starts or stops collecting something.
- **Content rating:** answer that people can post content (reviews, live video), that it is moderated
  and can be reported and blocked. Expect Teen / 12+.
- **Play > App content > Target audience:** 18 and over. **Ads:** none.
- **Export compliance (Apple):** `ITSAppUsesNonExemptEncryption=false` is already in `Info.plist`.

---

## 6. Listing text

Ready to paste, English and Amharic, in `store/listing.md`.

- **Category:** Play: *House & Home*. Apple: primary *Business*, secondary *Lifestyle*.
- **Support URL:** `https://ethiobuildconnect.et/contact`. **Marketing URL:** `https://ethiobuildconnect.et`.
  **Privacy policy:** `https://ethiobuildconnect.et/privacy`.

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
   `com.ethiobuildconnect.app` and name "Ethio Build Connect".
2. **Signing:** in Xcode (`ios/Runner.xcworkspace`) set your Team; let Xcode
   manage signing, or create an App Store distribution certificate + provisioning
   profile. The camera/mic usage strings are already in `Info.plist`.
3. **Confirm min iOS** and that CocoaPods installed (`cd ios && pod install`).
   The deployment target is iOS 15.0.
4. **Build & archive:**
   ```bash
   flutter build ipa --release \
     --build-name=1.3.0 --build-number=8 \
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

## 8. Reviewer notes (paste into both stores)

```
Test account: <an email and password you create for the reviewer; do not use a real customer's>

Most of the app works without an account: properties, products, services, tenders,
the company directory and the exhibition pages.

Sign in: email or phone with a password, Google, or Sign in with Apple.
Delete account: Profile > Delete my account.

User content and moderation: people can post reviews and exhibitors can broadcast
live video. Every review, broadcast, listing and company page has a flag button to
report it; the reported item is hidden for that person at once and our moderators
act on reports within 24 hours. The terms of use, shown at sign-in, do not allow
objectionable content.

Live video: the Live tab shows current broadcasts. "Go live" is for exhibitors of
the Ethio Build Connect Expo (20-24 February 2027) and needs an organizer's approval,
so the tab can be empty outside the exhibition.

Payments: orders in the app are for physical goods, real property and exhibition
stands, paid by bank transfer or through Chapa (an Ethiopian payment provider) in
the browser. No digital content or subscription is sold.
```

---

## 9. What only the owner can do

- [ ] Apple Developer: tick **Sign In with Apple** on the app id; create the key and set the three server values (1a).
- [ ] Google Cloud: Android OAuth client for the new package and SHA-1s (1b).
- [ ] App Store Connect: create the app, put its numeric Apple ID in `APP_APPLE_ID` in `codemagic.yaml` (it is still `0000000000`), run the *iOS - TestFlight* workflow.
- [ ] Play Console: create the app with id `com.ethiobuildconnect.app`, run *Android – Play alpha (closed testing)* in Codemagic for testers (version `1.3.0-alpha`), and *Android – Play production* for the public release (version `1.3.0`); *Android – Play internal testing* is for the team only. Each build has its own version code, so an upload is never refused as already used. A new personal developer account must run a closed test with 12 testers for 14 days before production; an organization account does not.
- [ ] Both stores: upload the pictures (section 4), paste the text (section 6), fill the privacy forms (section 5), paste the review notes with a test account (section 8).
- [ ] Install the TestFlight and internal builds on real phones: sign in each way, report something, delete a test account, open the Live tab, call a company.
- [ ] Have a native reader check the Amharic in `store/listing.md` and `docs/amharic-review.csv`.
- [ ] Name the person who reads `/admin/reports` every day.
- [ ] Keep the upload keystore and its passwords backed up outside the repository.
