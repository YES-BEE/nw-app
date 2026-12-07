# NW Pad

NW Pad is a Flutter mobile app scaffolded for Android and iOS. The starter
includes login, password change, logout, and a Material 3 NFC scanner. Scan results,
authentication tokens, and password-change recovery state stay in memory for the
current app run. Reopening after closing or clearing the app requires sign-in.

## Getting started

Install the Flutter stable version in `.flutter-version`, Android Studio with the
Android SDK, and JDK 17. On macOS, install Xcode and the native dependency tooling
required by `flutter doctor`. Accept Android SDK licenses with
`flutter doctor --android-licenses`.

The native template defaults target Android API 36 (minimum API 24) and iOS 15.0.
The Android build uses Gradle 9.5.0, AGP 9.3.1, and Kotlin 2.4.20 from the pinned
Flutter template.

```sh
flutter doctor
flutter pub get
flutter devices
flutter run -d <device-id> --dart-define-from-file=config/development.json
```

This workspace also has an ignored local Flutter SDK at `.tools/flutter`. In
PowerShell, use `.\.tools\flutter\bin\flutter.bat` and
`.\.tools\flutter\bin\dart.bat` if Flutter is not on your PATH.

## Structure and conventions

```text
lib/
  app/                         App composition and theme
  core/                        Authenticated resource client, API failures and paging
  features/auth/
    domain/                    Auth contracts, profile and token models
    data/                      HTTP endpoints and app-run session storage
    presentation/              Auth gate, session controller and form screens
  features/nfc/
    domain/                    Plugin-independent service contract and models
    data/                      Native NFC adapter and session ownership
    presentation/              Scanner controller, bottom sheet and account launcher
  features/styles/
    domain/                    Typed style model
    data/                      Paged style API requests and response mapping
    presentation/              Styles controller, search/list page and style card
  features/tags/
    domain/                    Registered NFC tag model
    data/                      Existing NW Track tag lifecycle API
    presentation/              Tag list controller, NFC onboarding and editor
  features/lots/
    domain/                    Typed lot model and trolley-link failure codes
    data/                      Paged, searchable lots for a selected style
    presentation/              Lots controller, list page and lot item
test/                          Controller and widget tests using fake services
integration_test/              Device UI smoke test with simulated NFC/backend
android/                       Official Flutter Kotlin/Gradle application template
ios/                           Official Flutter Swift/Xcode application template
.github/workflows/             Formatting, analysis, tests, and native build checks
```

Dependencies are injected at the app boundary. Keep native plugins in the data
layer and business behavior in controllers/services. Use feature directories as
the product grows. The starter uses Flutter's built-in state management instead
of adding a framework before it is needed. Commit `pubspec.lock` for reproducible
application dependencies. Upgrade it deliberately with the test suite.

`app/production_workspace.dart` composes the styles and lots features, owns their
controllers, and handles navigation. Each page renders controller state and
forwards user events; API calls, paging, debounce, errors, and cancellation live
in controllers and repositories. The styles page stays mounted when viewing
lots, preserving its search, loaded pages, and scroll position when returning.
Style cards read `total_quantity` directly from the paginated `/styles` response.
The backend calculates the actual sum of lot quantities, matching style details,
and returns zero when no lot quantity is available. Loading a style page makes
one listing request and no per-style detail requests.
Both lists share the header, loading widgets, and spacing in `AppTheme` (24px
between cards and 16px of extra bottom space). Trolley-link buttons are
enabled for eligible unlinked lots. They open the NFC bottom sheet, validate
the scanned trolley tag on the server, and remove the lot after linking. This uses the existing `POST /nfc/resolve` and
`PUT /lots/{id}/trolley` endpoints. PAD Style Configurator access is scoped to
these actions; the backend still enforces lot ownership and trolley availability.

Style Configurators can open **Tag management** from the NFC icon in either
listing header when their current `/auth/me` profile grants the `tags` module.
Missing or empty grants hide the entry; updated profile grants also close an
open tag screen if access is removed. Scan a physical tag, enter its name, and save it using
`POST /nfc-tags`; unknown tags are registered without calling `/nfc/resolve`.
The tag screen supports server search, infinite paging, editing,
deletion, and restoring deleted tags. Asset icons identify the tag type; Edit,
Delete and Restore icon actions appear at the top right of their tag cards.
`TAG_PAGE_SIZE` controls its initial and
subsequent page size (default 10). New tags are unassigned and available for the
existing NW Track asset configuration workflows. Assigned tags cannot be deleted
until unassigned; backend error details appear directly in the app.
The backend must include PAD Style Configurator access to the existing tag
endpoints, with the `tags` module and `CONFIGURE` permission still required.

