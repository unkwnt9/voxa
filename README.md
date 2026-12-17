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

## macOS

This fork adds a native macOS (Apple Silicon) port:

1. Build: `npm install && npm run dist:mac` → produces `dist/Voxa-1.1.0-arm64.dmg`.
2. Drag **Voxa** into Applications and open it.
3. First launch: allow **Microphone** when prompted, then open **System Settings → Privacy & Security → Accessibility** and turn on **Voxa** so the global talk key and paste work. If listed, also enable **Input Monitoring**. Voxa connects automatically once allowed.
4. Paste a Groq key in Settings (or pick Local Whisper with your own command) and hold **Control + Option** to dictate.

The macOS port uses a small Swift helper (`helper/main.swift`, compiled to `bin/voxa-keys` by `scripts/build-helper.sh`) for the global key listener and paste/copy/enter events, plus an Electron overlay pill while recording. The build script ad-hoc signs the app. The window uses the native macOS hidden-inset title bar (traffic lights) and requires Electron 45+. Dictation audio is recorded as 24 kbps Opus when using Groq so uploads are ~10x smaller, and Groq calls reuse a keep-alive connection for lower latency.

## Build it yourself

```
npm install
npm start          # run
npm run dist       # build for Windows (run on Windows)
npm run dist:mac   # build for macOS arm64 (run on macOS)
```
