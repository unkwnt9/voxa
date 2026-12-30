import SwiftUI

struct RootView: View {
    @EnvironmentObject var store: DictationStore

    private var panelShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: 26, style: .continuous)
    }

    var body: some View {
        ZStack {
            panelSurface
            if let toast = store.toast {
                VStack {
                    Spacer()
                    HStack(spacing: 7) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(Color.voxaPink)
                        Text(toast)
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.94))
                    }
                    .padding(.horizontal, 13)
                    .padding(.vertical, 8)
                    .glassEffect(.regular.tint(Color.voxaPink.opacity(0.22)), in: Capsule())
                    .padding(.bottom, 64)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                .allowsHitTesting(false)
            }
        }
        .animation(.snappy(duration: 0.3), value: store.toast)
        .frame(minWidth: 820, minHeight: 600)
        .glassEffect(
            .regular.tint(glassTint),
            in: panelShape
        )
        .clipShape(panelShape)
        .overlay(
            panelShape
                .strokeBorder(
                    LinearGradient(colors: [Color.white.opacity(0.32), Color.white.opacity(0.05)], startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: 1
                )
                .allowsHitTesting(false)
        )
        .preferredColorScheme(.dark)
        .environment(\.colorScheme, .dark)
        .ignoresSafeArea()
    }

    private var glassTint: Color {
        switch store.cfg.background {
        case .pink:
            return Color.voxaPink.opacity(store.phase == .recording ? 0.30 : 0.22)
        case .colorless:
            return store.phase == .recording ? Color.voxaPink.opacity(0.22) : Color.white.opacity(0.06)
        }
    }

    private var panelSurface: some View {
        ZStack {
            VoxaAmbience(style: store.cfg.background)

            VStack(spacing: 14) {
                header
                Group {
                    switch store.page {
                    case .home: HomeView()
                    case .history: HistoryPage()
                    case .style: StylePage()
                    case .dictionary: DictionaryPage()
                    case .snippets: SnippetsPage()
                    case .settings: SettingsPage()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                footer
            }
            .padding(.horizontal, 18)
            // Clear the native traffic lights at the top-left (Viper uses the same 48pt inset).
            .padding(.top, 48)
            .padding(.bottom, 12)
            .animation(.snappy(duration: 0.28), value: store.page)
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 11) {
            if store.page != .home {
                Button {
                    store.page = .home
                } label: {
                    Image(systemName: "chevron.left")
                        .accessibilityLabel("Back to Home")
                }
                .buttonStyle(VoxaCircleButtonStyle())
                .help("Back to Home")
                .padding(.top, 3)
            }

            BrandMark(size: 40)

            VStack(alignment: .leading, spacing: 2) {
                Text("VOXA")
                    .font(.voxaTitle(34))
                    .tracking(0.8)
                    .foregroundStyle(.white.opacity(0.97))
                Text(store.page == .home ? store.subtitle : store.page.title)
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.50))
                    .contentTransition(.opacity)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 0) {
                Text("\(store.wordsToday)")
                    .font(.system(size: 26, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(store.wordsToday > 0 ? AnyShapeStyle(Color.voxaSignalGradient) : AnyShapeStyle(Color.white.opacity(0.55)))
                    .contentTransition(.numericText())
                VoxaCaption(text: "Words today", opacity: 0.34)
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(store.permissionOK ? Color.voxaPink : Color.voxaAmber)
                .frame(width: 6, height: 6)
                .shadow(color: (store.permissionOK ? Color.voxaPink : Color.voxaAmber).opacity(0.6), radius: 5)
            Text(store.statusLabel)
                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.46))
                .lineLimit(1)
            if store.permissionOK {
                Text("· \(store.keyLabel)")
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.30))
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            HStack(spacing: 6) {
                ForEach(VoxaPage.allCases.filter { $0 != .home }) { page in
                    Button {
                        store.page = page
                    } label: {
                        Image(systemName: page.symbol)
                            .help(page.title)
                            .accessibilityLabel(page.title)
                    }
                    .buttonStyle(VoxaCircleButtonStyle(active: store.page == page))
                }
            }
        }
    }
}
