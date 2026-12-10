import SwiftUI
import VillageCore

/// Asks someone who has finished the guide already. Closing the window is no answer, and no key answers by
/// accident: the window comes up by itself.
struct WallpaperQuestionView: View {
    @ObservedObject var wallpaper: WallpaperManager
    let answer: (Bool) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(L10n.t(.wallpaperQuestion)).font(.title2.bold())
            Text(L10n.t(.wallpaperSyncNote)).fixedSize(horizontal: false, vertical: true)
            WallpaperNote(wallpaper: wallpaper)
            Text(L10n.t(.guideLaunchNote)).font(.callout).foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button(L10n.t(.wallpaperKeep)) { answer(false) }
                Button(L10n.t(.wallpaperMatch)) { answer(true) }
            }
            .padding(.top, 4)
        }
        .padding(24)
        .frame(width: 460)
    }
}

/// Whether the user will be able to go back to the wallpaper of the moment.
struct WallpaperNote: View {
    @ObservedObject var wallpaper: WallpaperManager

    var body: some View {
        Label {
            Text(L10n.t(wallpaper.isRestorable ? .wallpaperRestorable : .wallpaperByHand))
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: wallpaper.isRestorable ? "arrow.uturn.backward.circle" : "exclamationmark.triangle.fill")
                .foregroundStyle(wallpaper.isRestorable ? Color.secondary : .orange)
                .accessibilityHidden(true)
        }
    }
}
