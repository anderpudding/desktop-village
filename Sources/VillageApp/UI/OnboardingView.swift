import SwiftUI
import VillageCore

/// What the app is about, what it looks at, and how to let it.
struct OnboardingView: View {
    @Environment(\.village) private var village
    @ObservedObject var game: GameController
    /// Not when the user has asked for it again.
    let firstTime: Bool
    /// Whether this copy of the app looks for updates: the one thing it uses the internet for.
    let updates: Bool
    /// With one of the buttons.
    let close: () -> Void
    /// With the Escape key, which is no more of an answer than the window's red button.
    let dismiss: () -> Void
    /// Not right after it has taken the place of another button: that one may be clicked twice.
    @State private var startReady = true

    var body: some View {
        WholePixels { content }
            .background {
                Button("", action: dismiss).keyboardShortcut(.cancelAction).opacity(0).focusable(false).accessibilityHidden(true)
            }
            .onChange(of: game.watching) { _, watching in
                guard watching else { return }
                startReady = false
                Task {
                    try? await Task.sleep(for: .seconds(1))
                    startReady = true
                }
            }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 20) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(L10n.t(.guideTitle)).villageTitle()
                    text(.guideIntro)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                UIPicture(name: "meadow/cottage/landmarks/landmark_base_neutral_1")
            }

            HStack(alignment: .top, spacing: 24) {
                list(.guideSeesTitle, [.guideSeesFiles, .guideSeesNames])
                list(.guideNeverTitle, [.guideNeverContents, .guideNeverNames, updates ? .guideNeverNetworkButUpdates : .guideNeverNetwork])
            }

            VillageRule(height: 2)
            if game.watching { done } else { steps }
            VillageRule()

            if firstTime {
                VStack(alignment: .leading, spacing: 2) {
                    FirstClickCheckbox(title: L10n.t(.guideLaunchAtLogin), isOn: $game.settings.launchAtLogin).fixedSize()
                    text(.guideLaunchNote).font(.callout).foregroundStyle(village.muted).padding(.leading, 20)
                }
            }

            buttons
        }
        .foregroundStyle(village.ink)
        .padding(EdgeInsets(top: 28, leading: 36, bottom: 32, trailing: 36))
        .frame(width: 608)
        .villageWindow("page")
    }

    private var steps: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L10n.t(.guideAskTitle)).villageHeading()
            text(.guideAskWhy)
            step(1, .guideStep1)
            step(2, .guideStep2)
            HStack(alignment: .firstTextBaseline) {
                step(3, .guideStep3)
                Spacer(minLength: 12)
                Button(L10n.t(.guideRevealApp)) {
                    NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
                }
            }
            text(.guideReopen).font(.callout).foregroundStyle(village.muted)
        }
    }

    private var done: some View {
        HStack(alignment: .top, spacing: 12) {
            UIPicture(name: village.art("state-ready"))
            VStack(alignment: .leading, spacing: 6) {
                Text(L10n.t(.guideDoneTitle)).villageHeading()
                text(game.settings.paused ? .guidePausedText : .guideDoneText)
            }
        }
    }

    @ViewBuilder private var buttons: some View {
        if game.watching {
            HStack {
                Spacer()
                // Not the default button either, or Return pressed twice would reach it.
                Button(L10n.t(firstTime ? .guideStart : .guideClose)) { if startReady { close() } }
                    .disabled(!startReady)
            }
        } else {
            VStack(alignment: .leading, spacing: 12) {
                text(.guideLaterNote).font(.callout).foregroundStyle(village.muted)
                HStack {
                    Spacer()
                    Button(L10n.t(firstTime ? .guideLater : .guideClose), action: close)
                    Button(L10n.t(.guideOpenSettings)) { TrashAccess.openPrivacySettings() }
                        .keyboardShortcut(.defaultAction)
                }
            }
        }
    }

    /// Wraps instead of being cut off.
    private func text(_ key: L10n.Key) -> some View {
        Text(L10n.t(key)).fixedSize(horizontal: false, vertical: true)
    }

    private func step(_ number: Int, _ key: L10n.Key) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text("\(number).").monospacedDigit().foregroundStyle(village.muted)
            text(key)
        }
    }

    private func list(_ title: L10n.Key, _ items: [L10n.Key]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L10n.t(title)).villageHeading()
            ForEach(items, id: \.self) { item in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    village.accent.frame(width: 4, height: 4).offset(y: -3).accessibilityHidden(true)
                    text(item)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