`AuthenticatedApiClient` receives its resource transport and session authorizer
through dependency injection. `AuthController` owns session refresh and logout;
feature repositories do not depend on it. API JSON is parsed into typed models
at the repository boundary. Repositories return failure codes, while presentation
maps those codes to localized messages in `lib/l10n/app_en.arb`.

Style Configurator lot pages accept READY or DISPATCHED status and require route sequence exactly 1.
Missing or null sequences are excluded. Linked/Unlinked chips partition these
lots by status alone: READY is Unlinked and DISPATCHED is Linked, regardless of trolley_id. Other statuses and later-route lots are excluded
from both views, including after trolley release, refresh and reopening. Status
filtering runs before backend pagination. Linking restarts the selected page so
the remaining lots are not skipped when records move to Linked. Linked cards
offer **Reassign trolley** until the first Process Manager acceptance; no Delink
action is exposed in NW Pad.

Style Configurator READY lot cards expose **Link trolley & dispatch**: the
existing trolley-linking API now automatically dispatches a READY lot. The
confirmed DISPATCHED response moves the card into Linked while its route sequence remains 1.
They do not make a separate `POST /lots/{id}/dispatch` request, which the backend
blocks for this role. Process Managers retain separate linking and dispatch
actions for their completed station work.

Assigned, on-shift Process Managers see the resulting notification in Incoming
lots. That view refreshes every 15 seconds while foregrounded and on resume,
retains its loaded pages, and pauses polling during NFC receipt operations.
Both roles share the same lot-card surface, header, typography, spacing,
button sizing and current-location field. A normal Current location label sits
above the bold actual location value, without a row background or border.
Trolley codes come from the lot or live notification response; other asset names use existing scoped
asset reads. Active Process Manager cards show the loaded current process name.
When a name cannot be read, the field falls back to the provided location type.
Incoming lots uses the same listing-header refresh icon.
The main Process Manager list is the notification feed, grouped into one card
per lot, using the same infinite scrolling and scroll-to-top button as the style
and lot listings. Further pages load automatically near the end; failed pages
offer Retry while keeping loaded cards visible.
There is no separate notification sheet. The header bell shows the
number of loaded incoming and ready-for-dispatch cards, counting each lot once.
Each card offers its
status-based receive, trolley-link or dispatch action directly.
The feed uses the live lot status, route, visit, trolley and progress returned by
`GET /notifications`; it does not make per-card `GET /lots/{id}` requests.
Each refresh checks `/auth/me` for active, on-shift process/station assignments.
Cards require a matching live notification destination and current route step,
plus live embedded executions for one of the manager's own processes. Completed/skipped
work is hidden unless the lot is ready for trolley linking and dispatch.
Dispatched visits and later-route lots disappear on subsequent refreshes and
after app restart; a later valid return to the same manager is a separate visit.
The updated backend overlays live fields onto older stored notifications too.
Malformed responses missing destination/route identity are excluded.
Backend record counts still drive paging when
a page's cards are filtered out. The required `processExecutions` array is parsed
from each notification and filtered by the manager's current on-shift assignments.
Cards reuse those executions without per-notification station-visit requests.
Quantity, trolley and destination data are accepted
from the expanded live notification payload, including progress and next-process
text. Current/next process summaries also accept NFC mode, quality and reason.
For device work, live `currentMachineId`/`currentMachineName` identify the active
machine and supply Current location across refresh and reopening. Successful
machine placement uses the resolved tag name until Start creates machine usage.
Missing or malformed execution arrays fail response validation without a request
fallback. Successful process actions refresh the notification feed directly;
they do not trigger a station-visit execution read. The existing
15-second polling and post-action refresh fetch current notification values.
Incoming cards require `DISPATCHED` status, independent of event type.
Process Managers also see Ready for dispatch lots when their current status is
`READY_FOR_DISPATCH`. They can link a trolley through the operator
`POST /lots/{id}/trolley-link` API, then use the green Dispatch action.
`POST /lots/{id}/dispatch` chooses the next station and emits the existing
incoming-lot notification. Completed final lots have no dispatch action.
Active `AT_STATION`, `IN_PROCESS`, `IN_STORAGE` and `AT_QC` lots remain in the main
list and bell count. Process actions appear directly inside each lot card, with
no Manage processes button or process sheet. Cards use assigned embedded executions and
support NFC start (process or one device), pause, resume, unblock and completion.
Start, Pause, Resume and Complete use concise labels with icons. Pause is amber and Complete is green. Ready lots show Link trolley until linked,
then show Dispatch; an unlinked lot has no disabled Dispatch button.
A successful process/device placement scan is retained in memory for the same
visit and execution. Start reuses that UID when it matches the process NFC mode,
so no second scan is needed. Evidence is consumed on the first start attempt;
other processes, incompatible tag types and sessions without that evidence still
use the backend-required scan. Nothing is persisted across logout or restart.
Lot cards use the attached compact design: a colored state edge and badge,
quantity and location on one row, and a blue/teal current-to-next process panel.
Their shared responsive height matches style cards at the same width and text
scale, with 48 dp action buttons. Extra assigned process actions remain available
by scrolling the action row horizontally. Accept is blue, Start teal, Pause amber,
Resume purple and Complete green.
Quality Complete opens a bottom sheet to collect passed/rejected quantities and
remarks, keeping the listing cards equal in height. The sheet retains entered
values and backend errors on failure, and closes on successful completion. Backend
errors are shown verbatim when supplied. Stored lots with a storage-unit location
can be retrieved by scanning a trolley through the existing retrieval endpoint.
Receiving and every process action refresh lot status immediately, so a ready
lot can be linked to a trolley and dispatched next from the same listing.
Notifications are parsed into typed models in the notifications feature; the
NFC placement flow remains in the lots feature. Accept and place scans the
destination once and submits it to the backend, which validates eligibility.
Storage-area tags are no longer supported. Storage-unit tags send `STORAGE` with
`storageLocationId`; process and machine tags send `PROCESS_AREA` with the
matching visit's `processExecutionId`.

