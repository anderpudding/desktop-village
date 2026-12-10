import SwiftUI
import VillageCore

/// What the app is about, what it looks at, and how to let it.
struct OnboardingView: View {
    @ObservedObject var game: GameController
    @ObservedObject var wallpaper: WallpaperManager
    /// Not when the user has asked for it again.
    let firstTime: Bool
    let leave: (GuideOutcome.Exit) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                Text(L10n.t(.guideTitle)).font(.title.bold())
                text(.guideIntro)
            }

            HStack(alignment: .top, spacing: 24) {
                list(.guideSeesTitle, [.guideSeesFiles, .guideSeesNames], symbol: "eye", color: .accentColor)
                list(.guideNeverTitle, [.guideNeverContents, .guideNeverNames, .guideNeverNetwork],
                     symbol: "checkmark.shield", color: .green)
            }

            GroupBox {
                Group {
                    if game.watching { done } else { steps }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(8)
            }

            // Not before the end: "later" must not count as a yes.
            if firstTime, game.watching, !game.settings.wallpaperAnswered {
                VStack(alignment: .leading, spacing: 2) {
                    Toggle(L10n.t(.wallpaperSync), isOn: $game.settings.wallpaperSync).toggleStyle(.checkbox)
                    Group {
                        text(.wallpaperSyncNote).font(.callout).foregroundStyle(.secondary)
                        WallpaperNote(wallpaper: wallpaper).padding(.top, 4)
                    }
                    .padding(.leading, 20)
                }
            }

            if firstTime {
                VStack(alignment: .leading, spacing: 2) {
                    Toggle(L10n.t(.guideLaunchAtLogin), isOn: $game.settings.launchAtLogin).toggleStyle(.checkbox)
                    text(.guideLaunchNote).font(.callout).foregroundStyle(.secondary).padding(.leading, 20)
                }
            }

            buttons
        }
        .padding(24)
        .frame(width: 560)
    }

    private var steps: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L10n.t(.guideAskTitle)).font(.headline)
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
            text(.guideReopen).font(.callout).foregroundStyle(.secondary)
        }
    }

    private var done: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .font(.largeTitle)
                .foregroundStyle(.green)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Text(L10n.t(.guideDoneTitle)).font(.headline)
                text(.guideDoneText)
            }
        }
    }

    @ViewBuilder private var buttons: some View {
        if game.watching {
            HStack {
                Spacer()
                Button(L10n.t(firstTime ? .guideStart : .guideClose)) { leave(.started) }
                    .keyboardShortcut(.defaultAction)
            }
        } else {
            VStack(alignment: .leading, spacing: 12) {
                text(.guideLaterNote).font(.callout).foregroundStyle(.secondary)
                HStack {
                    Spacer()
                    Button(L10n.t(firstTime ? .guideLater : .guideClose)) { leave(.closed) }
                        .keyboardShortcut(.cancelAction)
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
            Text("\(number).").monospacedDigit().foregroundStyle(.secondary)
            text(key)
        }
    }

    private func list(_ title: L10n.Key, _ items: [L10n.Key], symbol: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L10n.t(title)).font(.headline)
            ForEach(items, id: \.self) { item in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: symbol).foregroundStyle(color).frame(width: 18).accessibilityHidden(true)
                    text(item)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
