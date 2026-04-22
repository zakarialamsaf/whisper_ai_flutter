# iOS Build Guide — WhisperAI Flutter

This project is already prepared for iOS. All Windows-side work is complete.
Follow this guide on a **Mac** (macOS 13+ recommended) to produce a working iPhone/iPad build.

Expected time: 2–4 hours first time, 10 min for subsequent builds.

---

## 0. Prerequisites (one-time Mac setup)

| Requirement | Check / Install |
|-------------|-----------------|
| macOS 13 Ventura or newer | `sw_vers` |
| Xcode 15+ (from Mac App Store) | `xcode-select -p` should print `/Applications/Xcode.app/Contents/Developer` |
| Xcode Command Line Tools | `xcode-select --install` |
| Homebrew | `brew -v` — if missing: https://brew.sh |
| CocoaPods | `brew install cocoapods` |
| Flutter SDK 3.x+ | https://docs.flutter.dev/get-started/install/macos |
| Apple Developer Account | free (personal provisioning) or $99/yr (distribution) |

**Verify everything:**
```bash
flutter doctor
```
Fix any red X or yellow `!` before continuing.

---

## 1. Copy the project to the Mac

Options:
- **Git clone** (if project is on GitHub/GitLab): `git clone <repo-url>`
- **Rsync from Windows share**
- **AirDrop / USB drive** — zip `E:\D\whisper_ai_flutter\` (exclude `build/`, `.dart_tool/`, `ios/Pods/`)

After copying, navigate in:
```bash
cd whisper_ai_flutter
```

---

## 2. Fresh dependency install

```bash
flutter clean
flutter pub get
cd ios
pod install --repo-update
cd ..
```

The `pod install` step downloads all native plugin frameworks (record, just_audio, permission_handler, file_picker, etc.). First run takes 5–15 min.

---

## 3. Sign the app in Xcode

```bash
open ios/Runner.xcworkspace
```

**Note:** Open `.xcworkspace`, NOT `.xcodeproj`. CocoaPods only works through the workspace.

In Xcode:
1. Click **Runner** in the left sidebar (blue project icon at top)
2. Select **Runner** target → **Signing & Capabilities** tab
3. Check **Automatically manage signing**
4. Pick your **Team** from the dropdown (sign in to Xcode with Apple ID if needed)
5. Confirm **Bundle Identifier** reads `com.zakaria.whisperai` (already set) — change if you want a different one
6. Plug in an iPhone (or use a simulator — only real device supports mic)
7. Select that device as the run target (top center of Xcode)
8. Press **⌘R** (or the Play button) to build + install

First install on an iPhone requires you to **trust the developer profile**:
- On iPhone → Settings → General → VPN & Device Management → tap your Apple ID → Trust.

---

## 4. Build a release .ipa (for distribution / TestFlight)

```bash
flutter build ipa --release
```

Output: `build/ios/ipa/whisper_ai_flutter.ipa`

**Distribution options:**
- **TestFlight** (preferred, invites testers via email): requires paid Apple Developer account ($99/yr)
  - Upload via Xcode: `Product → Archive → Distribute App → App Store Connect`
  - Or: `xcrun altool --upload-app -f build/ios/ipa/whisper_ai_flutter.ipa -u <apple-id> -p <app-specific-password>`
- **Apple Configurator 2** (direct install via USB) — free, Mac-only app
- **Direct install from Xcode** — plug iPhone, press Play

---

## 5. Verify the backend URL

Before shipping to your manager, confirm `lib/services/api_service.dart` points at the **live Lightning URL**:

```dart
static const String _baseUrl =
    'https://8000-01kh3b2ryd2tqfrzzydrnzgewx.cloudspaces.litng.ai';
static const String _wsUrl =
    'wss://8000-01kh3b2ryd2tqfrzzydrnzgewx.cloudspaces.litng.ai';
```

The host ID (`01kh3b2r...`) changes when Lightning restarts. Update both lines if the backend URL has rotated.

iOS requires HTTPS/WSS — already configured. No ATS exception needed.

---

## 6. Troubleshooting

### "Unable to resolve dependency tree"
```bash
cd ios && pod deintegrate && pod install --repo-update && cd ..
flutter clean && flutter pub get
```

### "No such module 'Flutter'" in Xcode
- You opened `.xcodeproj` instead of `.xcworkspace`. Close it, open `Runner.xcworkspace`.

### "Signing requires a development team"
- Xcode → Settings → Accounts → add your Apple ID
- Back in project → Signing & Capabilities → pick the team

### Microphone works in Android but not iPhone
- iPhone needs user to grant mic permission at first use — tap "Allow" when prompted.
- If prompt never appears, check `Info.plist` has `NSMicrophoneUsageDescription` (already present).

### Record audio not uploading
- Verify backend is reachable from iPhone's network: open Safari → `https://<backend-url>/api/health` → should return `{"status":"ok"}`.
- If no, iPhone might be on Wi-Fi that blocks Lightning. Try mobile data.

### App installs but crashes on launch
- Check Xcode console for the error.
- Common cause: `permission_handler` wasn't linked — rerun `pod install`.

---

## 7. Already-configured items (don't change unless needed)

| Setting | Value | File |
|---------|-------|------|
| Bundle ID | `com.zakaria.whisperai` | `Runner.xcodeproj/project.pbxproj` |
| Display name | `WhisperAI` | `Runner/Info.plist` |
| Deployment target | iOS 13.0 | `Runner.xcodeproj/project.pbxproj` + `Podfile` |
| Microphone permission | declared | `Runner/Info.plist` |
| Speech recognition permission | declared | `Runner/Info.plist` |
| Document picker permission | declared | `Runner/Info.plist` |
| Scene / Window config | UISceneDelegate | `Runner/Info.plist` |
| Backend URLs | HTTPS/WSS | `lib/services/api_service.dart` |
| Orientations | Portrait + landscape | `Runner/Info.plist` |

---

## 8. Submitting to App Store (optional, later)

Once you have TestFlight working and your manager approves:

1. App Store Connect → My Apps → + → New App
2. Fill: name, bundle ID (`com.zakaria.whisperai`), SKU, primary language
3. Upload screenshots (6.5" iPhone + 12.9" iPad required)
4. Write description, keywords, privacy policy URL
5. Submit for review (usually 24–48 hrs)

---

## Summary for your manager

> *"Android build is shipped. iOS project is fully prepared — all code changes, permissions, bundle identifier, and Pod configuration are in place. Compiling the `.ipa` requires one Mac-based build step (estimated 2 hours including first-time Xcode signing setup). The app will be functionally identical on both platforms."*

Good luck — you've got this.