The scanner has one sheet presentation with shared visual widgets. Process
Managers use Incoming lots and its NFC receipt flow; other PAD roles retain
their existing account landing screen.

The lot screen's Style selector opens a searchable, paged sheet of accessible
styles. The picker has its own styles controller so it does not change the
search or loaded pages on My styles. Choosing a different style replaces the
lots controller, clears lot search, and starts at the first lot page; closing
the sheet leaves the current selection unchanged.

## Authentication

The login and password-change behavior follows the existing application's API
contract. All user-facing branding remains **NW Pad** and login always sends
`clientType: PAD`. Accounts returned with another channel, inactive status, or
disabled access cannot enter the scanner.

The app discovers `GET /auth/credential-policy` anonymously before showing login
or credential-change fields. Policy failures show Retry and never silently select
PIN rules. PIN is the backend default; PASSWORD uses its configured length bounds.
All fields remain full-width and masked, with no visibility toggle. The factory's
fixed credential mode applies to login, current and new credentials equally. PIN
fields use the numeric keypad and four ASCII digits; password fields use text input
and configured Unicode code-point length validation. There is no account conversion
or credential-policy upgrade flow. Credentials preserve whitespace and leading
zeros. PIN entry accepts at most four ASCII digits; password input is never
truncated. API field names remain `password`,
`currentPassword`, and `newPassword`.

1. Sign in with a username and existing PIN or password. The app loads `/auth/me` before granting
   access or requesting a refresh token.
2. Accounts with `must_change_password: true` must change their initial or reset
   credential first. No refresh
   token is issued before this change.
3. `existingCredential` must mirror the top-level policy. Login, current and new
   values use those same rules; backend field errors are retained.
4. After `{changed: true, authentication: {...}}`, the app adopts the replacement
   access token, discards previous tokens and saves a completion marker. It obtains
   a new refresh token using the replacement access token, then reloads `/auth/me`.
   If setup fails, **Finish session setup** retries only those steps during the
   current app run. After restarting, sign in with the new password instead.
   Passwords are never saved in recovery state.
   A lost or malformed change response returns to sign-in rather than replaying
   the mutation. Sign in using the new credential if the change succeeded.
