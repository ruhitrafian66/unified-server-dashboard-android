# Unified Server Dashboard for Android

Native Kotlin/Jetpack Compose client for a Unified Server Dashboard backend.

## Development

Use JDK 17 or newer (CI builds with 17, releases are built with Temurin 21). The
wrapper provides Gradle 9.6; the Android Gradle plugin (9.5) compiles Kotlin itself
and downloads the SDK platform (37) and build-tools (36.0.0) it needs once the SDK
licence is accepted. Set `ANDROID_HOME`, or put `sdk.dir=/path/to/android-sdk` in an
untracked `local.properties`. Do not commit API keys, local settings or build outputs.

```sh
./gradlew :app:testDebugUnitTest :app:lintDebug :app:assembleDebug :app:assembleRelease
adb devices
adb -s DEVICE_SERIAL install -r app/build/outputs/apk/debug/app-debug.apk
adb -s DEVICE_SERIAL shell am start -W -n com.unifiedserver.dashboard/.MainActivity
adb -s DEVICE_SERIAL shell pidof com.unifiedserver.dashboard
adb -s DEVICE_SERIAL logcat --pid=APP_PID
```

Use the same signing key for repeated installations. GitHub Actions' disposable
debug keystore is not a stable deployment identity: CI APKs may not update a
locally signed installation. For daily USB iteration build on the same Mac.
CI release builds are minified but unsigned.

## Delivery to phones (adb)

Phones get releases over adb from this Mac:

```sh
scripts/install.sh              # every connected phone
scripts/install.sh SERIAL ...   # only these
```

- `scripts/install.sh` runs the unit tests, builds a signed, minified release
  (versionCode = commits on master) and runs `adb install -r` on each phone. Android
  keeps the app's data and refuses an older build.
- **App signing key:** `~/.android/keystores/unified-dashboard-release.jks`, password in the
  macOS Keychain (service `unified-dashboard-release-keystore`). Never in git. Its
  certificate is SHA-256 `9a2c6152…db9b3a41`.
- **Back up the key and the Keychain entry off this Mac.** Losing either one means
  uninstalling and reinstalling the app on every phone.
- A copy installed from Android Studio is signed with a debug key: uninstall it first
  (this clears its saved server URL).

## User journeys

- **Home**: health, last update, resources, VPN and qBittorrent status.
- **Media**: Movies, TV discovery, Tracked shows and Torrents (source search,
  paginated results, magnet links). A tracked show starts after its latest aired
  episode (the server decides); its download button asks which episodes of the
  current season to fetch, as on the web dashboard.
- **Storage**: the server's download folder as a media library (`/api/library`):
  clean movie/TV entries with posters, seasons and episodes, duplicate and partial
  detection, junk cleanup and delete (which also removes the torrent).
- **Downloads bar**: shown above the navigation while torrents download; cycles
  through several (paused while touched); tap to stop, start or remove.
- **Server**: resources, CPU and temperature history (6 hours to 4 days), one storage
  bar per physical disk as the server detects it (e.g. "USB SSD · System + Media"),
  VPN and qBittorrent status, services, containers and confirmed power actions.
- **Settings**: accessible from screen toolbars; server URLs are tested before saving.

“Find sources” is always manual: it passes the title/year (or title/season) to
Media › Torrents and presents sources for you to select. It never automatically adds a file.

“Auto-download…” is a separate opt-in action with confirmation. Its rules require
1080p or higher (optionally 4K), at least one seeder, a known file size and a
filename matching the title plus movie year or TV season. An optional maximum
size can be set. Eligible sources are ranked by seeders across resolutions.
There is no silent lower-quality fallback. Filename metadata is a heuristic,
not a guarantee about actual file contents; choose manually when uncertain.

Automatic searches wait for completed server results and inspect all reported
pages, up to 2,000 results and a five-minute overall deadline. Incomplete or
oversized result sets require manual selection. A persistent Torrents card
shows searching, selection, adding, success, failure and cancellation. Once an
add request is sent, it cannot be safely cancelled or automatically retried:
check the downloads bar first if the network outcome is uncertain. A refusal the
server states (for example a link qBittorrent already has) is shown as "Not added"
and can be retried.

Settings and Tracked shows share one server-confirmed automation snapshot.
Failed refreshes retain known values and expose retry without changing them.

The app targets the backend's current API (unified-server-dashboard `befc6ea`):
every write sends `X-Requested-With: dashboard` (the backend's CSRF guard), and
Home/Server read one `/api/system/overview` call that tolerates partial failures.

TMDB is optional for server management but required for media discovery. Its key
is stored on the server (Settings → TMDB, verified before saving) and all TMDB
requests go through the backend's `/api/tmdb` proxy, so it works on every device.
Movies lists films newly out on digital/streaming, not cinema-only trending.
An optional personal OMDb key enables IMDb ratings; it is held in the app's
private preferences. Request bodies are not logged. Configure only a trusted
backend. This repository does not establish or audit backend authentication.
HTTPS is the default; the network-security XML allows plain HTTP only for explicit
local hosts and mDNS `.local` names (such as `dash.local`), not a private-network wildcard.
The app remembers the address a `.local` name last resolved to, because Android looks
these names up slowly; it forgets the address when a connection to it fails.

## Validation

Local JVM tests cover URL validation, action-response handling, setup/preferences,
search ownership/cancellation, settings and display transformations.
CI runs unit tests, lint and both build variants and retains reports and a debug
APK. Live server mutations are deliberately not exercised by automated tests.

Before a release, also test on a disposable fresh installation and with TalkBack,
large fonts, rotation, offline/reconnection, different screen sizes and the actual
backend version. In particular verify power actions and destructive operations
only against a test server.
