# 0001 — Native SwiftUI macOS app with Liquid Glass shell

**Status:** Accepted

Voxa's macOS app is a native Swift/Xcode project (`Voxa.xcodeproj`, generated from `project.yml` with xcodegen) matching Viper, Toadboard and Gator: a transparent full-size-content window hosting a SwiftUI root that paints one `.glassEffect(.regular.tint(...), in: RoundedRectangle(cornerRadius: 26))` panel over Viper's ambient radial wash, the bundled Hooey display face, and native `.glassEffect` everywhere inside the shell — cards, section panels, banners, mode tiles, tinted capsule buttons, circular icon buttons and the talk button all use Liquid Glass rather than flat fills; text fields stay as dark inset boxes for legibility. The app icon is the BrandMark pink squircle with the three-bar waveform. The interface is deliberately minimalist like Viper: one compact main surface with a header (brand, status subtitle, words-today metric), a single activity page with a back chevron and footer icon navigation instead of a persistent sidebar. The talk key is captured natively with a CGEvent tap, recording uses AVAudioRecorder, transcription/cleanup call Groq via URLSession or run a local command, and the recording pill is a non-activating `NSPanel` with a padded transparent frame so `.glassEffect(... in: Capsule())` and its glow never clip into a box; a crisp white specular edge sits over the `.glassEffect(.clear, in: Capsule())` so the pill stays clear and unfrosted, with no dark tint or colour wash.

Voxa is a menu bar app (`LSUIElement`): closing the window hides it while the status item stays put; clicking the BrandMark waveform icon reopens the window and right-clicking offers Open/Quit. Settings → Background switches between the coloured "Voxa Pink" glass and a "Colorless" clear-glass wash, mirroring Viper's colourless background style. The app is signed with the team's Apple Development certificate so Accessibility/Input Monitoring grants survive rebuilds.

The original Electron implementation (`index.html`, `overlay.html`, `main.js`) remains for the Windows build and shares the same pink Liquid Glass styling so both platforms look like one family. macOS rebuilds ship from `scripts/make_dmg.sh` as `dist/Voxa-<version>-arm64.dmg`.

## Considered Options

- Restyle the Electron app only — rejected because the user wants Voxa to be a real Xcode/Swift app like the rest of the suite and native `.glassEffect` matches the OS material exactly.
- Keep the sidebar dashboard layout — rejected in favour of Viper's compact single-surface minimalism.

## Consequences

- macOS targets macOS 26+ to use Liquid Glass APIs unconditionally; no Electron runtime or Swift helper binary is needed on macOS.
- Windows keeps the Electron app; data files differ per platform (`Application Support/Voxa` vs `~/.voxa`).
- The talk-key listener requires Accessibility permission; Microphone permission is required for recording.