5. The header provides **Logout**. Mandatory credential changes cannot
   be bypassed. Signing out removes the protected screen and clears local
   credentials even when the server logout request fails.

The authentication gate replaces the screen instead of pushing login behind the
scanner, so back navigation cannot reopen a signed-out screen. Token expiration
is checked during restoration, API calls, and app resume; active sessions renew
at expiry. Terminal renewal failures return to login. A wrong current password
does not trigger token refresh or discard a usable session.

### API configuration

Debug launches automatically load `config/development.json`, including when using
plain `flutter run` or the IDE Run button. It contains only public configuration
and matches the portal's development server: `http://192.168.0.200`, API version
`v1`. Explicit `--dart-define` or `--dart-define-from-file` values override the
development defaults. Profile/release builds require explicit configuration.
A physical device must be able to reach this server on the local network. Change the host
there if the server address changes. No passwords or tokens belong in these
files; build defines are not secret storage.

`STYLE_PAGE_SIZE` in the same config controls the number of styles fetched for
the first page and each automatically loaded page, including search results. It
defaults to `10`; accepted values are integers from `1` to `100`. Invalid values
fall back to `10`. Explicit build defines override the development config, for
example `--dart-define=STYLE_PAGE_SIZE=15`. Rebuild the app after changing it.

`LOT_PAGE_SIZE` independently controls initial and subsequent automatic lot requests,
including lot searches within the selected style. It also defaults to `10` and
accepts integers from `1` to `100`, falling back to `10` for invalid values.
Override it with `--dart-define=LOT_PAGE_SIZE=15` or the same JSON config file.

`ENABLE_LOT_PAUSE` controls the Pause button on Process Manager lot cards and
defaults to `false`. Set it to `true` in the configuration JSON (or use
`--dart-define=ENABLE_LOT_PAUSE=true`) to enable pausing, then restart/rebuild the
app. Already paused lots can still Resume when this flag is disabled.
Lot cards display `current_location_type` from the API; missing locations show
"Not provided". Unlinked trolleys have no placeholder text.

Styles, lots, and the style-selection sheet load subsequent pages automatically
near the bottom using Flutter's built-in scrolling. A bottom spinner indicates
paging; failures preserve the loaded cards and show Retry rather than repeatedly
requesting the failed page. Hidden lists pause automatic paging. No additional
pagination plugin is required.

Style and lot lists show a scroll-to-top action after scrolling down. The style
picker keeps search fixed above its own clipped list surface, preventing the
selected-row highlight from painting behind search.

The app appends `/api/{API_VERSION}/auth/` to `API_BASE_URL`:

| Operation | Method and path |
| --- | --- |
| Login | `POST login` with username, password, `clientType: PAD` |
| Profile | `GET me` with bearer authorization |
| Issue refresh token | `POST refresh-tokens` with bearer authorization |
| Renew access | `POST refresh` with refreshToken |
| Change password | `POST change-password` with currentPassword and newPassword |
| Logout | `POST logout` with refreshToken and bearer authorization |

Use `config/production.example.json` as a template for an HTTPS endpoint.
Android factory LAN releases can use `config/release.json`, which enables HTTP
to `http://192.168.0.200` with `ALLOW_INSECURE_API: true`. Build with:

```powershell
flutter build apk --release --dart-define-from-file=config/release.json
```

The API client accepts HTTP only when `ALLOW_INSECURE_API` is explicitly enabled,
including in profile/release builds. Android's release transport policy follows
the same flag; HTTPS builds can leave it false. GitHub release builds use the
`ALLOW_INSECURE_API` environment variable alongside `API_BASE_URL`.
iOS release transport settings remain unchanged; `Info-Debug.plist` permits local
development connections. Native permission/NFC strings shared by `Info.plist`
and `Info-Debug.plist` should be maintained together.

### Session storage

