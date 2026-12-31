# Voxa: free voice dictation for Windows

**Hold a key. Speak. Let go.** Clean text lands wherever your cursor is.
Use it for essays, code, and talking to your AI. You speak about 3x faster than you type.

## [⬇ Download for Windows](../../releases/latest)

Click the link, then download **Voxa-Windows.zip** under *Assets*.

## Features

Hold to talk · Hands-free (double-tap to lock) · Auto clean-up · Backtrack ("2, actually 3") · Smart lists · Voice commands ("new line", "press enter") · Command Mode ("Hey Voxa, make this formal") · Styles · Dictionary · Snippets · Any language · Mic picker · Usage bar

## Setup (2 minutes)

1. **Unzip** the download and open `Voxa.exe`.
   If Windows shows a blue warning, click **More info**, then **Run anyway**. It shows because the app isn't code-signed.
2. **Paste a free Groq key** into Settings. Get one at [console.groq.com/keys](https://console.groq.com/keys).
3. **Pick your talk key.** Click the Talk key box and press the key you want. That key stops typing while it's bound, so choose one you never use.
4. **Hold the key, speak, release.** Your text pastes at the blinking cursor in any app.

Closing the window keeps Voxa running in the system tray. Right-click the tray icon to quit.

## Privacy

Voxa runs on your PC. Audio is sent to Groq only to be transcribed, using your own key.

## macOS (native Swift / Xcode app)

The macOS app is a native SwiftUI/Xcode project (`Voxa.xcodeproj`, generated from `project.yml` with `xcodegen`) with a Liquid Glass shell matching Viper, Toadboard and Gator — transparent window, native `.glassEffect` on the shell, cards and controls (text fields stay dark inset boxes), Hooey display face, the BrandMark pink squircle icon and a minimalist single-surface layout. Voxa lives in the menu bar (closing the window keeps it there; click the menu bar icon to reopen). Settings → Background switches between **Voxa Pink** and a **Colorless** glass wash.

1. Build: `scripts/make_dmg.sh` (or `xcodegen generate && xcodebuild -project Voxa.xcodeproj -scheme Voxa -configuration Release build`) → produces `dist/Voxa-1.2.0-arm64.dmg`.
2. Drag **Voxa** into Applications and open it.
3. First launch: click **Change talk key** in Settings if you want a different combo, allow **Microphone** when prompted, and open **System Settings → Privacy & Security → Accessibility** to turn on **Voxa** (the app also has an **Open Accessibility** button). It connects automatically once allowed.
4. Paste a Groq key in Settings (or pick Local Whisper with your own command) and hold **Control + Option** to dictate. Double-tap to lock hands-free; release/tap to stop.

Requires macOS 26+ (Apple Silicon) for Liquid Glass APIs. The Electron app remains the Windows build (`npm run dist`). The earlier Electron-based macOS build is still available via `npm run dist:mac`.

## Build it yourself

```
npm install
npm start          # run
npm run dist       # build for Windows (run on Windows)
npm run dist:mac   # build for macOS arm64 (run on macOS)
```
