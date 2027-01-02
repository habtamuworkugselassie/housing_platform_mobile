# Ethio Build Connect: mobile app

Flutter (Riverpod, Dio). Android and iPhone, id `com.ethiobuildconnect.app`. Built by Codemagic
(`codemagic.yaml`, Flutter 3.47.9); a merge to `main` publishes the website APK.

One product in three repositories: this one, `housing-platform-backend` (server) and
`housing-platform-frontend` (website). Most features touch all three; the server goes first. Each
has a `CLAUDE.md`; read the one of every repository you change.

## Before building anything

These exist because work was built twice or built the wrong way. They come before speed.

1. **Look for it first.** The table below says where things are. If a request sounds like something
   in it ("messages", "translations", "reports"), open that screen before writing any. Say in two or
   three lines what exists and what is missing, then build only what is missing.
2. **Ask once when the request can be read two ways**, with the options and a recommendation, before
   writing code. Do not build one reading and rebuild it after a correction.
3. **Follow the website.** A screen here does what the same page does there, with the same words;
   `housing-platform-frontend/docs/BOUNDARIES.md` holds the owner's decisions.
4. **No lists in code of what the server already knows** (fields, record types, languages).
5. **Do the whole job in one pass:** server, website, app, tests, the Amharic. State what was not
   done or not verified in the last lines of the reply. Nothing here runs on a real phone: say so.
6. **Keep it short.** No restating the request, no narrating steps. Run the tests of what changed
   while working and the full suite once before pushing.

## The owner's rules

- **The bottom bar is not changed while a user is signed in.** Account entries are the floating
  buttons at the top right.
- The colour theme is not changed (violet and gold; never black or green).
- **No new package** without asking. `sign_in_with_apple` was approved once.
- **`pubspec.lock` is not committed with changes.** After any `flutter` command run
  `git checkout -- pubspec.lock`.
- No request that changes data is sent to the live site from a test, a script or a screenshot.
- Do not open a pull request unless asked, and never merge one: the owner merges.

## Where things already are