`RunSessionStore` keeps tokens and password-change recovery state only in memory.
Normal background/resume keeps the current login, but a new app run starts signed
out, including after removal from recent apps or process termination. Startup
clears any legacy credentials from secure storage for the configured backend.
Closing the app does not depend on a lifecycle callback: the OS may kill it
without notification. Immediate server-side token revocation cannot be guaranteed
on force-close; the explicit Logout action still calls the backend.
Android backup/device-transfer rules exclude secure preferences. iOS Keychain
Sharing and NFC capabilities are configured for `com.nw.nwpad`; regenerate
provisioning profiles with those capabilities before device deployment.

If local credential removal cannot be confirmed, the login screen reports a
secure-storage failure rather than silently reporting successful cleanup. A
successful sign-out clears retained scan results by disposing the scanner.

Auth controller and mocked HTTP tests cover password-change recovery, startup
restrictions, PAD channel enforcement, stale responses after logout, validation,
and offline logout. Widget tests exercise login, the mandatory change gate,
finishing retries, and direct-button logout. These tests are added but have not
been executed locally under the existing Dart execution restriction.

## Branding and theme

The supplied logo is preserved at `assets/branding/logo.png` and displayed on the
scanner screen. Native Android/iOS launcher icons and launch screens use this
artwork on the navy brand background. Inter Variable is bundled locally with its
OFL license, so typography does not require a network connection.

`lib/app/app_theme.dart` centralizes the supplied palette and component styling:

| Token | Value |
| --- | --- |
| Primary / pressed or hovered | `#0957f7` / `#0045d4` |
| Main / secondary text | `#091832` / `#65718a` |
| App background / card surface | `#00102d` / `#ffffff` |
| Input border / table header | `#d9dfe9` / `#f7f9fc` |
| Configuration background | `#f5f7fb` |
| Configuration text / secondary | `#17243b` / `#697b96` |
| Configuration divider | `#e1e7f0` |

`AppTheme.standard` is active. Future configuration routes can use
`AppTheme.configuration`, with the light palette. Both themes use 12px corners,
Flutter's default Material 3 typography, including 16px large body text,
14px normal body/button text, 22px large titles, and 24px small headings.
Buttons have 56px minimum visual height; Flutter retains accessible
touch-target padding. Flutter themes map the supplied MUI styles to cards,
buttons, inputs, dialogs, menus, chips, and tables. Web-specific CSS behaviors
such as input focus shadows and dialog title borders need widget-level styling
when those screens are implemented.

Regenerate native assets on Windows after replacing the source logo:

```powershell
.\scripts\Generate-BrandAssets.ps1
```

The generator preserves proportions, reserves Android adaptive-icon safe space,
and exports opaque iOS launcher images.

## Languages and localization

The app uses Flutter's `gen-l10n` workflow with English (`en`) as its only
supported language. Other device languages fall back to English. The localization
structure is ready for future languages. `NwPadApp.locale` supports an override for
tests or a future language settings screen. There is no in-app language picker or
saved language preference yet.

- `lib/l10n/app_en.arb`: source messages, descriptions, and placeholders.
- `l10n.yaml`: localization generation settings.
- `lib/l10n/generated/`: generated Dart files, excluded from Git.
- `scan_messages.dart`: maps stable scan message codes to translated text.

After changing translations, run:

```sh
flutter pub get
flutter gen-l10n
```

Add a language by translating all keys into `lib/l10n/app_<locale>.arb`, then
regenerate. Supported Flutter locales are generated from the ARB files. Keep user
text out of controllers/services; return typed codes and translate in the UI.
Use placeholders for dynamic values instead of joining translated fragments.
Timestamps use locale-aware date/time formatting in the device's local time zone.
Use directional padding/alignment for future right-to-left languages; tag IDs
remain left-to-right. Existing screen content wraps and scrolls for longer text.

The iOS reader-sheet instructions come from the active Flutter translation.
Native NFC usage descriptions are separately maintained in
`ios/Runner/en.lproj/InfoPlist.strings` and registered in the Xcode project.
When adding a language, register its native strings resource, Xcode known region,
and `CFBundleLocalizations` entry too. The brand name **NW Pad** stays unchanged.

Localization generation and Flutter tests remain blocked locally by the Windows
Application Control restriction described below. CI explicitly generates the
localizations before analysis and tests.

## NFC scanning

Storage placement scans a standalone `STORAGE_UNIT` tag directly. Units have no
Storage Area or owning Station; the lot's production visit controls authorization.
The backend permits one stored lot and one active NFC tag per active unit. Occupied
unit errors are displayed from the backend, and the scanner can read another unit.
Lot cards display `Storage Unit <code>` using the backend's physical location code.
Retrieve to trolley uses `/storage-units/{id}/retrieve` and the existing trolley scan.
Storage Area scanning and the area unit picker are retired.

- Foreground, user-initiated scanning through `nfc_manager` 4.x.
- ISO 14443 and ISO 15693 polling, with a single result per session.
- Checks for unsupported or disabled NFC before starting a session.
- Cancellation, 30-second scan timeout, duplicate-start prevention, and native
  session cleanup on completion, disposal, or backgrounding.
- Tag identifiers are displayed in hexadecimal with a scan timestamp. Results
  stay in memory and are neither persisted nor sent to a server.
- No background tag dispatch, tag writing, or automatic URL execution.

On Android, a native reader stays active for the entire foreground lifetime,
with NDEF checking disabled because the app reads identifiers only. Starting a
scan accepts one identifier; completion, cancellation, and timeout stop accepting
results without releasing reader mode to the system tag viewer. Idle detections
are discarded. Reader mode is released when the activity pauses and restored
on resume. Remove and re-present a tag when starting another scan.

Test with physical NFC-capable devices and the actual tags used by NW Pad.
Emulators and simulators cannot validate the reader. Tag support varies by phone;
for example, iOS does not support every Android MIFARE technology. An NFC UID is
an identifier, not proof of identity or authorization, and some tags randomize it.

### Android

The main manifest declares `android.permission.NFC` and an optional NFC hardware
feature. NFC is a normal permission, so no runtime permission prompt or generic
permission plugin is needed. The app remains installable on devices without NFC
and explains the limitation. Enable NFC in device settings and tap **Check NFC
availability** after returning. No camera, location, storage, or Bluetooth
permissions are requested. Network access is declared for authentication. Secure
storage uses Android's protected storage without biometric permissions.

### iOS

`Info.plist` contains `NFCReaderUsageDescription`. `Runner.entitlements` includes
the `TAG` reader-session format and is connected to all Runner build
configurations. Use a physical supported iPhone, a paid Apple Developer team,
and a provisioning profile with **Near Field Communication Tag Reading** enabled.
Open `ios/Runner.xcworkspace` in Xcode and select your team under Signing &
Capabilities. Confirm the NFC capability is present and regenerate profiles if
needed. iOS builds and signing require macOS/Xcode.

FeliCa polling is intentionally excluded. Add actual FeliCa system codes before
enabling ISO 18092. If your tags require ISO 7816 application selection, add their
real AIDs under `com.apple.developer.nfc.readersession.iso7816.select-identifiers`
in `Info.plist`. Do not populate these with arbitrary identifiers.

## Application identity and release setup

The initial Android application ID and iOS bundle identifier are
`com.nw.nwpad`. Confirm ownership
and change both before registering store listings or production services. The
display name is **NW Pad**. Launcher icons use the supplied brand logo.

Configure release signing and store credentials outside source control. The
Android release build requires a signing configuration; the template's debug-key
fallback has been removed. Never commit keystores, passwords, provisioning
profiles, or production secrets. Client-side build defines are not secret storage.