| Need | Use this, do not write another |
|---|---|
| Calling the server | `core/network/api_client.dart`; one service per area in `core/services/`, provided in `core/providers/` |
| Text in Amharic | Write plain English in `Text('...')`: `core/i18n/text.dart` translates it. `tr()` for text joined in code. Amharic is `assets/i18n/am.json` (sorted, one-space indent, no final newline); `python3 tool/extract_strings.py` rebuilds `assets/i18n/strings.json` |
| The Expo's dates | `core/i18n/expo_dates.dart`: a setting on the server (a super admin edits it on the website), read once at start and kept on the phone. Never write the date: name it in the text, `Text('{{expo_dates}} · Addis Convention Center')`, and `tr` fills it. The names are the server's (`ExpoDates.placeholders()`) |
| Typed content in Amharic (titles, descriptions) | The server does it: public reads use `ApiClient.getContent`. The workspace uses `get`, so a form holds the stored English. `learnAmharic` keeps the Amharic a record carries beside its English |
| A time from the server, a time sent to it | `core/utils/server_time.dart`: `serverTime(value)` reads it onto the phone's clock (the server sends UTC), `sendTime(moment)` sends it. Never `DateTime.parse` in a model or a screen; a calendar day (`yyyy-mm-dd`) is not a moment and is left alone |
| The workspace menu | `features/workspace/workspace_groups.dart` (who sees what: `workspace_access.dart`) |
| Workspace cards, errors, empty states | `features/workspace/widgets/workspace_widgets.dart`, `core/widgets/browse_widgets.dart` (`LoadErrorView`, `EmptyView`, `TagChip`) |
| A company's own profile, every attribute; its TIN; its registration documents | `features/workspace/company/company_profile_screen.dart` (the form holds every attribute a company has, as the website's) with `company_registration_sections.dart`: `CompanyTinSection` (the TIN in use, eTrade check, writing it, asking for a change, documents from eTrade) and `CompanyDocumentsSection` (the four documents with their review; the phone uploads a picture, a PDF goes through the website). `CompanyProfileService` holds the calls. The server says whether a TIN is locked and sends a changed registration detail back to review: the app decides neither |
| The chat agent (Selam) | `core/services/agent_chat_service.dart` (provided in `core/providers/agent_chat_provider.dart`, which also keeps the conversation while the app is open) and `features/agent/agent_chat_screen.dart`: `AgentLauncher`, the round button floating at the bottom right of every tab (`root_screen.dart`; raised on Live, above "Go live"), and `AgentChatScreen`. It is the website's public chat, `POST /public/support/chat`, sent with the app's language and `channel: app` so the server gives the app's directions. Its words are the website's (`common.supportChat.*`). What Selam knows and how she speaks is the server's; she sees no account. Not the buyer-and-agent chat below |
| A private question to a company | `core/services/enquiry_service.dart`, `features/workspace/screens/enquiries_screen.dart` (a company's inbox, a sender's own list, the company's reviews) |
| A chat between a buyer and an agent | `features/workspace/properties/agent_messages_screen.dart`. Not the same as an enquiry |
| Reviews on a public screen | `core/widgets/record_sections.dart` (`ReviewsSection`) |
| Reporting content | `core/services/report_service.dart`, `core/widgets/report_sheet.dart` (`ReportAction`) |
| Calling, mailing, opening a link | `callNumber` and friends in `core/widgets/record_sections.dart` |
| Terms, privacy, support, the app's version | `core/widgets/legal_links.dart` |
| A construction project's tasks, team, milestones, issues and documents | `features/workspace/construction/project_tasks_screen.dart` (tasks, one level of sub-tasks with "Part of", `TaskCard`, team) and `project_records_screens.dart` (milestones, issues, documents), opened from the project page's buttons; `my_tasks_screen.dart` is **My tasks** in the Construction group (`/construction-tasks/mine`). The server says what is `overdue` and rolls a phase's progress up from its tasks, so the project page reads the project again on the way back from Tasks. Every status, type and role comes from `ConstructionService.workChoices` (`/choices`), never a list here; so do each list's starting value (`defaults`: a new task's priority, a new member's role, the statuses Start work and Mark done set, a photo's type), the issue priorities, and what counts as open (`open` on a task or an issue), startable (`canStart`), late (a phase's `overdue`) and a phase whose % follows its tasks (`progressFromTasks`: no typed Progress then). A form sends a task's status and % only when they were changed in it. Every record opens to be read; its fields are locked for someone who may not change it. A date can be cleared; a day that has happened (a site log's, a milestone's reached day) cannot be after today. Documents are private: streamed to a temporary folder with `documentToFile` (`ApiClient.downloadTo`, never whole in memory), opened with `openFileAt`, and the folder is deleted when the screen closes; the app uploads photos only here (the picker's failure is shown, and the button waits while it is open), PDFs go through the website. A `CONSTRUCTION_ASSIGNED` notification opens the project (`screenForNotification`). Same as the website's project page `project_control_screens.dart`: the site log (one entry a day; only its author changes it (`canEdit`), nobody deletes it; Write today's log opens today's entry when there is one), change orders (their description always shown; Approve/Reject only when the server's `canDecide` says so, Edit and Withdraw only when its `canEdit` does, both for an admin who asked), the budget (every figure is the server's `/budget`, with an over-budget warning) and the schedule (a time line drawn from the phases, tasks and milestones already loaded; no endpoint of its own), each from a button on the project page. **Bill of quantities** (`project_boq_screens.dart`, a part of `project_records_screens.dart`): the project's bills and one bill, read again when it opens: its server `summary` (by kind, part of cost, phase by id, and each section's subtotal), who prepared and who approved it, and its lines under their sections with their cost parts; read only, written on the website; the approval sheet lists what each phase's budget becomes (`approvalPreview`) and sends the bill's `version`; a draft the reader cannot approve says why; the design it was measured from opens from the bill, with a notice when a newer version came after (`designDocumentLatest`); Approve only when the server's `canApprove` is true (someone other than who prepared it), and the project is read again on the way back since an approved bill sets the phases' budgets |
| Signing in | `features/auth`, `core/services/google_auth_gateway.dart`, `apple_auth_gateway.dart`. **The sign-in screen (`auth_screen.dart`) is the website's login and register pages** (the owner, 2026-12-30): the same headings, fields in the same order, the same words (copied from the website's `locales/en.json` with their Amharic), **Forgot Password?** emails a reset link to the address typed in the email box, after a pop-up asks whether that address is right (`POST /auth/forgot-password`) and says to check the inbox, with no separate page (the owner, 2027-01-01), the server's password rule checked before sending, and a company role choosing its company (`widgets/company_choice.dart`, shared with onboarding). Apple sign-in stays: the App Store requires it beside Google. A change to the website's login or register page is made here too |
| Choosing a workspace role after a Google/Apple sign-in | `features/auth/screens/onboarding_role_screen.dart`: a brand-new account (`AuthResponse.newUser`) picks Buyer/Realtor/Banker/Supplier; a buyer goes straight in, a company role is set with `AuthNotifier.chooseRole` (`POST /auth/choose-role`) and the company is registered on the website as everywhere else. `auth_screen.dart` routes new accounts here from both sign-in buttons |
| Joining an existing company (pending approval) | `core/services/join_request_service.dart`, `core/providers/join_request_provider.dart` (`myJoinRequestProvider`): while a request is pending the account is read-only on the server except its own profile; `workspace_screen.dart` shows the pending banner with Withdraw, `company_profile_screen.dart` shows the company with its edit buttons hidden and its TIN and documents sections locked, every other workspace screen hides the buttons that change data (each reads `membershipReadOnlyProvider`, which is also read-only until the server has answered; the request is asked again when the app comes back to the front and on the workspace's pull-to-refresh, so an approval opens the workspace without a restart; a form screen keeps its form with Save disabled; `WorkspaceAccess.pending` drops menu entries such as Submit a property, as the website does), so a new workspace screen with a write button gates it the same way, the company's admin decides in `company/company_members_screen.dart`. A withdraw takes the account's new buyer role (`AuthNotifier.reloadAccount`, `POST /auth/refresh`) and opens onboarding, as the website does. Requests for a company with no admin, and the declined ones a super admin reviews, are on the website's admin portal only (the owner, 2026-12-30) |
| Releasing to the stores | `docs/STORE_SUBMISSION.md`, pictures and listing text in `store/` |
| The phone's locked storage (sign-in, badge, saved reservation) | `lib/core/storage/secure_storage.dart`: `appSecureStorage`, `readSecure`, `clearSecure`. Never `FlutterSecureStorage()` elsewhere, never a bare `read` in a request's path: a storage that cannot be opened (restored by Android after a reinstall) once left every request waiting for ever. It is kept out of Android backups (`res/xml/backup_rules.xml`, `data_extraction_rules.xml`) |
| Finding out what fails on a phone (the app's debugging) | `lib/core/diagnostics/app_debug.dart`: `AppDebug`. An admin switches it under Settings in the admin portal; the app hears it with the display settings (`appDebug`) and again every minute, keeps what failed on the phone (requests through `ApiClient`, uncaught errors) and sends it in batches to `/public/app-failures` while it is on. Testing builds only: `--dart-define=APP_DEBUG=true`, set per workflow in `codemagic.yaml`, never for production (`test/build_versions_test.dart`). It notes an address's path and parameter names and the answer, never a header or what was typed. Nothing to add when a new screen calls the server through `ApiClient` |
| A picture from the server | `lib/core/widgets/sized_image.dart`: `netImage` (for `Image.network`), `sizedNetworkImage` (for `NetworkImage`), `decodeWidth` (for `CachedNetworkImage(memCacheWidth:)`); `PropertyImage` already does. A picture is read at the size it is shown, never whole: 81 photos of 3500 x 2300 read whole closed the app on a company's page. A page that can list many records is a `ListView` whose rows are the cards, not a `Column` in a scroll view (`test/sized_image_test.dart`) |
| Sending a file to the server | `lib/core/network/upload_part.dart`: `uploadPart(bytes, name)`, `uploadPartFromPath(path)`. They say what kind of file it is; never `MultipartFile.from...` in a service: a file sent with no kind was refused wherever the server wants a picture, a video or a document |
| The opening screen (splash), the logo drawn | `features/splash/screens/splash_screen.dart` with `core/widgets/logo_draw.dart`: `BrandLogoDraw` (the logo's three bars traced and filled, then the name) and `DrawnIn` (a sponsor's logo: its frame traced, then uncovered). The sponsors are the server's answer, `SponsorshipService.getSplashOrganizations` (Exclusive and Platinum/Premium): never choose levels in the app. Nothing moves when the phone asks for less motion |

Add a row when you add something another task could rebuild.

## Checks that are easy to get wrong

- `flutter test` and `flutter analyze` before pushing. A newer local Flutter prints many
  `material_ui` deprecation notes: they are not from the change.
- A test that lists the workspace menu fails when an entry is added: update it, that is expected.
- After adding text, run `tool/extract_strings.py` and add every new sentence to `assets/i18n/am.json`
  and to `docs/amharic-review.csv` (seven columns, CRLF). Amharic not written by a native reader is
  flagged there and in the pull request.
- Android: a plugin can add permissions to the build. `test/android_manifest_test.dart` keeps out the
  ones Google Play rejects; a new plugin's manifest is checked before it is added.
- **Every Android build has its own version code and version name** (the owner, 2026-12-23): the code is the `pubspec.yaml` number plus Codemagic's project build counter, and the name carries it (`1.3.0.57`; `1.3.0-alpha.57` and `1.3.0-internal.57` on the testing tracks). One step under `definitions` builds the Play bundle for the three track workflows (`android-internal`, `android-alpha`, `android-production`); the two APK workflows (`android-apk`, `android-apk-publish`) number the same way, so a phone with the website's APK is told when a newer one is published (`version.json`). `test/build_versions_test.dart` reads `codemagic.yaml` and fails on a build that does not. A Play install and a website install never update each other: Google re-signs Play's, and Android refuses an APK signed by another key until the app is uninstalled. The iPhone build takes its number from TestFlight. Raise `version: x.y.z` in `pubspec.yaml` for a new release name.
- The company's registered name is **Dream Team Trading PLC**.