Release signing reads `android/key.properties`; use
`android/key.properties.example` as the template on another machine. Its
`storeFile` path is relative to `android/`. The local keystore is at
`android/keystore/nw-pad-release.jks`, and both it and `key.properties` are ignored
by Git. Keep a secure backup of both files and reuse the same key for future
updates. A fresh checkout can build debug APKs without these files, but release
builds fail with an explicit signing error rather than emit an unsigned APK.
See the [Flutter Android signing guide](https://docs.flutter.dev/deployment/android#sign-the-app)
for generating a key or configuring store distribution.

## Validation and builds

GitHub Actions runs the Flutter checks and builds a development-configured
Android debug APK with ARM64 support. For a successful push or manual run, open
**Actions → Verify and build NW Pad**, select the run, and download
`nw-pad-android-debug-<commit SHA>` from **Artifacts**. It contains
`app-debug.apk` and its SHA-256 checksum. The APK uses the API address in
`config/development.json`, which must be reachable from the test device.

### Install the latest GitHub debug APK on Windows

Install GitHub CLI and run `gh auth login` once with access to this repository.
Start an Android Studio emulator (or connect and authorize a USB-debugging phone).
Find its ID with `adb devices`; if ADB is not on PATH, use
`& "$env:LOCALAPPDATA\Android\sdk\platform-tools\adb.exe" devices`.
From the `nw-app` directory, run:

```powershell
.\scripts\Install-LatestGitHubApk.ps1 -Repository YES-BEE/nw-app -Branch main -DeviceId emulator-5554
```

Choose `-Branch dev` to test that branch instead. The script selects the latest
successful **push** run of `flutter.yml` on the chosen branch, downloads its debug
artifact, verifies the SHA-256 checksum and device CPU support, then installs and
opens NW Pad. It does not build locally or start the emulator. Downloads remain
under ignored `build/github-apk/`. Run the command again when you want a newer
build. Manual and PR runs are excluded. Expired artifacts require a new push build.
Use `-AdbPath` if the Android SDK is installed in a custom location.

Installation uses `adb install -r` to preserve app data where possible. If the
installed version uses a different signing key, installation stops; it never
automatically uninstalls the existing app. The downloaded build retains the API
address embedded by CI. Real NFC scanning still requires a physical device.

### Signed Android builds

Create a GitHub Actions environment named `android-release`. Restrict it to the
branches or tags you trust for signed builds and add these environment secrets:

- `ANDROID_KEYSTORE_BASE64` — the existing release keystore encoded with
  `base64 -w 0 <path-to-keystore>` on Linux.
- `ANDROID_STORE_PASSWORD`, `ANDROID_KEY_ALIAS`, and `ANDROID_KEY_PASSWORD` —
  the values used for that keystore and signing key.

Set the environment variable `API_BASE_URL` in GitHub Actions to the HTTPS API
address. Set `API_VERSION` there if the server uses a version other than `v1`.
Keep the existing signing key for upgrades and increase the build number in
`pubspec.yaml` when preparing a new version.

On the workflow page, choose **Run workflow**, select the desired ref, and
enable **Build a signed Android APK**. Download
`nw-pad-android-release-<commit SHA>` from the completed run. The workflow
verifies the signature and includes the SHA-256 checksum. To update an
installed copy in place, it must use the same signing key.

### Local validation

For a physical ARM64 Android phone on Windows, build and install together:

```powershell
.\scripts\Install-Phone.ps1 -DeviceId "<phone-id-from-flutter-devices>"
```

This command builds the current source for ARM64, saves a separate
`build/app/outputs/flutter-apk/app-phone-debug.apk`, checks that the ARM64 Flutter
engine is present, then installs and launches it on the selected phone. Flutter
and ADB can be passed explicitly with `-FlutterPath` and `-AdbPath`.
An emulator run can overwrite `app-debug.apk` with an x86-64 build; installing
that APK on an ARM64 phone can succeed but crash at launch with a missing
`libflutter.so`. Build for the phone before installing, rather than reusing an
emulator APK. `flutter install --debug` installs an existing APK; it does not
rebuild it for the selected device.

```sh
dart format --output=none --set-exit-if-changed lib test integration_test
flutter analyze --fatal-infos
flutter test --coverage
flutter test integration_test/workspace_smoke_test.dart -d <device-id> --dart-define-from-file=config/development.json
flutter build apk --debug
# On macOS, without signing:
flutter build ios --debug --no-codesign
```

CI is configured to run these checks on Linux and macOS. A passing unsigned build does not verify
NFC entitlements, provisioning, or real tag interoperability. Before release,
verify successful reads, repeat scans, cancellation, timeout, disabled NFC,
background/resume, and unsupported tags on Android and iPhone hardware.

The device smoke test exercises login, style-to-lot navigation, NFC failure and
retry, successful trolley linking, and logout on the real Flutter/Android UI.
Its backend and NFC reader are simulated, so it uses no real credentials and
does not change factory data. Real tag interoperability still requires the
hardware checks above. Use `scripts/Install-Phone.ps1` for subsequent phone
installs, since emulator test builds use a different CPU architecture.

## References

- [Flutter architecture recommendations](https://docs.flutter.dev/app-architecture/recommendations)
- [NFC plugin setup and API](https://pub.dev/packages/nfc_manager)
